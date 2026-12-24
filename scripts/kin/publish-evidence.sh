#!/usr/bin/env bash
# Posts the kin-pr-evidence comment on a pull request.
#
# Usage: publish-evidence.sh <artifacts-dir>
# Env: GH_TOKEN, REPO (owner/name), PR (number), SHA (head commit), RUN_URL, and the job results
#      RESULT_BODY, RESULT_LICENSE, RESULT_HYGIENE, RESULT_SCREENSHOTS. Optional: CHANGED_FILES_FILE
#      (one path per line) to flag harness changes, KIN_PUBLISHER_SOURCE to say where this ran from.
#
# Screenshots are committed to the kin-evidence branch under pr-<n>/<sha>/ so the comment can show
# them; Actions artifacts cannot be embedded. One comment per PR is created and then updated.

set -Eeuo pipefail

artifacts="${1:?artifacts directory}"
: "${GH_TOKEN:?}" "${REPO:?}" "${PR:?}" "${SHA:?}" "${RUN_URL:?}"
short="${SHA:0:12}"
branch="kin-evidence"
marker="<!-- kin-pr-evidence -->"
raw="https://raw.githubusercontent.com/${REPO}/${branch}/pr-${PR}/${short}"

# 1. Publish the images.
images=$(find "$artifacts" -type f -name '*.png' | sort)
if [[ -n "$images" ]]; then
  work=$(mktemp -d)
  git -C "$work" init --quiet
  git -C "$work" config user.name "github-actions[bot]"
  git -C "$work" config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  remote="https://x-access-token:${GH_TOKEN}@github.com/${REPO}.git"
  for attempt in 1 2 3; do
    if git -C "$work" fetch --quiet --depth 1 "$remote" "$branch" 2>/dev/null; then
      git -C "$work" checkout --quiet -B "$branch" FETCH_HEAD
    else
      git -C "$work" checkout --quiet --orphan "$branch"
      printf '# Kin PR evidence\n\nScreenshots posted by the kin-pr-evidence workflow. Not product code.\n' >"$work/README.md"
    fi
    dest="$work/pr-${PR}/${short}"
    mkdir -p "$dest"
    while IFS= read -r image; do cp "$image" "$dest/"; done <<<"$images"
    git -C "$work" add -A
    git -C "$work" commit --quiet -m "Evidence for #${PR} at ${short}" || true
    if git -C "$work" push --quiet "$remote" "HEAD:refs/heads/${branch}"; then
      break
    fi
    [[ "$attempt" == 3 ]] && { echo "Could not push evidence images." >&2; exit 1; }
    rm -rf "${work:?}/pr-${PR}"
    sleep $((attempt * 3))
  done
fi

icon() {
  case "$1" in
    success) echo "✅ passed" ;;
    failure) echo "❌ failed" ;;
    cancelled) echo "⚪ cancelled" ;;
    skipped) echo "⚪ skipped" ;;
    *) echo "$1" ;;
  esac
}

step_status() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    echo "⚪ did not run"
  elif [[ "$(cat "$file")" == 0 ]]; then
    echo "✅ passed"
  else
    echo "❌ failed (exit $(cat "$file"))"
  fi
}

find_one() { find "$artifacts" -type f -name "$1" | sed -n 1p; }

details() {
  local title="$1" file="$2" lines="${3:-60}"
  [[ -n "$file" && -f "$file" ]] || return 0
  printf '<details><summary>%s</summary>\n\n```text\n' "$title"
  tail -n "$lines" "$file" | sed -E 's/\x1b\[[0-9;]*[A-Za-z]//g' | cut -c1-220
  printf '```\n\n</details>\n\n'
}

img() {
  local name="$1" alt="$2"
  if find "$artifacts" -type f -name "$name" | grep -q .; then
    printf '<img src="%s/%s" alt="%s" width="%s">' "$raw" "$name" "$alt" "$3"
  else
    printf '_not captured_'
  fi
}

# "N/M" across both viewports, from the spec's manifests.
screens_captured() {
  local captured=0 expected=0 file
  for file in $(find "$artifacts" -type f \( -name desktop.json -o -name phone.json \)); do
    captured=$((captured + $(jq '.captured | length' "$file")))
    expected=$((expected + $(jq '.expected // 6' "$file")))
  done
  echo "${captured}/${expected:-12}"
}

body=$(mktemp)
{
  echo "$marker"
  echo "## Kin PR evidence"
  echo
  echo "Commit \`${short}\` · [workflow run](${RUN_URL})"
  echo
  if [[ -n "${KIN_PUBLISHER_SOURCE:-}" ]]; then
    echo "> Posted by the publisher from ${KIN_PUBLISHER_SOURCE}."
    echo
  fi
  if [[ -n "${CHANGED_FILES_FILE:-}" && -f "$CHANGED_FILES_FILE" ]]; then
    harness=$(grep -E '^(scripts/kin/|\.github/workflows/kin-)' "$CHANGED_FILES_FILE" || true)
    if [[ -n "$harness" ]]; then
      echo "> [!WARNING]"
      echo "> This PR changes the evidence harness itself. Review these files deliberately:"
      while IFS= read -r changed; do echo "> - \`${changed}\`"; done <<<"$harness"
      echo
    fi
  fi
  echo "| Check | Result |"
  echo "| --- | --- |"
  echo "| PR description, at this push (live check: \`kin / PR description\`) | $(icon "${RESULT_BODY:-unknown}") |"
  echo "| Licence attribution (\`kin-license\`) | $(icon "${RESULT_LICENSE:-unknown}") |"
  echo "| Public hygiene (\`kin-public-hygiene\`) | $(step_status "$(find_one hygiene.status)") |"
  echo "| Brand guard (report-only) | $(sed -n 1p "$(find_one brand-guard.txt)" 2>/dev/null | sed 's/^kin-brand-guard (report-only): //' || echo "did not run") |"
  echo "| Web UI screenshots | $(step_status "$(find_one web.status)"), captured $(screens_captured) |"
  echo "| Computer replay (\`pnpm test:computer-replay\`) | $(step_status "$(find_one computer-replay.status)") |"
  echo "| Live computer screen | $(step_status "$(find_one computer-screen.status)") |"
  echo
  echo "### Live computer screen"
  echo
  echo "A real frame from a Docker computer (Xvfb and Chromium in the computer image), browser on a local fixture page."
  echo
  echo "$(img computer-screen.png "Docker computer screen" 720)"
  echo
  echo "### Web UI"
  echo
  echo "Scripted runtime and fake computer, so the computer viewer shows the emulated screen."
  echo
  echo "| Screen | Desktop 1440×900 | Phone 390×844 |"
  echo "| --- | --- | --- |"
  for screen in sign-up chat bot-panel computer settings settings-computer; do
    echo "| ${screen} | $(img "desktop-${screen}.png" "desktop ${screen}" 420) | $(img "phone-${screen}.png" "phone ${screen}" 180) |"
  done
  echo
  for manifest in desktop.json phone.json; do
    file=$(find_one "$manifest")
    [[ -n "$file" ]] || continue
    skipped=$(jq -r '.skipped[] | "- \(.screen): \(.reason)"' "$file")
    [[ -n "$skipped" ]] && printf 'Skipped on %s:\n%s\n\n' "${manifest%.json}" "$skipped"
  done
  details "Licence report" "$(find_one license.txt)"
  details "Public hygiene report" "$(find_one hygiene.txt)"
  details "Brand guard report (report-only)" "$(find_one brand-guard.txt)" 40
  details "Computer replay output (last 40 lines)" "$(find_one computer-replay.log)" 40
  details "Live computer screen output (last 30 lines)" "$(find_one computer-screen.log)" 30
  details "Web screenshot output (last 30 lines)" "$(find_one web.log)" 30
} >"$body"

existing=$(gh api --paginate "repos/${REPO}/issues/${PR}/comments" \
  --jq ".[] | select(.user.type == \"Bot\" and (.body | startswith(\"${marker}\"))) | .id" | sed -n 1p)
if [[ -n "$existing" ]]; then
  gh api -X PATCH "repos/${REPO}/issues/comments/${existing}" -F "body=@${body}" --jq .html_url
else
  gh api -X POST "repos/${REPO}/issues/${PR}/comments" -F "body=@${body}" --jq .html_url
fi
