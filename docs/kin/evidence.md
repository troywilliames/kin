# PR evidence harness

Every PR into `main` runs the `kin-pr-evidence` workflow. It checks the PR and posts one
comment with the evidence, updated on each push. Muse reviews against that comment, then Troy
decides whether to merge ([pr-approval.md](./pr-approval.md)).

| Job | Workflow | What it checks | Fails the PR? |
| --- | --- | --- | --- |
| PR description | `kin-pr-evidence` | Filled-in What, Why, Tested and Evidence sections; eval results or "Evals not run" when model-facing text changes | Yes |
| Licence attribution | `kin-license` | `LICENSE` unchanged, `NOTICE` header present, every changed upstream file listed in [MODIFICATIONS.md](./MODIFICATIONS.md) | Yes |
| Public hygiene | `kin-public-hygiene` | Added lines carry no secrets, `.env` files, kin-ops registry data, public IPs, unlisted hosts or real organisation names | Yes |
| Brand guard | `kin-public-hygiene` | Counts "Rakazo" on user-visible surfaces | No, report-only while the rebrand is on hold |
| Web UI screenshots | `kin-screenshots` | Main screens at 1440×900 and 390×844 | Yes |
| Computer replay | `kin-screenshots` | `pnpm test:computer-replay`: real Pi and Docker Chromium, emulated model | Yes |
| Live computer screen | `kin-screenshots` | One real frame from a Docker computer's screen | Yes |

Everything runs on free GitHub-hosted runners with no repository secrets. Editing only the PR
description re-runs the description check, not the rest.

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

- The web screenshots use the scripted runtime and the fake computer, so the computer viewer in
  them shows an emulated screen. The real screen is the separate live computer frame. Showing the
  real screen inside the web viewer needs the full Docker stack (API, supervisor, computer, screen
  proxy); that arrives with the `kinctl` installer check (Phase 1 Task 10), which also runs on
  free runners.
- Checks are not required for merging yet. Troy decides when to make them required.
