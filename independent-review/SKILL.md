---
name: independent-review
description: "Perform an independent, read-only code review of a diff or pull request. Use to verify a suspected regression, challenge an implementation, or prepare a second opinion before publishing."
---

# Independent review

Identify the target repository, base, head and intended behavior. Freeze the exact revisions. Read the acceptance criteria and changed code before reading prior verdicts. A request for another perspective does not authorize sending code to an external reviewer or service.

1. Trace a changed input through its callers, storage and observable outputs. Pick a failure mode tied to the change, such as a stale response overwriting newer state, an operation repeated on retry or an access decision that survives a change of user.
2. State a falsifiable expectation. Construct the smallest synthetic input that distinguishes the desired outcome from the suspected bug. Include a nearby case that should still work.
3. Run the same test against base and head when safe. Inspect build and test commands first. Use isolated fixtures and disable external effects. If tests require live accounts, money or production writes, stop at the unverified boundary.
4. Separate newly introduced failures, existing failures, test limitations and optional improvements. List which services the test replaced and what a real user would observe. Check whether existing tests cover this exact path before asking for another one.

Lead with consequential findings. For each, give a file and line, triggering conditions, expected and observed outcomes, and the smallest useful regression test. If no blocker is demonstrated, state what you tested and the largest remaining uncertainty. Report a self-review honestly. Only claim an independent second reviewer when a separate reviewer actually participated.

Example: a delayed response for account A arrives after a switch to B. Hold that response until B loads, then release it and verify A's records stay hidden. A test that reloads the entire page might miss this failure.
