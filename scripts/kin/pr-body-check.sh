#!/usr/bin/env bash
# Kin PR evidence check: the PR description must carry verification evidence.
#
# Usage: PR_BODY_FILE=<file> CHANGED_FILES_FILE=<file> scripts/kin/pr-body-check.sh
#
# Requires non-empty "## What", "## Why", "## Tested" and "## Evidence" sections. A PR that
# changes model-facing text (*.prompt.ts, *.tool-definition.ts) or skills must report evals or
# say "Evals not run" with a reason. See docs/kin/pr-approval.md.

set -Eeuo pipefail

body_file="${PR_BODY_FILE:?set PR_BODY_FILE}"
changed_file="${CHANGED_FILES_FILE:-/dev/null}"
status=0

problem() {
  echo "kin-pr-evidence: $*" >&2
  status=1
}

# Section text without HTML comments, so an untouched template does not count as filled in.
section() {
  awk -v want="## $1" '
    BEGIN { skip = 0 }
    { gsub(/\r$/, "") }
    /^## / { found = ($0 == want); next }
    found {
      line = $0
      while (1) {
        if (skip) {
          end = index(line, "-->")
          if (!end) { line = ""; break }
          line = substr(line, end + 3); skip = 0
        }
        start = index(line, "<!--")
        if (!start) break
        rest = substr(line, start + 4)
        end = index(rest, "-->")
        if (end) { line = substr(line, 1, start - 1) substr(rest, end + 3) }
        else { line = substr(line, 1, start - 1); skip = 1 }
      }
      print line
    }
  ' "$body_file" | grep -v '^[[:space:]]*$' || true
}

for heading in What Why Tested Evidence; do
  if [[ -z "$(section "$heading")" ]]; then
    problem "add a filled-in '## ${heading}' section."
  fi
done

if grep -Eq '(\.prompt\.ts|\.tool-definition\.ts|(^|/)skills/)' "$changed_file"; then
  # "Evals not run" counts only with a reason after it on the same line.
  if ! grep -Eiq 'evals? not run[[:space:][:punct:]]+[[:alpha:]].{8,}|pnpm test:evals|eval (score|result)' "$body_file"; then
    problem "this PR changes model-facing text: report eval results under '## Tested', or write 'Evals not run' followed by the reason."
  fi
fi

if [[ "$status" == 0 ]]; then
  echo "kin-pr-evidence: OK (What, Why, Tested and Evidence are filled in)"
fi
exit "$status"
