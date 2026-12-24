# PR evidence harness

Every PR into `main` runs two workflows. `kin-pr-description` checks the description, and re-runs
alone when the description is edited. `kin-pr-evidence` runs the other checks on each push and
posts one comment with the evidence, updated on each push. Muse reviews against that comment, then Troy
decides whether to merge ([pr-approval.md](./pr-approval.md)).

| Job | Workflow | What it checks | Fails the PR? |
| --- | --- | --- | --- |
| PR description | `kin-pr-description` | Filled-in What, Why, Tested and Evidence sections; eval results, or "Evals not run" with a reason, when model-facing text changes | Yes |
| Licence attribution | `kin-license` | `LICENSE` unchanged, `NOTICE` header present, every changed upstream file listed in [MODIFICATIONS.md](./MODIFICATIONS.md) | Yes |
| Public hygiene | `kin-public-hygiene` | Added lines carry no secrets, `.env` files, kin-ops registry data, public IPs, unlisted hosts or real organisation names | Yes |
| Brand guard | `kin-public-hygiene` | Counts "Rakazo" on user-visible surfaces | No, report-only while the rebrand is on hold |
| Web UI screenshots | `kin-screenshots` | Six screens at 1440×900 and 390×844; any skip outside the known gaps below fails | Yes |
| Computer replay | `kin-screenshots` | `pnpm test:computer-replay`: real Pi and Docker Chromium, emulated model | Yes |
| Live computer screen | `kin-screenshots` | One real frame from a Docker computer's screen | Yes |

Everything runs on free GitHub-hosted runners with no repository secrets.

## Required-check names

Use these exact names when Troy makes checks required. They are the check-run names GitHub
shows, `<caller job id> / <job name>` for the reusable workflows. Renaming a job id or a job's
`name:` changes them, so treat them as frozen.

| Check-run name | Workflow |
| --- | --- |
| `kin / PR description` | `kin-pr-description.yml` |
| `license / Licence attribution` | `kin-pr-evidence.yml` → `kin-license.yml` |
| `hygiene / Public hygiene` | `kin-pr-evidence.yml` → `kin-public-hygiene.yml` |
| `screenshots / Web UI screenshots` | `kin-pr-evidence.yml` → `kin-screenshots.yml` |
| `screenshots / Computer replay and live screen` | `kin-pr-evidence.yml` → `kin-screenshots.yml` |

`Post evidence comment` is not a check to require. No job in these workflows is skipped by an
`if:` on the PR event, so no skipped look-alike named `license`, `hygiene` or `screenshots` is
created (GitHub counts a skipped required check as passing).

## Trust boundaries

- `pull_request` workflows run the PR's own copy of the workflow files. A same-repository PR
  author already has write access, so review is the control for changes to `scripts/kin/**`
  and `.github/workflows/kin-*`. The evidence comment lists any such files in a warning.
- The publish job holds the only write token. It runs the base commit's `scripts/kin`, not the
  PR's. Until the harness is on `main` (the PR that adds it), the base has no publisher, so that
  one PR runs its own copy and the comment says so.
- The description check also runs the base commit's checker.
- The hygiene check reads `scripts/kin/public-hygiene.allow` from the base commit, so a PR cannot
  widen the list it is checked against. A PR that adds entries fails until Troy adds the
  `kin-allowlist-approved` label and re-runs the hygiene job. Agents never add that label.
- The `sync/upstream-*` exemption (lines already in upstream's copy of a file) applies only to
  branches in this repository, not forks.

## Where the screenshots live

Actions artifacts cannot be shown inside a comment, so the publish job commits the images to the
`kin-evidence` branch under `pr-<number>/<commit>/`. That branch holds evidence only, never product
code. The full reports are also kept as `kin-evidence-*` artifacts on the run for 30 days.

Fork PRs get a read-only token, so they run the checks but get no comment.

## Running the pieces locally

```bash
scripts/kin/license-check.sh upstream/main
scripts/kin/public-hygiene.sh origin/main
scripts/kin/brand-guard.sh            # add --enforce once the rebrand lands
pnpm exec tsx scripts/kin/screenshots.ts --out=test-report/kin-screenshots   # needs Docker
pnpm sandbox:build && pnpm test:computer-replay                               # needs Docker
```

Hosts and fictitious organisation names that may appear in Kin PRs are listed in
`scripts/kin/public-hygiene.allow`. Real customer names never go there; they belong in kin-ops.

## Limits

- Hygiene scans added text lines only. Binary files are not scanned, and an allowed host such as
  `github.com` allows any path on it, so a URL naming a customer's GitHub organisation passes.
  Renamed files count as a delete plus an add, so their lines are scanned.
- Known screenshot gaps: Settings → Computer on both viewports and Settings on phone. The helper's
  menu path differs there. The spec lists them; any other skip fails the check.

- The web screenshots use the scripted runtime and the fake computer, so the computer viewer in
  them shows an emulated screen. The real screen is the separate live computer frame. Showing the
  real screen inside the web viewer needs the full Docker stack (API, supervisor, computer, screen
  proxy); that arrives with the `kinctl` installer check (Phase 1 Task 10), which also runs on
  free runners.
- Checks are not required for merging yet. Troy decides when to make them required.
