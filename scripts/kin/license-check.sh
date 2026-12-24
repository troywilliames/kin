#!/usr/bin/env bash
# Kin licence attribution check (kin-license).
#
# Passes when:
#   1. LICENSE is identical to upstream Rakazo's at the merge base.
#   2. NOTICE starts with the Kin header and still holds Rakazo's notices.
#   3. docs/kin/MODIFICATIONS.md exists and lists every upstream file Kin changed or deleted.
#
# Usage: scripts/kin/license-check.sh [upstream-ref]   (default: upstream/main)

set -Eeuo pipefail

upstream_ref="${1:-${KIN_UPSTREAM_REF:-upstream/main}}"
modifications="docs/kin/MODIFICATIONS.md"
status=0

problem() {
  echo "kin-license: $*" >&2
  status=1
}

cd "$(git rev-parse --show-toplevel)"
git rev-parse --verify --quiet "${upstream_ref}^{commit}" >/dev/null ||
  { echo "kin-license: ${upstream_ref} not found; fetch the upstream remote first." >&2; exit 2; }
base=$(git merge-base HEAD "$upstream_ref")

if [[ "$(git rev-parse "${base}:LICENSE")" != "$(git hash-object LICENSE)" ]]; then
  problem "LICENSE differs from upstream Rakazo's. Keep it unchanged."
fi

if ! head -n 5 NOTICE | grep -q "Kin is a modified version of Rakazo (https://github.com/elie222/rakazo),"; then
  problem "NOTICE is missing the Kin header."
fi
if ! grep -q "Rakazo includes third-party code under the notices below." NOTICE; then
  problem "NOTICE no longer carries Rakazo's notices."
fi

if [[ ! -f "$modifications" ]]; then
  problem "${modifications} is missing."
else
  # Upstream files that HEAD changed or deleted, compared with the merge base. Files merged in from
  # upstream match upstream and do not appear; files Kin added are not upstream files.
  while IFS= read -r path; do
    [[ -n "$path" ]] || continue
    if ! grep -Fq "\`${path}\`" "$modifications"; then
      problem "upstream file ${path} is changed but not listed in ${modifications}."
    fi
  done < <(git diff --name-only --no-renames --diff-filter=MDT "$base" HEAD --)
fi

if [[ "$status" == 0 ]]; then
  echo "kin-license: OK (LICENSE unchanged, NOTICE header present, modifications listed)"
fi
exit "$status"
