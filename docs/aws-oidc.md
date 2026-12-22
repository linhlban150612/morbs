# AWS access from orbs with Amp OIDC

Orbs get AWS credentials by trading the orb's [Amp ID token](https://ampcode.com/docs/orbs/handling-secrets#aws) for a role session. No AWS keys are stored in Amp.

## How it works

The AWS account has an IAM OIDC provider for `https://ampcode.com/api/workload-identity` with the audience `urn:amp:aws:<account-id>`. A role trusts that provider when both conditions hold:

```json
"StringEquals": { "ampcode.com/api/workload-identity:aud": "urn:amp:aws:<account-id>" },
"StringLike":   { "ampcode.com/api/workload-identity:sub": "*user:<amp-user-id>:thread:*" }
```

The subject pattern matches the default thread-scoped token of any thread the user owns, in any workspace or project. AWS IAM ignores Amp's custom claims, so the trust policy cannot check `thread_multiplayer` or `thread_non_owner_can_influence`.

[`tools/aws-credentials.sh`](../tools/aws-credentials.sh) is an AWS `credential_process`. It mints a five-minute ID token with `amp orb id-token`, calls `AssumeRoleWithWebIdentity` (an unsigned STS call), and prints one-hour credentials. The AWS CLI and SDKs run it again before the credentials expire.

## Install in any orb

The helper needs only `amp`, `curl`, and `python3`, so it works in orbs for any project. This copies it to `~/.local/bin/amp-aws-credentials` and makes it the default profile's `credential_process` in `~/.aws/config`:

```bash
curl -fsSLo /tmp/amp-aws-credentials https://raw.githubusercontent.com/amcclosky/morbs/main/tools/aws-credentials.sh
bash /tmp/amp-aws-credentials install
```

Put those two lines in a project's pre-setup script so its snapshot includes them and every new orb starts ready. Replace `main` with a commit SHA to pin the version you reviewed. The installer stops instead of overwriting an `~/.aws/config` it did not write.

Set these as personal (or project) environment variables, not secrets:

| Variable | Value |
| --- | --- |
| `AMP_AWS_ROLE_ARN` | `arn:aws:iam::<account-id>:role/<role-name>` |
| `AWS_REGION` | Your default region |

`AMP_AWS_AUDIENCE` overrides the audience and `AMP_AWS_SESSION_SECONDS` the session length, which cannot exceed the role's maximum.

Static `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, and `AWS_SESSION_TOKEN` take precedence over `~/.aws/config`. Remove them from Amp settings so the helper is used.

Check it in an orb:

```bash
aws sts get-caller-identity
```
