# Modifications to Rakazo

Kin is a modified version of [Rakazo](https://github.com/elie222/rakazo), used under the
[Apache License, Version 2.0](../../LICENSE). Section 4(b) of the licence asks modified files to
carry a prominent notice that they were changed. Kin keeps that notice here, in one place, so
upstream files stay byte-identical where Kin has not changed them and upstream merges stay clean.

The baseline is upstream `main` at commit `8256c1061f0dd0c73d98ff384d0c162d950db59a`, which
contains release v0.41.0. Later upstream changes arrive through `sync/upstream-<tag>` merges and
are not Kin modifications.

## Files Kin added

New files, owned by Kin, not part of Rakazo:

| Path | Purpose |
| --- | --- |
| `.github/CODEOWNERS` | Requires Troy's approval on every change |
| `docs/kin/` | Kin documentation, including this file |
| `scripts/kin/` | Kin tooling: upstream sync, licence, hygiene and PR-description checks, brand guard, screenshots, evidence comment |
| `.github/workflows/kin-*.yml` | PR evidence workflows (`kin-pr-evidence`, `kin-license`, `kin-public-hygiene`, `kin-screenshots`) |
| `apps/web/e2e/kin/` | Playwright spec for the PR screenshots |
| `packages/testkit/src/computers/kin-computer-screen.docker.test.ts` | Captures a real Docker computer frame for PR evidence |

## Rakazo files Kin changed

| Path | Change | Since |
| --- | --- | --- |
| `NOTICE` | Added the Kin header above Rakazo's existing notices, which are unchanged | 2026-12-24 |
| `.github/pull_request_template.md` | Added an Evidence section and notes on what verification each PR needs | 2026-12-25 |

## Keeping this list current

Any PR that changes a file that came from Rakazo adds or updates its row here.
`scripts/kin/license-check.sh` fails when an upstream file is changed without being listed, when
LICENSE differs from upstream, or when the NOTICE header is missing. It becomes the `kin-license`
CI check.
