#!/usr/bin/env bash
# Commits through the API instead of git push: GitHub signs API commits made with App or GITHUB_TOKEN tokens.
# Usage: GH_TOKEN=<token> api-commit.sh <owner/repo> <branch> <message> <checkout dir>

set -euo pipefail

repo=$1
branch=$2
message=$3
dir=$4

cd "$dir"
git add -A
if git diff --cached --quiet; then
  echo "no changes to commit"
  exit 0
fi

head=$(git rev-parse HEAD)
tmp=$(mktemp -d)
echo '[]' > "$tmp/additions.json"
echo '[]' > "$tmp/deletions.json"

while IFS=$'\t' read -r status path; do
  if [[ $status == D ]]; then
    jq --arg p "$path" '. + [{path: $p}]' "$tmp/deletions.json" > "$tmp/d.json"
    mv "$tmp/d.json" "$tmp/deletions.json"
  else
    base64 -w0 "$path" > "$tmp/content.b64"
    jq --arg p "$path" --rawfile c "$tmp/content.b64" '. + [{path: $p, contents: $c}]' "$tmp/additions.json" > "$tmp/a.json"
    mv "$tmp/a.json" "$tmp/additions.json"
  fi
done < <(git diff --cached --name-status --no-renames)

jq -n \
  --arg repo "$repo" \
  --arg branch "$branch" \
  --arg message "$message" \
  --arg head "$head" \
  --slurpfile additions "$tmp/additions.json" \
  --slurpfile deletions "$tmp/deletions.json" \
  '{
    query: "mutation($input: CreateCommitOnBranchInput!) { createCommitOnBranch(input: $input) { commit { oid url } } }",
    variables: {input: {
      branch: {repositoryNameWithOwner: $repo, branchName: $branch},
      message: {headline: $message},
      expectedHeadOid: $head,
      fileChanges: {additions: $additions[0], deletions: $deletions[0]}
    }}
  }' > "$tmp/request.json"

gh api graphql --input "$tmp/request.json" > "$tmp/response.json"
if jq -e '.errors' "$tmp/response.json" > /dev/null; then
  jq '.errors' "$tmp/response.json"
  exit 1
fi

oid=$(jq -r '.data.createCommitOnBranch.commit.oid' "$tmp/response.json")
jq -r '.data.createCommitOnBranch.commit.url' "$tmp/response.json"
echo "verification:"
gh api "repos/$repo/commits/$oid" --jq '.commit.verification | {verified, reason}'
