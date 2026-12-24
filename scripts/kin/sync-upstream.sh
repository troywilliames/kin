#!/usr/bin/env bash
# Merge an upstream Rakazo stable release tag into Kin's main on a sync/upstream-<tag> branch.
#
# Usage:
#   scripts/kin/sync-upstream.sh [--dry-run] [vX.Y.Z]
#
# Without a tag, the newest stable upstream vX.Y.Z tag is used. --dry-run merges in a throwaway
# worktree, reports what would change and any conflicts, and leaves the repository untouched.
# Without --dry-run it creates sync/upstream-<tag> from origin/main and merges the tag with a
# merge commit (never squash, so later syncs keep their ancestry). Conflicts are left for you to
# resolve; see docs/kin/upstream.md. It never pushes.

set -Eeuo pipefail

UPSTREAM_REMOTE="${KIN_UPSTREAM_REMOTE:-upstream}"
BASE_REF="${KIN_SYNC_BASE:-origin/main}"

dry_run=false
tag=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=true ;;
    -h|--help)
      sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    v[0-9]*) tag="$arg" ;;
    *)
      echo "Usage: $0 [--dry-run] [vX.Y.Z]" >&2
      exit 2
      ;;
  esac
done

fail() {
  echo "sync-upstream: $*" >&2
  exit 1
}

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || fail "run this inside the Kin checkout."
cd "$repo_root"

git remote get-url "$UPSTREAM_REMOTE" >/dev/null 2>&1 ||
  fail "no '$UPSTREAM_REMOTE' remote. Add it: git remote add upstream https://github.com/elie222/rakazo.git"

echo "Fetching ${UPSTREAM_REMOTE} and origin..."
git fetch --quiet --tags "$UPSTREAM_REMOTE"
git fetch --quiet origin

if [[ -z "$tag" ]]; then
  tag=$(git ls-remote --tags --refs "$UPSTREAM_REMOTE" 'v*' |
    sed -nE 's|.*refs/tags/(v[0-9]+\.[0-9]+\.[0-9]+)$|\1|p' |
    sort -t. -k1.2,1n -k2,2n -k3,3n | tail -n 1)
  [[ -n "$tag" ]] || fail "could not find a stable vX.Y.Z tag on ${UPSTREAM_REMOTE}."
fi
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "'$tag' is not a stable vX.Y.Z tag."
git rev-parse --verify --quiet "refs/tags/${tag}^{commit}" >/dev/null || fail "tag $tag not found after fetch."
git rev-parse --verify --quiet "${BASE_REF}^{commit}" >/dev/null || fail "base $BASE_REF not found."

branch="sync/upstream-${tag}"
echo "Upstream tag: ${tag} ($(git rev-parse --short "${tag}^{commit}"))"
echo "Kin base:     ${BASE_REF} ($(git rev-parse --short "$BASE_REF"))"

if git merge-base --is-ancestor "$tag" "$BASE_REF"; then
  echo "Result: ${tag} is already contained in ${BASE_REF}. Nothing to merge."
  exit 0
fi

incoming=$(git rev-list --count "${BASE_REF}..${tag}")
echo "Incoming upstream commits: ${incoming}"

if [[ "$dry_run" == true ]]; then
  scratch=$(mktemp -d "${TMPDIR:-/tmp}/kin-sync.XXXXXX")
  cleanup() {
    git worktree remove --force "$scratch" >/dev/null 2>&1 || rm -rf -- "$scratch"
    git worktree prune >/dev/null 2>&1 || true
  }
  trap cleanup EXIT
  git worktree add --quiet --detach "$scratch" "$BASE_REF"
  if git -C "$scratch" merge --no-ff --no-commit --quiet "$tag" >/dev/null 2>&1; then
    echo "Result: merges cleanly."
    git -C "$scratch" diff --cached --stat "$BASE_REF" | tail -n 1
  else
    echo "Result: CONFLICTS in these files:"
    git -C "$scratch" diff --name-only --diff-filter=U | sed 's/^/  /'
    exit 3
  fi
  exit 0
fi

[[ -z "$(git status --porcelain)" ]] || fail "working tree is not clean; commit or stash first."
git show-ref --verify --quiet "refs/heads/${branch}" && fail "branch ${branch} already exists."

git switch --quiet -c "$branch" "$BASE_REF"
if git merge --no-ff -m "Merge upstream Rakazo ${tag}" "$tag"; then
  echo "Merged. Next: run scripts/kin/brand-guard.sh (and the rebrand codemod once it exists),"
  echo "run the checks, then push ${branch} and open a PR to main."
else
  echo "Conflicts remain. Resolve them as docs/kin/upstream.md describes, then git commit." >&2
  exit 3
fi
