# How Kin PRs are approved

Approved by Troy on 24 Dec 2026 (issue #8). This applies to every PR into `main` in
`troywilliames/kin` and `troywilliames/kin-ops`.

## Who does what

1. **A specialist agent opens the PR.** The body follows the template (What, Why, Changes, Tested)
   and includes verification evidence: screenshots at desktop and phone widths for any UI change,
   and command output or CI links for everything else. A PR without evidence is not ready for
   review.
2. **A fresh reviewer thread checks it.** It confirms the evidence matches the change and reports
   findings to Kin Chief. The author fixes them.
3. **Muse reviews and approves.** Muse's approval through the Muse GitHub App is the one required
   approving review.
4. **Troy approves by merging.** Agents never merge, enable auto-merge or bypass protection.

Nothing merges, deploys or spends money without Troy's explicit approval.

## Branch protection on `main`

| Setting | Value | Why |
| --- | --- | --- |
| Required approving reviews | 1 | Muse's approval |
| Dismiss stale approvals | On | A new push needs a new review |
| Require code owner review | Off | GitHub Apps can't be code owners, and Troy can't approve PRs from his own account |
| Include administrators | On | No one, including Troy's account, can merge without the review |
| Conversation resolution | On | Open review threads block the merge |
| Force pushes and deletion | Blocked | |
| Required status checks | None yet | The evidence checks (`kin-license`, `kin-pr-evidence`, `kin-screenshots`, `kin-public-hygiene`, `computer-replay`) become required once the evidence harness (#5) lands |

`CODEOWNERS` stays as `* @troywilliames` so Troy is requested on every PR. It is not enforced.

## Emergency fix

If Muse is unavailable and Troy needs to merge, Troy turns off "Include administrators", merges,
and turns it back on. He records why on the PR.
