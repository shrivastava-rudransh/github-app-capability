# github-app-capability

Tests what a GitHub App can and can't do before moving victoriametrics-bot work to Apps. Workflows run here and write to `github-app-target`.

## Setup

1. New org with two public repos: `github-app-capability` (this repo) and `github-app-target` (`../github-app-target`).
2. Outside the org: a public repo `<your user>/github-app-external` with a README. Fork it into the org under the same name.
3. GitHub App owned by the org:
   - Repository permissions: Contents read/write, Pull requests read/write, Issues read/write. Nothing else (no Workflows).
   - Webhook off.
   - Install on the org, "Only select repositories": `github-app-capability`, `github-app-target`, `github-app-external` (the fork).
4. This repo:
   - Variables: `APP_CLIENT_ID`, `TARGET_REPO=github-app-target`, `EXTERNAL_OWNER=<your user>`, `EXTERNAL_REPO=github-app-external`.
   - Environment `app-key`: deployment branches and tags limited to `main` and tag `v*`. Secret `APP_PRIVATE_KEY` (the App's .pem) in this environment only.
   - Settings > Actions > General: "Allow GitHub Actions to create and approve pull requests" (org and repo), for "00 setup" and test 08.
5. `github-app-target`: ruleset on `main` requiring a pull request, bypass list: the App.

## Tests

"App commit" means author `<app>[bot]` with a green Verified badge. Follow any run with:

```sh
gh run watch -R shrivastava-rudransh/github-app-capability
```

### 00 setup

Creates branch `other` and a PR from it, used by tests 03, 04 and 07. Rerun to reset them.

```sh
gh workflow run 00-setup.yml -R shrivastava-rudransh/github-app-capability
```

### 01 docs sync (vmdocs, cloud test deploy)

Needs the target ruleset from setup step 5.

Run:

```sh
gh workflow run 01-docs-sync.yml -R shrivastava-rudransh/github-app-capability
```

Check: latest target commit is the sync, by `<app>[bot]`, verified `true`.

```sh
gh api repos/shrivastava-rudransh/github-app-target/commits/main --jq '.commit.message, .author.login, .commit.verification.verified'
```

### 02 release PR (cloud prod release)

Run:

```sh
gh workflow run 02-release-pr.yml -R shrivastava-rudransh/github-app-capability
```

Check: PR "release v0.0.<run number> to prod" by `<app>[bot]`, and "pr ci" ran on it (replace `<number>`):

```sh
gh pr list -R shrivastava-rudransh/github-app-target
gh pr checks <number> -R shrivastava-rudransh/github-app-target
```

### 03 sandbox PR (operator sandbox)

Run on main. Expect PR "sandbox: update operator <sha>" in the target:

```sh
gh workflow run 03-sandbox-pr.yml -R shrivastava-rudransh/github-app-capability
gh pr list -R shrivastava-rudransh/github-app-target
```

Run on `other`. Expect `build` to pass and `pr` to be rejected ("not allowed to deploy to app-key"):

```sh
gh workflow run 03-sandbox-pr.yml -R shrivastava-rudransh/github-app-capability --ref other
```

### 04 e2e (operator /run-e2e)

Comment `/run-e2e`. Expect a rocket reaction and a new "04 e2e" run logging `label run-e2e added by <app>[bot]`:

```sh
gh pr comment other -R shrivastava-rudransh/github-app-capability --body /run-e2e
gh run list -R shrivastava-rudransh/github-app-capability --workflow 04-e2e.yml
```

Comment `/run-e2e-control`. Expect label `run-e2e-control` on the PR and no new "04 e2e" run:

```sh
gh pr comment other -R shrivastava-rudransh/github-app-capability --body /run-e2e-control
gh run list -R shrivastava-rudransh/github-app-capability --workflow 04-e2e.yml
```

### 05 cross-org PR (OperatorHub)

Optional: open a PR in `<your user>/github-app-external` in the UI and note its number.

Run (drop `-f ...` if you skipped the PR). Expect a green run with every "Expect ..." step logging `refused, as expected`:

```sh
gh workflow run 05-cross-org-pr.yml -R shrivastava-rudransh/github-app-capability -f external_pr=<number>
```

### 06 Pages with GITHUB_TOKEN (helm-charts publishing)

First run creates `gh-pages` and fails waiting for a build. That's expected:

```sh
gh workflow run 06-pages-github-token.yml -R shrivastava-rudransh/github-app-capability
```

Enable Pages from `gh-pages`, then run again:

```sh
gh api -X POST repos/shrivastava-rudransh/github-app-capability/pages -f 'source[branch]=gh-pages' -f 'source[path]=/'
gh workflow run 06-pages-github-token.yml -R shrivastava-rudransh/github-app-capability
```

Green: a GITHUB_TOKEN push triggers a Pages build. Red: helm-charts publishing needs an App token.

### 07 negative

Expect all three jobs green:

```sh
gh workflow run 07-negative.yml -R shrivastava-rudransh/github-app-capability
```

Expect green on main, rejected on `other`:

```sh
gh workflow run 07-env-guard.yml -R shrivastava-rudransh/github-app-capability
gh workflow run 07-env-guard.yml -R shrivastava-rudransh/github-app-capability --ref other
```

### 08 changelog PR with GITHUB_TOKEN (datasources, helm-charts changelog, vmlicense)

Run:

```sh
gh workflow run 08-changelog-pr-github-token.yml -R shrivastava-rudransh/github-app-capability
```

Check: PR "Automatic CHANGELOG update" by `github-actions[bot]`, and no "pr ci" run on it (replace `<number>`):

```sh
gh pr list -R shrivastava-rudransh/github-app-capability
gh pr checks <number> -R shrivastava-rudransh/github-app-capability
```
