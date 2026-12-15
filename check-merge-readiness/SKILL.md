---
name: check-merge-readiness
description: "Read-only triage for pull requests, merge order, and release status. Use when someone asks what can merge or ship, whether an approval still applies, or why a queue is blocked."
---

# Check merge readiness

Lead with the safest next action and the evidence that could change it. Keep this check read-only. Use the project's existing policy and tools. Leave accounts, project names, release branches and approval thresholds in local configuration.

## Check the revision

1. Verify the active account, repository and intended target. Separate incoming review requests from the author's own changes. Read the actual target branch, which may differ from the default branch.
2. Capture the head and current target commit IDs and the observation time. Check draft status, merge conflicts, relevant rules, dependencies and whether the target advanced. A newer base warrants a recheck. Call it a blocker only when the rules or a real conflict require it.
3. Read the latest effective decision per reviewer and any open threads on current lines. Distinguish an approval on an earlier commit from a current one. Flag dismissals and requests for changes. Check whether policy requires discussions to be resolved.
4. Check required jobs for the evaluated revision, including a proposed merge commit or queue build when applicable. Separate a failing assertion from a job that never started. Inspect the job annotation before assigning a cause. Report local tests with the revision and scope they covered.
5. If a query is incomplete, follow the remaining pages or name the gap. If the head or base moved during the check, refresh affected evidence before recommending a merge.

## Check the release

Read the release trigger for the actual target. Identify automatic deployments, manual gates and any service interruption. For stacked changes, order parents before dependents and recheck each child after the parent lands.

Distinguish a planned date, a merged change, a deployed artifact and a verified outcome. Confirm the environment, deployed revision or artifact digest, report freshness and a relevant behavior check. A running process alone establishes liveness. When timestamps disagree, show the newer source and any unverified step.

## Report

Give each candidate a short action, the deciding evidence and one next check. Separate policy blockers from recommendations. Link the specific job, review or release record in the private response. Never copy project evidence into the shared skill. Flag a tracker mismatch only after checking other linked changes and remaining acceptance criteria.

Examples with invented inputs

* The head changed after approval. The new tests passed. Report that the prior reviewer saw the earlier revision and check whether fresh approval is required.
* A required job could not start because its runner was unavailable. Report missing test evidence and retry as the next action. Leave the retry to a separately authorized operation.
* A change merged into a release branch. The most recent runtime report still identifies the previous build. Report the merge and leave rollout unconfirmed.
