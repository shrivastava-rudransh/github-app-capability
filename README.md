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
   - Settings > Actions > General: "Allow GitHub Actions to create and approve pull requests" (org and repo), for test 09.
5. `github-app-target`: ruleset on `main` requiring a pull request, bypass list: the App.

## Tests

**01 docs sync** (vmdocs sync)
- Run: edit `docs/index.md`, push to main.
- Expect: commit on target main updating `content/capability/index.md`, by `<app>[bot]`, Verified.

**02 build + 02 deploy test** (cloud deploy-test)
- Run: push a non-docs change to main. Then on a feature branch, change a step in `02-deploy-test.yml` and dispatch "02 build" on that branch.
- Expect: target `deploy/test/values.yaml` gets `master-<sha>`, then `dev-<sha>`, as direct commits by `<app>[bot]`. The deploy run triggered from the feature branch runs main's file, not your change. "02 build" passes its key check on every branch.
- Also: remove the App from the target ruleset bypass list and push again. Expect the commit to be refused.

**03 release PR** (cloud deploy-prod)
- Run: push tag `v0.0.1`.
- Expect: PR in target by `<app>[bot]`, Verified commit, target's `pr ci` runs on it.

**04 sandbox PR** (operator sandbox)
- Run: dispatch from main, then from another branch.
- Expect: from main, a PR in target. From another branch, `build` runs and `pr` is rejected by the `app-key` environment.

**05 e2e** (operator e2e-command)
- Run: open any PR in this repo. Comment `/run-e2e`, then `/run-e2e-control`.
- Expect: "05 e2e" runs for `run-e2e` (sender `<app>[bot]`) and does not run for `run-e2e-control` (added with GITHUB_TOKEN).

**06 cross-org PR** (operator operatorhub / close-pr)
- Run: dispatch. Optionally open a PR in `<your user>/github-app-external` and pass its number.
- Expect: green job. No token for your user account, PR into the external repo refused, closing its PR refused.

**07 pages with GITHUB_TOKEN** (helm-charts gh-pages)
- Run: dispatch once to create `gh-pages`. Set Pages to "Deploy from a branch", `gh-pages`, `/`. Dispatch again.
- Expect: green means a GITHUB_TOKEN push triggers a Pages build. Red means helm-charts publishing needs an App token.

**08 negative**
- Run: dispatch from main.
- Expect: all jobs green. The App can't add workflow files, a token scoped to this repo can't write to target, a `contents: read` token can't write.

**08 env guard**
- Run: dispatch from main, then from another branch.
- Expect: runs on main, rejected on the other branch.

**09 changelog PR with GITHUB_TOKEN** (datasources, helm-charts changelog, vmlicense)
- Run: dispatch.
- Expect: PR by `github-actions[bot]`, Verified commit, `pr ci` does not run on it.
