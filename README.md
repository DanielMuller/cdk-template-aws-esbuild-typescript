# cdk-template-aws-esbuild-typescript

A GitHub template repository for AWS CDK projects using TypeScript and esbuild.

Includes:

- **TypeScript** with strict settings via `@tsconfig/node24`
- **esbuild** for fast Lambda bundling
- **Vitest** for unit tests with v8 coverage
- **ESLint** (TypeScript, unicorn, jsdoc, n) + **Prettier** with import sorting
- **Husky** git hooks — commit-msg (commitlint), pre-commit (lint-staged), pre-push (tests)
- **Commitlint** enforcing conventional commits
- Node 24 / npm 10 enforced via `engines` and `.nvmrc`

## Creating a new project from this template

### 1. Create the repository

On GitHub, click **Use this template → Create a new repository**, choose a name, then clone it locally.

### 2. Switch to the correct Node version

```bash
nvm use
```

### 3. Initialise the project

Run the init script with your project name in kebab-case. It renames all template identifiers across source files, updates `package.json` metadata (including GitHub URLs if the `gh` CLI is authenticated), and runs `npm install`.

```bash
./scripts/init.sh <project-name>
# e.g. ./scripts/init.sh my-awesome-stack
```

### 4. Bootstrap your AWS environment

The bootstrap script checks whether the `CDKToolkit` stack already exists in the target account and region. If it does, it reports the existing version and skips. If the stack is in an unexpected state, it asks before proceeding.

```bash
./scripts/bootstrap.sh <aws-account-id> <region>
# e.g. ./scripts/bootstrap.sh 123456789012 eu-west-1
```

### 5. Verify the setup

```bash
npm test
npm run synth
```

## GitHub Actions deploy workflow

`.github/workflows/deploy.yml` is a reusable workflow (`workflow_call`). It does not trigger on its own — call it from your project's own workflow. It:

1. Installs dependencies
2. Lints and type-checks
3. Runs tests
4. Assumes an IAM role via **OIDC** (no long-lived credentials stored in secrets)
5. Synthesizes and deploys with `cdk deploy --all`

### Calling the workflow from your project

Create `.github/workflows/deploy.yml` in your project:

```yaml
name: Deploy

on:
  push:
    branches:
      - main
  workflow_dispatch:

jobs:
  deploy:
    uses: <github-org>/<repo-name>/.github/workflows/deploy.yml@main
    with:
      environment: production
    secrets:
      AWS_DEPLOY_ROLE_ARN: ${{ secrets.AWS_DEPLOY_ROLE_ARN }}
      AWS_REGION: ${{ secrets.AWS_REGION }}
```

### Approval gate

The workflow runs three jobs in sequence: **Lint & Test** → **CDK Diff** → **Deploy**.

The diff output is written to the job summary in plain text (ANSI codes stripped) so reviewers can read it directly in the GitHub Actions UI before deciding. The `deploy` job runs in the GitHub environment named by the `environment` input. Configure that environment in your repository's **Settings → Environments** with one or more required reviewers — GitHub will pause the workflow there and notify them. If a reviewer rejects it, the deploy job is skipped.

### Required repository secrets

| Secret                | Description                                                                           |
| --------------------- | ------------------------------------------------------------------------------------- |
| `AWS_DEPLOY_ROLE_ARN` | ARN of the IAM role to assume, e.g. `arn:aws:iam::123456789012:role/GitHubDeployRole` |
| `AWS_REGION`          | Target region, e.g. `eu-west-1`                                                       |

### Setting up the OIDC IAM role

Create an IAM role in your AWS account that trusts GitHub's OIDC provider and grants the CDK deploy permissions. At minimum:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Federated": "arn:aws:iam::<account-id>:oidc-provider/token.actions.githubusercontent.com" },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:<github-org>/<repo-name>:*"
        },
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        }
      }
    }
  ]
}
```

The role needs permissions to read/write the CDK bootstrap bucket and ECR repository, and to manage whatever CloudFormation resources your stacks define. Attach `AdministratorAccess` for a first deploy, then scope it down.

## Development

```bash
npm run build        # compile TypeScript
npm run watch        # compile on change
npm run test         # run tests with coverage
npm run lint         # prettier + eslint + typecheck
npm run lint:fix     # auto-fix lint issues
npm run synth        # synthesize CloudFormation template
npx cdk deploy       # deploy to AWS
npx cdk diff         # diff against deployed stack
```

## Keeping dependencies up to date

```bash
npm run deps:update
```

This runs `npm-check-updates` to bump all dependencies (excluding `typescript` and `@types/node`), then reinstalls from scratch.
