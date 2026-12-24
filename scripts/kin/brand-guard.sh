#!/usr/bin/env bash
# Kin brand guard: finds "Rakazo" on surfaces customers see.
#
# Usage: scripts/kin/brand-guard.sh [--enforce] [--limit=N]
#
# Report-only by default (exit 0) while the rebrand is on hold. --enforce exits 1 when anything
# is found; the rebrand PRs switch CI to it. Internal identifiers that keep the upstream name on
# purpose (docs/kin/upstream.md) are not counted.

set -Eeuo pipefail

enforce=false
limit=10
for arg in "$@"; do
  case "$arg" in
    --enforce) enforce=true ;;
    --limit=*) limit="${arg#--limit=}" ;;
    *) echo "Usage: $0 [--enforce] [--limit=N]" >&2; exit 2 ;;
  esac
done

cd "$(git rev-parse --show-toplevel)"

# Surface name and the tracked paths that make it up.
surfaces=(
  "Web page shell|apps/web/index.html apps/web/public/*.webmanifest apps/web/public/theme.js"
  "UI strings (Lingui catalogs)|packages/i18n/locales/*/messages.po"
  "Page kit labels|packages/page-kit/src/kit/locales/* packages/page-kit/src/kit/labels.ts"
  "Model-facing prompts and tools|*.prompt.ts *.tool-definition.ts"
  "Email copy|packages/auth/src/email-copy/*"
  "Computer image|infra/sandboxes/computer/*"
  "README|README.md"
)

# Identifiers kept on purpose; matches made only of these are ignored.
internal='@rakazo/|RAKAZO_[A-Z0-9_]+|rakazo_app|rakazo-c[a-z0-9-]*|rakazo-home|rakazo/computer|ghcr\.io/[^ ]*rakazo|github\.com/elie222/rakazo|rakazo-[a-z0-9-]+\.(sh|service|timer|ts|js|py|json)|/srv/rakazo|/etc/rakazo'

total=0
report=""
for entry in "${surfaces[@]}"; do
  name="${entry%%|*}"
  read -r -a patterns <<<"${entry#*|}"
  # git grep with pathspecs; :(glob) so * does not cross directories unexpectedly.
  pathspecs=()
  for pattern in "${patterns[@]}"; do
    if [[ "$pattern" == *"/"* ]]; then
      pathspecs+=(":(glob)${pattern}")
    else
      pathspecs+=(":(glob)**/${pattern}")
    fi
  done
  hits=$(git grep -n -I -i 'rakazo' -- "${pathspecs[@]}" 2>/dev/null |
    sed -E "s#${internal}##g" | grep -i 'rakazo' || true)
  count=$(printf '%s' "$hits" | grep -c . || true)
  total=$((total + count))
  report+="$(printf '%-34s %6d\n' "$name" "$count")"$'\n'
  if [[ "$count" -gt 0 && "$limit" -gt 0 ]]; then
    report+="$(printf '%s\n' "$hits" | awk -v n="$limit" "NR <= n" | cut -c1-160 | sed 's/^/    /')"$'\n'
  fi
done

mode=$([[ "$enforce" == true ]] && echo "enforce" || echo "report-only")
echo "kin-brand-guard (${mode}): ${total} Rakazo mention(s) on user-visible surfaces"
echo
printf '%s' "$report"

if [[ "$enforce" == true && "$total" -gt 0 ]]; then
  exit 1
fi
exit 0
