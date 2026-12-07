#!/usr/bin/env bash
# Self-check for guard.sh. Run: bash "Day 2/lib/test_guard.sh"
cd "$(dirname "$0")" || exit 1
fail() { echo "FAIL: $1"; exit 1; }

source ./guard.sh || fail "cannot load guard.sh"

D=$(mktemp -d "${TMPDIR:-/tmp}/guard.XXXXXX")
# Stub: no network. Behaviour comes from variables.
aws() {
  case "$1 $2" in
    "cloudformation describe-stacks")
      [ "$STACK_STATUS" = missing ] && { echo "Stack does not exist" >&2; return 1; }
      echo "$STACK_STATUS" ;;
    "sts get-caller-identity") echo "An error occurred (ExpiredToken)" >&2; return 255 ;;
  esac
}

STACK_STATUS=CREATE_COMPLETE; [ "$(stack_status s07-day2)" = CREATE_COMPLETE ] || fail "status not printed"
STACK_STATUS=missing; out=$( (set -euo pipefail; stack_status s07-day2) 2>&1 ) || fail "missing stack exits under set -e"
[ -z "$out" ] || fail "missing stack printed '$out'"

out=$( (aws_or_explain sts get-caller-identity) 2>&1 ); rc=$?
[ "$rc" = 1 ] || fail "expired token exit code $rc"
[[ "$out" == *"in the portal again"* ]] || fail "no portal hint: '$out'"

out=$( (set -euo pipefail; aws_or_explain sts get-caller-identity) 2>&1 ); rc=$?
[ "$rc" = 1 ] && [[ "$out" == *"in the portal again"* ]] || fail "set -e: rc=$rc '$out'"
[ "$(ls "${TMPDIR:-/tmp}" | grep -c "^guard\.")" = 1 ] || fail "temp file left behind" # only $D remains

rm -rf "$D"
echo ok
