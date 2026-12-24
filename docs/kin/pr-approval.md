# How Kin PRs are approved

Approved by Troy on 24 Dec 2026 (issue #8). This applies to every PR into `main` in
`troywilliames/kin` and `troywilliames/kin-ops`.

> **Status: approved, not yet applied.** The branch protection below goes on once the Muse
> GitHub App is installed on this repo and its approval is confirmed to count. Until then `main`
> has: 1 approving review required, code-owner review **on**, include administrators **off**, so
> Troy's account can still merge without a review. Agents follow the process anyway.

## Who does what

1. **A specialist agent opens the PR.** The body follows the template (What, Why, Changes,
   Tested, Evidence) and includes verification evidence: screenshots at desktop and phone widths
   for any UI change, and command output or CI links for everything else. A PR without evidence is
   not ready for review.
2. **A fresh reviewer thread checks it.** It confirms the evidence matches the change and reports
   findings to Kin Chief. The author fixes them.
3. **Muse reviews and approves.** Muse's approval through the Muse GitHub App is the one required
   approving review.
4. **Troy approves by merging.** Agents never merge, enable auto-merge or bypass protection.

Nothing merges, deploys or spends money without Troy's explicit approval.

## Branch protection on `main` (target)

| Setting | Value | Why |
| --- | --- | --- |
| Required approving reviews | 1 | Muse's approval |
| Dismiss stale approvals | On | A new push needs a new review |
| Require code owner review | Off | GitHub Apps can't be code owners, and Troy can't approve PRs from his own account |
| Include administrators | On | No one, including Troy's account, can merge without the review |
| Conversation resolution | On | Open review threads block the merge |
| Force pushes and deletion | Blocked | |
| Required status checks | None yet | Added once the evidence harness (#5) lands, using the exact check names listed in `docs/kin/evidence.md` |

`CODEOWNERS` stays as `* @troywilliames` so Troy is requested on every PR. It is not enforced.

**Who can approve.** GitHub counts an approval from anyone with write access. Today the only
accounts with write access are Troy's (which can't approve its own PRs) and, once installed, the
Muse App. That is what makes Muse's approval the required one. Adding another collaborator or App
with write access changes this, so it needs Troy's approval.

**kin-ops.** It is private on the free plan, where GitHub offers no branch protection (it needs
GitHub Pro, which is a spending decision for Troy). In kin-ops this process is followed by
convention only.

## Emergency fix

Once administrators are included: if Muse is unavailable and Troy needs to merge, Troy turns off
"Include administrators", merges, and turns it back on. He records why on the PR.
