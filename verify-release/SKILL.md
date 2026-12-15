---
name: verify-release
description: "Verify a rollout in a named environment from release triggers, artifact provenance and observed behavior. Use after merges or when asked what is live, when a release is planned, or whether a rollout recovered."
---

# Verify release

Start with the requested environment, service, expected change and observation time. Identify the actual trigger for that environment from repository configuration or an approved runbook. Check branch, path filters, explicit promotion, manual steps and feature flags. A planned time is an estimate until an event confirms it.

Follow the shortest verifiable chain.

1. Match the change to the deployed artifact. Use the merge result or build provenance when its commit differs from the PR head. Record the build identifier or digest.
2. Check rollout state and which revision serves traffic. Mixed traffic, a disabled flag and an old status report each limit what can be claimed. Check for rollbacks or superseding deploys.
3. Check behavior using an existing authorized smoke test or recent observation. Distinguish process liveness from the user-visible operation. Avoid credentials, real messages, paid API calls, destructive probes and production mutations without specific authorization.
4. If monitoring was requested, use the rollout's expected window and stop at verified success, rollback, terminal failure or an explicit observation limit. Explain a timeout separately from a confirmed failure.

Report expected versus observed revision, environment, timestamp with timezone, evidence link, outcome and the first unverified step. Use the most recent authoritative observation when records disagree. Keep internal evidence private. Never trigger a deploy or rollback as part of a check.

Example: a service reports the intended image as healthy, but application traffic still goes to the prior revision. Report the image as available and traffic migration as pending.
