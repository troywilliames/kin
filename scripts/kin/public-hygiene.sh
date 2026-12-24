#!/usr/bin/env bash
# Kin public hygiene check (kin-public-hygiene): this repository is public, so a PR's added lines
# must not carry secrets, .env files, kin-ops registry data, public IP addresses, unknown hosts or
# organisation names other than the fictitious ones.
#
# Usage: scripts/kin/public-hygiene.sh [base-ref] [--upstream-ref=<ref>]
#
# Scans lines the branch adds compared with its merge base with base-ref (default origin/main).
# Renames count as a delete plus an add, so every line of a moved file is scanned.
# --upstream-ref ignores lines that already exist in that upstream ref's copy of the file, for
# sync/upstream-* PRs. Allowed hosts and names come from the base commit's
# scripts/kin/public-hygiene.allow, so a PR cannot widen the list it is checked against. A PR that
# adds entries fails unless KIN_ALLOWLIST_APPROVED=1 (the workflow sets it when Troy adds the
# kin-allowlist-approved label). Not scanned: binary files, and paths after an allowed host.

set -Eeuo pipefail

base_ref="origin/main"
upstream_ref=""
for arg in "$@"; do
  case "$arg" in
    --upstream-ref=*) upstream_ref="${arg#--upstream-ref=}" ;;
    -*) echo "Usage: $0 [base-ref] [--upstream-ref=<ref>]" >&2; exit 2 ;;
    *) base_ref="$arg" ;;
  esac
done

cd "$(git rev-parse --show-toplevel)"
allow_file="scripts/kin/public-hygiene.allow"
base=$(git merge-base HEAD "$base_ref")

# The base commit's allowlist. Before it exists on the base (the PR that adds it), the head's.
if git cat-file -e "${base}:${allow_file}" 2>/dev/null; then
  allow_source="base"
  allow_text=$(git show "${base}:${allow_file}")
  if [[ "${KIN_ALLOWLIST_APPROVED:-}" == 1 ]]; then
    # Troy approved this PR's additions, so they count for this PR too.
    allow_source="base plus this PR's approved additions"
    allow_text+=$'\n'"$(cat "$allow_file")"
  fi
else
  allow_source="head (not on the base yet)"
  allow_text=$(cat "$allow_file")
fi

allowed_hosts=()
allowed_names=()
while IFS= read -r line; do
  line="${line%%#*}"
  line="${line#"${line%%[![:space:]]*}"}"
  line="${line%"${line##*[![:space:]]}"}"
  [[ -n "$line" ]] || continue
  case "$line" in
    host:*) allowed_hosts+=("${line#host:}") ;;
    name:*) allowed_names+=("${line#name:}") ;;
  esac
done <<<"$allow_text"

findings=()
add() { findings+=("$1"); }

# 1. Files that must never be committed.
while IFS= read -r file; do
  [[ -n "$file" ]] || continue
  base_name="${file##*/}"
  case "$base_name" in
    .env.example|.env.*.example|.env.sample|.env.template|.env.images.example) ;;
    .env|.env.*|*.env) add "${file}: .env file" ;;
  esac
  case "$file" in
    registry/*|orgs/*|*/orgs.yaml|orgs.yaml) add "${file}: kin-ops registry data belongs in the private kin-ops repo" ;;
    *.pem|*.key|*.p12|*.pfx) add "${file}: key or certificate file" ;;
  esac
done < <(git diff --name-only --no-renames --diff-filter=A "$base" HEAD --)

ip_ok() {
  local ip="$1" a b
  IFS=. read -r a b _ _ <<<"$ip"
  ((a == 10 || a == 127 || a == 0)) && return 0
  ((a == 172 && b >= 16 && b <= 31)) && return 0
  ((a == 192 && b == 168)) && return 0
  ((a == 169 && b == 254)) && return 0
  ((a == 100 && b >= 64 && b <= 127)) && return 0
  ((a >= 224)) && return 0
  [[ "$ip" == 192.0.2.* || "$ip" == 198.51.100.* || "$ip" == 203.0.113.* ]] && return 0
  [[ "$ip" == 1.1.1.1 || "$ip" == 1.0.0.1 || "$ip" == 8.8.8.8 || "$ip" == 8.8.4.4 ]] && return 0
  return 1
}

host_ok() {
  local host suffix
  host=$(printf "%s" "$1" | tr "[:upper:]" "[:lower:]")
  for suffix in "${allowed_hosts[@]}"; do
    [[ "$host" == "$suffix" || "$host" == *".${suffix}" ]] && return 0
  done
  return 1
}

name_ok() {
  local candidate="$1" name
  for name in "${allowed_names[@]}"; do
    [[ "$candidate" == "$name" ]] && return 0
  done
  return 1
}

secret_re='-----BEGIN [A-Z ]*PRIVATE KEY-----|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{40,}|sk-(ant-|proj-)?[A-Za-z0-9_-]{24,}|AKIA[0-9A-Z]{16}|xox[abpr]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{35}|age-secret-key-1[0-9a-z]{50,}'
host_re='https?://[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
org_re='\b([A-Z][a-z]+( [A-Z][a-z]+){0,3}) (Water|Council|Authority|Utilities|Utility|Systems|Corporation|Corp|Inc|Ltd|LLC|Pty|Holdings|Bank|Hospital|University|Agency|Department)\b'

file=""
lineno=0
while IFS= read -r line; do
  if [[ "$line" == "+++ "* ]]; then
    file="${line#+++ b/}"
    continue
  fi
  if [[ "$line" =~ ^@@\ -[0-9,]+\ \+([0-9]+) ]]; then
    lineno=$((BASH_REMATCH[1] - 1))
    continue
  fi
  [[ "$line" == "+"* ]] || { [[ "$line" == " "* ]] && lineno=$((lineno + 1)); continue; }
  lineno=$((lineno + 1))
  text="${line:1}"
  if [[ "$file" == "$allow_file" && "$allow_source" == base ]]; then
    entry="${text%%#*}"
    entry="${entry#"${entry%%[![:space:]]*}"}"
    entry="${entry%"${entry##*[![:space:]]}"}"
    if [[ -n "$entry" && "${KIN_ALLOWLIST_APPROVED:-}" != 1 ]]; then
      add "${file}:${lineno}: adds allowlist entry \"${entry}\"; needs Troy's kin-allowlist-approved label"
    fi
  fi
  if [[ -n "$upstream_ref" ]] && git cat-file -e "${upstream_ref}:${file}" 2>/dev/null &&
    git show "${upstream_ref}:${file}" | grep -Fxq -- "$text"; then
    continue
  fi
  where="${file}:${lineno}"
  if grep -Eq -- "$secret_re" <<<"$text"; then
    add "${where}: looks like a secret or private key"
  fi
  while IFS= read -r ip; do
    [[ -n "$ip" ]] || continue
    ip_ok "$ip" || add "${where}: public IP address ${ip}"
  done < <(grep -Eo '\b([0-9]{1,3}\.){3}[0-9]{1,3}\b' <<<"$text" || true)
  while IFS= read -r url; do
    [[ -n "$url" ]] || continue
    host="${url#*://}"
    host_ok "$host" || add "${where}: host ${host} is not in ${allow_file}"
  done < <(grep -Eo -- "$host_re" <<<"$text" || true)
  while IFS= read -r org; do
    [[ -n "$org" ]] || continue
    name_ok "$org" || add "${where}: organisation name \"${org}\" is not one of the fictitious names in ${allow_file}"
  done < <(grep -Eo -- "$org_re" <<<"$text" || true)
done < <(git diff -U0 --no-color --no-renames --diff-filter=AM "$base" HEAD --)

if ((${#findings[@]})); then
  echo "kin-public-hygiene: ${#findings[@]} finding(s) in lines this branch adds"
  printf '  %s\n' "${findings[@]}"
  echo
  echo "Remove the data, move it to the private kin-ops repo, or, when it is safe and public,"
  echo "add the host or fictitious name to ${allow_file}."
  exit 1
fi
echo "kin-public-hygiene: OK, allowlist from ${allow_source} (no secrets, .env files, registry data, public IPs, unknown hosts or real organisation names in added lines)"
