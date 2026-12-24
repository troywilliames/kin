# Tracking upstream Rakazo

Kin is a fork of [Rakazo](https://github.com/elie222/rakazo) (Apache-2.0). This page covers how
the fork stays mergeable with upstream.

## Remotes

```bash
git remote add upstream https://github.com/elie222/rakazo.git
git remote set-url --push upstream DISABLED   # never push to upstream by accident
git config rerere.enabled true                # reuse recorded conflict resolutions
```

`origin` is `troywilliames/kin`. Upstream PRs go from a separate branch, and only after Troy
approves opening them.

## Branches and tags

| Ref | Purpose | Merge style |
| --- | --- | --- |
| `main` | The Kin product. Protected: required checks, CODEOWNERS approval, no force-push | n/a |
| `kin/<topic>` | Kin work | Squash |
| `sync/upstream-<tag>` | Brings an upstream stable release into `main` | Merge commit, never squash |
| `v<upstream>-kin.<n>` | Kin release tags, such as `v0.41.0-kin.1`. They trigger the image publish workflow | n/a |

Every PR goes to Muse for review first, then to Troy, who approves the merge.

## Syncing

Sync to upstream **stable tags** (`vX.Y.Z`), not upstream `main`. Do it about every two weeks, or
sooner for a security fix. The GitHub "Sync fork" button follows upstream `main`, so do not use it
for `main`.

```bash
scripts/kin/sync-upstream.sh --dry-run          # newest stable tag; reports conflicts, changes nothing
scripts/kin/sync-upstream.sh --dry-run v0.41.0  # a specific tag
scripts/kin/sync-upstream.sh v0.42.0            # creates sync/upstream-v0.42.0 and merges
```

The script never pushes. After a clean merge, run the checks, push the branch and open a PR.

### Resolving conflicts

1. Rebranded lines (once the rebrand lands): take upstream's version, then re-run
   `scripts/kin/rebrand.mjs` and commit its output as a separate commit.
2. Kin-owned paths (`infra/kin/`, `scripts/kin/`, `docs/kin/`, `branding/kin/`) are new
   directories upstream never touches, so they should not conflict.
3. Kin patches to upstream files: keep each one small and behind a flag, and list it in the table
   below so it is easy to re-apply.
4. Never delete upstream directories to disable features. Use config or workflow settings, because a
   deleted directory conflicts on every sync.

## Identifiers kept on purpose

These keep the upstream name because they are internal and renaming them would conflict on every
sync. Customers do not see them.

- Environment variables `RAKAZO_*`
- Package scope `@rakazo/*`
- Database role `rakazo_app` and database name `rakazo`
- Computer bridge prefix `rakazo-c*` and networks `rakazo-computer-*`
- Path inside the computer `/home/user/rakazo-home`
- Image names under `ghcr.io/troywilliames/kin/` (`app`, `computer`, `updater`)

## Kin patches to upstream files

| Patch | Files | Flag | Offered upstream |
| --- | --- | --- | --- |
| _none yet_ | | | |

## Sync log

| Date | Upstream tag | Conflicts | Time spent | PR |
| --- | --- | --- | --- | --- |
| 2026-12-24 | fork point: upstream `main` at `8256c1061` (contains v0.41.0) | none | n/a | n/a |
