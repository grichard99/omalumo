#!/bin/bash
# Locks the GitHub repository down so only the owner can change it.
# Anyone can read, fork and open issues; nobody else can push, open pull
# requests, tag or release. The Proton release watcher still opens its pull
# requests, because it runs inside the repository with its own token.
#
# Run once by the owner after creating the repository, and again any time to
# re-apply and print the current state:
#   bash scripts/github-lockdown.sh grichard99/omalumo
set -euo pipefail

repo=${1:?usage: $0 owner/name}
[[ $repo =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] || { echo "bad repo: $repo" >&2; exit 2; }
api() { gh api -H "Accept: application/vnd.github+json" "$@"; }

echo "== Features: issues on; pull requests from collaborators only; no wiki, projects or discussions"
api -X PATCH "repos/$repo" \
  -F has_issues=true -F has_wiki=false -F has_projects=false -F has_discussions=false \
  -F has_pull_requests=true -f pull_request_creation_policy=collaborators_only \
  -F allow_auto_merge=false -F delete_branch_on_merge=true >/dev/null

echo "== Actions: read-only token by default; the watcher may open pull requests"
api -X PUT "repos/$repo/actions/permissions/workflow" \
  -f default_workflow_permissions=read -F can_approve_pull_request_reviews=true >/dev/null
echo "== Actions: workflows from anyone outside the repo need the owner's approval"
api -X PUT "repos/$repo/actions/permissions/fork-pr-contributor-approval" \
  -f approval_policy=all_external_contributors >/dev/null

# Rulesets. Actor 5 is the repository admin role: only the owner can bypass.
ruleset() {
  local name=$1 body=$2 id
  id=$(api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$name\") | .id")
  if [[ -n $id ]]; then
    api -X PUT "repos/$repo/rulesets/$id" --input - <<< "$body" >/dev/null
  else
    api -X POST "repos/$repo/rulesets" --input - <<< "$body" >/dev/null
  fi
}

echo "== Ruleset: main and staging change only through a reviewed pull request"
ruleset "Protect main and staging" '{
  "name": "Protect main and staging",
  "target": "branch",
  "enforcement": "active",
  "bypass_actors": [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"}],
  "conditions": {"ref_name": {"include": ["refs/heads/main", "refs/heads/staging"], "exclude": []}},
  "rules": [
    {"type": "deletion"},
    {"type": "non_fast_forward"},
    {"type": "pull_request", "parameters": {
      "required_approving_review_count": 1,
      "require_code_owner_review": true,
      "dismiss_stale_reviews_on_push": true,
      "require_last_push_approval": true,
      "required_review_thread_resolution": false
    }},
    {"type": "required_status_checks", "parameters": {
      "strict_required_status_checks_policy": false,
      "required_status_checks": [{"context": "Verify package"}]
    }}
  ]
}'

echo "== Ruleset: only the owner creates, moves or deletes release tags"
ruleset "Owner-only release tags" '{
  "name": "Owner-only release tags",
  "target": "tag",
  "enforcement": "active",
  "bypass_actors": [{"actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always"}],
  "conditions": {"ref_name": {"include": ["refs/tags/v*"], "exclude": []}},
  "rules": [{"type": "creation"}, {"type": "update"}, {"type": "deletion"}]
}'

echo "== Release label for the watcher's pull requests"
gh label create proton-official-release --repo "$repo" --color 6D4AFF --force \
  --description "Opened automatically: Proton published a new official Lumo release" >/dev/null

echo
echo "== Current state"
api "repos/$repo" --jq '"visibility: \(.visibility)\nissues: \(.has_issues)\npull requests: \(.has_pull_requests) (\(.pull_request_creation_policy // "unknown"))\nwiki: \(.has_wiki)  projects: \(.has_projects)  discussions: \(.has_discussions)"'
echo "people with push access:"
api "repos/$repo/collaborators?affiliation=all" --jq '.[] | select(.permissions.push) | "  \(.login) (\(.role_name))"'
api "repos/$repo/rulesets" --jq '.[] | "ruleset: \(.name)"'
echo
echo "Check: the only login above should be the owner. Then run the watcher once"
echo "(gh workflow run proton-release-watch.yml) to confirm it can still open"
echo "its pull request with pull requests limited to collaborators."
