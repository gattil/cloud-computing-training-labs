#!/usr/bin/env bash
# Checks whether a step of the team project worked, by looking at what is in AWS.
# Run it from this folder: ./check.sh <store|process|record|chain|fanout>
set -euo pipefail
cd "$(dirname "$0")"
USAGE="Usage: ./check.sh <store|process|record|chain|fanout>"
case "${1:-}" in store|process|record|chain|fanout) ;; *) echo "$USAGE"; exit 1 ;; esac
source lib/guard.sh
aws_or_explain sts get-caller-identity >/dev/null # explains an expired sign-in before seat.sh can fail
source "../Day 1/seat.sh"

ok()  { echo "✅ $1"; exit 0; }
bad() { echo "❌ $1 — hint: $2"; exit 1; }

# Runs aws with a "not found" error kept quiet, so the caller can say it in plain words.
# An expired sign-in still gets the standard message and ends the whole script, even inside $(...).
quiet() {
  local e err rc=0
  e=$(mktemp "${TMPDIR:-/tmp}/check.XXXXXX")
  aws "$@" 2>"$e" || rc=$?
  err=$(cat "$e"); rm -f "$e"
  (_exit_if_expired "$err") || kill -TERM $$
  return $rc
}
OUT=""
trap 'exit 1' TERM
trap 'rm -f "$OUT"' EXIT

# Your files in the input/ folder, one per line ("folders" and the broken/ folder do not count).
input_keys() {
  local raw
  raw=$(aws_or_explain s3api list-objects-v2 --bucket "$DATA_BUCKET" --prefix "$SEAT/input/" \
    --query 'Contents[].Key' --output text) || exit 1
  echo "$raw" | tr '\t' '\n' | { grep -v -e '^None$' -e '/$' || true; }
}
# How many items are in the results table.
result_count() {
  quiet dynamodb scan --table-name "$SEAT-day2-results" --select COUNT \
    --query Count --output text
}
MACHINE="arn:aws:states:$LAB_REGION:$ACCOUNT:stateMachine:$SEAT-day2-pipeline"
# Prints the newest run's status, or the ARN of a successful one when $1 is given.
run_info() {
  if [ -n "${1:-}" ]; then
    quiet stepfunctions list-executions --state-machine-arn "$MACHINE" \
      --status-filter SUCCEEDED --max-results 1 --query 'executions[0].executionArn' --output text
  else
    quiet stepfunctions list-executions --state-machine-arn "$MACHINE" \
      --max-results 1 --query 'executions[0].status' --output text
  fi
}

KEYS=$(input_keys)
case "$1" in
  store)
    [ -n "$KEYS" ] || bad "No files in $SEAT/input/ yet" "upload your files (Store step)"
    ok "$(echo "$KEYS" | wc -l | tr -d ' ') file(s) in $SEAT/input/" ;;
  process)
    quiet lambda get-function --function-name "$SEAT-day2-process" >/dev/null \
      || bad "Function $SEAT-day2-process does not exist" "run ./setup.sh <scenario>"
    [ -n "$KEYS" ] || bad "No files in $SEAT/input/ yet" "upload a file first (Store step)"
    OUT=$(mktemp "${TMPDIR:-/tmp}/check.XXXXXX")
    quiet lambda invoke --function-name "$SEAT-day2-process" \
      --cli-binary-format raw-in-base64-out --payload "$(jq -nc --arg k "${KEYS%%$'\n'*}" '{key:$k}')" "$OUT" >/dev/null \
      || { rm -f "$OUT"; bad "The function $SEAT-day2-process failed to run" "open it in the Lambda console and run a test (Process step)"; }
    if jq -e .errorMessage "$OUT" >/dev/null 2>&1; then
      MSG=$(jq -r .errorMessage "$OUT"); rm -f "$OUT"
      bad "The function failed: $MSG" "fix analyse() in the Lambda console, then click Deploy"
    fi
    grep -q '"sampleId"' "$OUT" || { rm -f "$OUT"; bad "The function answer has no sampleId" "see the Process step"; }
    rm -f "$OUT"; ok "The process function returns a sampleId" ;;
  record)
    R=$(result_count) || bad "Table $SEAT-day2-results does not exist yet" "run ./setup.sh <scenario>"
    [ "$R" -ge 1 ] || bad "Table $SEAT-day2-results is empty" "see the Record step"
    ok "Results table has items" ;;
  chain)
    STATUS=$(run_info) || bad "State machine $SEAT-day2-pipeline does not exist yet" "run ./setup.sh <scenario>"
    [ "$STATUS" != None ] || bad "No pipeline run yet" "start one in the Step Functions console (Chain step)"
    [ "$STATUS" != RUNNING ] || bad "The last pipeline run is still running" "wait a minute and run ./check.sh chain again"
    [ "$STATUS" = SUCCEEDED ] || bad "The last pipeline run is $STATUS" "open it in the Step Functions console and find the red step"
    N=$(echo "$KEYS" | grep -c . || true)
    R=$(result_count) || bad "Table $SEAT-day2-results does not exist yet" "run ./setup.sh <scenario>"
    # compares counts on purpose: a student's chain may write a different key per file, so no per-key match
    [ "$R" -ge "$N" ] || bad "Table has $R of $N items, one per input file expected" "see the Chain step"
    ok "Pipeline succeeded and the table has $R items for $N files" ;;
  fanout)
    DEF=$(quiet stepfunctions describe-state-machine --state-machine-arn "$MACHINE" \
      --query definition --output text) || bad "State machine $SEAT-day2-pipeline does not exist yet" "run ./setup.sh <scenario>"
    MAPS=$(echo "$DEF" | jq '[.. | objects | select(.Type == "Map")]')
    [ "$(echo "$MAPS" | jq length)" -ge 1 ] || bad "No Map state in $SEAT-day2-pipeline" "see the Fan-out step"
    echo "$MAPS" | jq -e 'any(.[]; (.ItemProcessor.ProcessorConfig.Mode // "INLINE") == "DISTRIBUTED") | not' >/dev/null \
      || bad "The Map state is not inline (Distributed Map is not allowed here)" "remove ProcessorConfig Mode DISTRIBUTED"
    echo "$MAPS" | jq -e 'all(.[]; (.MaxConcurrency // 0) >= 1 and .MaxConcurrency <= 10)' >/dev/null \
      || bad "Every Map state needs MaxConcurrency between 1 and 10" "see the Fan-out step"
    DONE=$(run_info ok) || bad "State machine $SEAT-day2-pipeline does not exist yet" "run ./setup.sh <scenario>"
    [ "$DONE" != None ] || bad "No successful run of the pipeline yet" "start one after fanning out"
    ok "Map state with MaxConcurrency 10 or less and a successful run" ;;
esac
