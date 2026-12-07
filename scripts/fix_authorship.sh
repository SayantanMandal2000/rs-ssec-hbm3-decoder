#!/usr/bin/env bash
# Replace the placeholder author emails in the repository history with real ones.
# Run ONCE, before the first push (rewriting pushed history breaks other clones).
#   scripts/fix_authorship.sh <riya-email> [<sayantan-email>]
# Use the addresses from GitHub → Settings → Emails, so the commits link to your accounts.
set -euo pipefail
riya=${1:?usage: $0 <riya-email> [<sayantan-email>]}
sayantan=${2:-}
if git ls-remote --exit-code origin >/dev/null 2>&1 && git rev-parse -q --verify origin/main >/dev/null; then
  echo "origin/main exists: history is already shared, refusing to rewrite." >&2; exit 1
fi
export RIYA="$riya" SAYANTAN="$sayantan"
FILTER_BRANCH_SQUELCH_WARNING=1 git filter-branch -f --env-filter '
  if [ "$GIT_AUTHOR_NAME" = "Riya Das" ]; then GIT_AUTHOR_EMAIL=$RIYA; fi
  if [ "$GIT_COMMITTER_NAME" = "Riya Das" ]; then GIT_COMMITTER_EMAIL=$RIYA; fi
  if [ -n "$SAYANTAN" ] && [ "$GIT_AUTHOR_NAME" = "Sayantan Mandal" ]; then GIT_AUTHOR_EMAIL=$SAYANTAN; fi
  if [ -n "$SAYANTAN" ] && [ "$GIT_COMMITTER_NAME" = "Sayantan Mandal" ]; then GIT_COMMITTER_EMAIL=$SAYANTAN; fi
  export GIT_AUTHOR_EMAIL GIT_COMMITTER_EMAIL' \
  --msg-filter 'sed -e "s#riya.das@users.noreply.github.com#$RIYA#g" \
                    -e "s#sayantan.mandal@users.noreply.github.com#${SAYANTAN:-sayantan.mandal@users.noreply.github.com}#g"' \
  --tag-name-filter cat -- --all
git for-each-ref --format="%(refname)" refs/original/ | xargs -r -n1 git update-ref -d
sed -i "s#^Riya Das <[^>]*>.*#Riya Das <$riya>#" .mailmap
[ -n "$sayantan" ] && sed -i "s#^Sayantan Mandal <[^>]*>.*#Sayantan Mandal <$sayantan>#" .mailmap
git log --format='%h %an <%ae> | %s'
echo
echo "done. .mailmap updated: commit it with your first change."
echo "Commit hashes changed: experiments/results/*/summary.json still names the old commit."
echo "Refresh with:  make experiments plots && git commit -am 'data: refresh experiment provenance'"
