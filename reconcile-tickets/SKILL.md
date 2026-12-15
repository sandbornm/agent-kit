---
name: reconcile-tickets
description: "Reconcile tracker issues with pull requests, release evidence and ownership. Use for backlog cleanup, stale statuses, duplicated work or confusing dependencies. Draft recommendations by default."
---

# Reconcile tickets

Verify the signed-in workspace and team before reading records. If identity or scope is ambiguous, use only the evidence already supplied. Keep project terms, status mappings and ticket links outside this skill.

* Start with the requested owner or milestone. Include linked issues and search by acceptance criteria before calling a ticket a duplicate. Record which views were unavailable or truncated.
* Map each acceptance criterion to its strongest evidence. Distinguish a proposed design, an open change, merged code, deployment to a named environment and observed behavior. Use the team's actual status definitions.
* For a closed PR, check its disposition and other implementations. A superseded approach can leave the requirement open. For a merged PR, check the target branch and whether the change is enabled.
* Treat a blocker as resolved only when the dependency supplies what the dependent work needs. Flag cycles and split ownership for discussion. Preserve other people's assignments and decisions.
* Compare against recent comments. Drop repeated updates. Prepare the smallest set of proposed changes, each with the issue, current state, proposed state, evidence and remaining work. Leave ambiguous cases unchanged.

Default to a private draft. Apply only specifically authorized edits. Before writing, recheck workspace, ownership, latest activity and status. Skip concurrent changes and duplicate comments. Verify each applied change and report any skips.

Example: an old client PR closes after another team builds the view. Verify the view and its permission tests separately. Keep the unresolved permission requirement visible.
