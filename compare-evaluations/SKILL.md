---
name: compare-evaluations
description: "Compare two saved evaluation runs on matched cases for quality regressions, cost and latency. Use for before and after experiments with prompts, models, tools or code. Includes an offline paired comparison."
---

# Compare evaluations

Define the behavior, rubric and unit being tested before comparing. Freeze the input, reference answer, context snapshot and tool fixtures. Use a stable case ID and a digest of that frozen material for each case. Keep artifacts and raw records in the private project. Record model, prompt, code and parameter versions separately. Identify every changed variable.

Use saved results first. Never submit data to a provider, spend money or trigger production actions as part of this offline check. Record retries and failures. Include their cost and end-to-end elapsed time in the case totals. Flag missing metering. Never assume missing usage was free.

For binary judgments, prepare two JSONL files with one record per case. This example uses invented data and a shortened illustrative digest.

```json
{"id":"case-a","input_hash":"sha256:0123abcd","passed":true,"cost_usd":0.004,"latency_ms":180}
```

Run from this skill's directory with Python 3.9 or newer.

```sh
python3 scripts/compare.py baseline.jsonl candidate.jsonl
```

The script requires a complete one-to-one match on IDs and input hashes. Costs and latencies can be null. Only pairs measured on both sides enter each metric. Cost is USD per case. Latency uses nearest-rank p50 and p95 in milliseconds. The output includes changed case IDs, so keep it private.

Read individual regressions before accepting aggregate gains. Separate model agreement from correctness. Show the number of cases, improvements, regressions, unchanged failures, measurement coverage and selection bias. A curated edge-case sample cannot estimate production frequency. For noisy results, repeat on the same frozen cases and report variation. Keep a held-out set and have a reviewer confirm ambiguous labels.
