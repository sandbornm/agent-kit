#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=tests/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

compare_runs() {
  python3 "$ROOT/compare-evaluations/scripts/compare.py" "$TMP/baseline" "$TMP/candidate"
}

test_paired_verdicts_and_measurement_coverage() {
  cat >"$TMP/baseline" <<'DATA'
{"id":"a","input_hash":"x","passed":true,"cost_usd":1,"latency_ms":100}
{"id":"b","input_hash":"y","passed":false,"cost_usd":0,"latency_ms":300}
{"id":"c","input_hash":"z","passed":false,"cost_usd":30,"latency_ms":null}
DATA
  cat >"$TMP/candidate" <<'DATA'
{"id":"b","input_hash":"y","passed":true,"cost_usd":2,"latency_ms":250}
{"id":"c","input_hash":"z","passed":false,"cost_usd":null,"latency_ms":500}
{"id":"a","input_hash":"x","passed":false,"cost_usd":1,"latency_ms":80}
DATA
  compare_runs >"$TMP/result"
  python3 - "$TMP/result" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    result = json.load(f)
assert result["cases"] == 3
assert result["fixed"] == ["b"] and result["regressed"] == ["a"]
assert result["failed_both"] == result["passed_before"] == result["passed_after"] == 1
assert result["mean_cost_usd"] == {"pairs": 2, "before": 0.5, "after": 1.5}
assert result["latency_ms"] == {
    "pairs": 2, "before": {"p50": 100, "p95": 300}, "after": {"p50": 80, "p95": 250}
}
PY
}

test_incomparable_or_invalid_inputs_fail() {
  local row='{"id":"a","input_hash":"x","passed":true}' sample
  printf '%s\n' "$row" >"$TMP/baseline"
  for sample in '' "$row"$'\n'"$row" '{"id":"b","input_hash":"x","passed":true}' \
    '{"id":"a","input_hash":"z","passed":true}' '{"id":"a","input_hash":"x","passed":"true"}' \
    '{"id":"a","input_hash":"x","passed":true,"cost_usd":-2}' \
    '{"id":"a","input_hash":"x","passed":true,"latency_ms":NaN}'; do
    printf '%s' "$sample" >"$TMP/candidate"
    capture compare_runs
    assert_eq 2 "$status" "invalid input must stop the comparison"
  done
}

test_duplicate_keys_cannot_change_case_identity_or_verdict() {
  local field
  printf '%s\n' '{"id":"a","input_hash":"x","passed":false}' >"$TMP/baseline"
  for field in '"id":"other"' '"input_hash":"y"' '"passed":false'; do
    printf '{%s,"id":"a","input_hash":"x","passed":true}\n' "$field" >"$TMP/candidate"
    capture compare_runs
    assert_eq 2 "$status" "repeated key rejected"
    assert_contains "$out" "Duplicate JSON field" "duplicate field error"
  done
}

test_absent_metering_is_unknown() {
  printf '%s\n' '{"id":"a","input_hash":"x","passed":true}' >"$TMP/baseline"
  cp "$TMP/baseline" "$TMP/candidate"
  capture compare_runs
  assert_eq 0 "$status" "valid input"
  assert_contains "$out" '"pairs": 0' "coverage"
  assert_contains "$out" '"after": null' "unknown cost"
}
run_tests
