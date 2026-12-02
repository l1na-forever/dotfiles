#!/bin/sh
# Write the open GitHub PRs that need my attention to
# $XDG_STATE_HOME/github-prs.json (read by fish_greeting). Run hourly by
# ~/.config/cron.d/hourly/github-prs; safe to run by hand.
#
#   {"updated": "<ISO 8601, UTC>", "user": "<login>",
#    "prs": [{"reason", "repo", "number", "title", "url", "author", "draft", "updated"}]}
#
# reason, in priority order (a PR matching several is listed once, first match):
#   review    my review is requested, directly or via a team (drafts excluded)
#   changes   changes were requested on a PR I opened
#   assigned  someone else's PR is assigned to me
#   mention   I was mentioned on someone else's PR active in the last 30 days
#
# Within each reason, PRs are most recently updated first. On failure the
# previous file is left untouched, so "updated" doubles as a staleness marker.
set -eu

out="${XDG_STATE_HOME:-$HOME/.local/state}/github-prs.json"
since=$(date -u -d '30 days ago' +%Y-%m-%d)
base='is:pr is:open archived:false sort:updated-desc'

query='query($review: String!, $changes: String!, $assigned: String!, $mention: String!) {
  viewer { login }
  review: search(type: ISSUE, query: $review, first: 50) { ...prs }
  changes: search(type: ISSUE, query: $changes, first: 50) { ...prs }
  assigned: search(type: ISSUE, query: $assigned, first: 50) { ...prs }
  mention: search(type: ISSUE, query: $mention, first: 50) { ...prs }
}
fragment prs on SearchResultItemConnection {
  nodes {
    ... on PullRequest {
      number title url isDraft updatedAt
      author { login }
      repository { nameWithOwner }
    }
  }
}'

raw=$(GH_NO_UPDATE_NOTIFIER=1 GH_PROMPT_DISABLED=1 gh api graphql \
	-f query="$query" \
	-f review="$base review-requested:@me draft:false" \
	-f changes="$base author:@me review:changes_requested" \
	-f assigned="$base assignee:@me -author:@me" \
	-f mention="$base mentions:@me -author:@me updated:>=$since")

mkdir -p "${out%/*}"
tmp=$(mktemp "$out.XXXXXX")
trap 'rm -f "$tmp"' EXIT

printf '%s' "$raw" | jq --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '
	.data as $d
	| [ "review", "changes", "assigned", "mention"
	    | . as $reason
	    | $d[$reason].nodes[]
	    | select(.url != null)
	    | {
	        reason: $reason,
	        repo: .repository.nameWithOwner,
	        number,
	        title,
	        url,
	        author: (.author.login // "ghost"),
	        draft: .isDraft,
	        updated: .updatedAt
	      } ]
	| reduce .[] as $pr ({seen: {}, prs: []};
	    if .seen[$pr.url] then . else .seen[$pr.url] = true | .prs += [$pr] end)
	| {updated: $now, user: $d.viewer.login, prs: .prs}
' >"$tmp"

chmod 644 "$tmp"
mv "$tmp" "$out"
echo "wrote $(jq '.prs | length' "$out") PR(s) to $out"
