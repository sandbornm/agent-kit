"""Compare paired JSONL runs without sending data anywhere."""
import argparse
import json
import math
from pathlib import Path


def unique_fields(pairs):
    row = dict(pairs)
    if len(row) != len(pairs):
        raise ValueError("Duplicate JSON field")
    return row


def load(path):
    rows = {}
    with path.open(encoding="utf-8") as stream:
        for number, line in enumerate(stream, 1):
            row = json.loads(line, object_pairs_hook=unique_fields)
            if not isinstance(row, dict) or any(
                not isinstance(row.get(key), str) or not row[key].strip()
                for key in ("id", "input_hash")
            ):
                raise ValueError(f"Line {number} requires an ID and input hash")
            if row["id"] in rows:
                raise ValueError(f"Duplicate case on line {number}")
            if not isinstance(row.get("passed"), bool):
                raise ValueError(f"Line {number} requires a boolean verdict")
            for key in ("cost_usd", "latency_ms"):
                value = row.get(key)
                if value is not None and (
                    type(value) not in (float, int) or not math.isfinite(value) or value < 0
                ):
                    raise ValueError(f"Invalid {key} on line {number}")
            rows[row["id"]] = row
    if not rows:
        raise ValueError("Empty evaluation")
    return rows


def compare(before, after):
    if before.keys() != after.keys():
        raise ValueError("Different case sets")
    if any(before[k]["input_hash"] != after[k]["input_hash"] for k in before):
        raise ValueError("Changed input hash")

    def measured(key, summarize):
        pairs = [(before[k].get(key), after[k].get(key)) for k in before]
        pairs = [(a, b) for a, b in pairs if a is not None and b is not None]
        if not pairs:
            return {"pairs": 0, "before": None, "after": None}
        a, b = zip(*pairs)
        return {"pairs": len(pairs), "before": summarize(a), "after": summarize(b)}

    def latency(values):
        ordered = sorted(values)
        return {f"p{q}": ordered[math.ceil(len(values) * q / 100) - 1] for q in (50, 95)}

    fixed, regressed = [], []
    for key in sorted(before):
        if before[key]["passed"] != after[key]["passed"]:
            (fixed if after[key]["passed"] else regressed).append(key)
    passed = sum(row["passed"] for row in before.values())
    return {
        "cases": len(before),
        "passed_before": passed,
        "passed_after": passed + len(fixed) - len(regressed),
        "fixed": fixed,
        "regressed": regressed,
        "failed_both": len(before) - passed - len(fixed),
        "mean_cost_usd": measured("cost_usd", lambda v: math.fsum(v) / len(v)),
        "latency_ms": measured("latency_ms", latency),
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    args = parser.parse_args()
    try:
        result = compare(load(args.baseline), load(args.candidate))
        print(json.dumps(result, allow_nan=False, indent=2))
    except (OSError, ValueError, OverflowError) as error:
        parser.error(str(error))
