#!/usr/bin/env bash
# AWS credential_process helper for Amp orbs: trades the orb's Amp OIDC token
# for temporary credentials of $AMP_AWS_ROLE_ARN. See docs/aws-oidc.md.
# `aws-credentials.sh install` copies this script to ~/.local/bin and makes it
# the default profile's credential_process in ~/.aws/config.
set -euo pipefail

if [[ "${1:-}" == install ]]; then
  bin="$HOME/.local/bin/amp-aws-credentials"
  config="${AWS_CONFIG_FILE:-$HOME/.aws/config}"
  mkdir -p "$(dirname "$bin")" "$(dirname "$config")"
  [[ "$(realpath "$0")" == "$bin" ]] || install -m 755 "$0" "$bin"
  if [[ -s "$config" ]] && ! grep -q amp-aws-credentials "$config"; then
    echo "$config already exists; add: credential_process = $bin" >&2
    exit 1
  fi
  printf '[default]\ncredential_process = %s\n' "$bin" >"$config"
  echo "Installed $bin and $config"
  exit
fi

: "${AMP_AWS_ROLE_ARN:?Set AMP_AWS_ROLE_ARN to the role orbs assume}"
account="$(cut -d: -f5 <<<"$AMP_AWS_ROLE_ARN")"
audience="${AMP_AWS_AUDIENCE:-urn:amp:aws:$account}"
session="amp-${AMP_THREAD_ID:-orb}"

amp orb id-token --audience "$audience" --ttl-seconds 300 |
  curl -fsS https://sts.amazonaws.com/ \
    --data-urlencode Action=AssumeRoleWithWebIdentity \
    --data-urlencode Version=2011-06-15 \
    --data-urlencode "RoleArn=$AMP_AWS_ROLE_ARN" \
    --data-urlencode "RoleSessionName=${session:0:64}" \
    --data-urlencode "DurationSeconds=${AMP_AWS_SESSION_SECONDS:-3600}" \
    --data-urlencode WebIdentityToken@- |
  python3 -c '
import json, sys, xml.etree.ElementTree as ET
ns = {"s": "https://sts.amazonaws.com/doc/2011-06-15/"}
c = ET.parse(sys.stdin).find(".//s:Credentials", ns)
f = lambda k: c.find("s:" + k, ns).text
print(json.dumps({"Version": 1, "AccessKeyId": f("AccessKeyId"),
  "SecretAccessKey": f("SecretAccessKey"), "SessionToken": f("SessionToken"),
  "Expiration": f("Expiration")}))
'
