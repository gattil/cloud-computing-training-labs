#!/usr/bin/env bash
# Self-check for guard.sh. Run: bash "Day 2/lib/test_guard.sh"
cd "$(dirname "$0")" || exit 1
fail() { echo "FAIL: $1"; exit 1; }

SEAT=s07; SESSION=2026-12-09-s07-a1b2c3d4; DATA_BUCKET=test-bucket
source ./guard.sh || fail "cannot load guard.sh"

D=$(mktemp -d "${TMPDIR:-/tmp}/guard.XXXXXX"); LOG=$D/calls; : > "$LOG"
# Stub: no network. Behaviour comes from variables; every call is logged.
aws() {
  echo "$*" >> "$LOG"
  case "$1 $2" in
    "cloudformation describe-stacks")
      [ "$STACK_STATUS" = missing ] && { echo "Stack does not exist" >&2; return 1; }
      echo "$STACK_STATUS" ;;
    "s3api put-object")
      [ -f "$D/deleted" ] && return 0
      case "$PUT" in
        lost) echo "An error occurred (PreconditionFailed) 412" >&2; return 1 ;;
        conflict) echo "An error occurred (ConditionalRequestConflict) 409" >&2; return 1 ;;
        expired) echo "An error occurred (ExpiredToken)" >&2; return 1 ;;
        other) echo "An error occurred (AccessDenied) request 4120" >&2; return 1 ;;
      esac ;;
    "s3 cp") [ "$LOCK_BODY" = MISSING ] && return 1; echo "$LOCK_BODY" ;;
    "s3api head-object") [ "$LOCK_BODY" = MISSING ] && return 1; echo '"etag1"' ;;
    "s3api delete-object")
      [ "$DEL" = lost ] && { echo "An error occurred (PreconditionFailed)" >&2; return 1; }
      touch "$D/deleted" ;;
    "sts get-caller-identity") echo "An error occurred (ExpiredToken)" >&2; return 255 ;;
  esac
}
reset() { : > "$LOG"; rm -f "$D/deleted"; unset FORCE; PUT=lost; DEL=ok; }
calls() { grep -c "$1" "$LOG"; }

[ "$(session_from_arn "arn:aws:sts::123456789012:assumed-role/student-s07/2026-12-09-s07-a1b2c3d4")" = "2026-12-09-s07-a1b2c3d4" ] \
  || fail "session_from_arn"

lock_is_stale 1000 1899 && fail "899 s counted as stale"
lock_is_stale 1000 1900 || fail "900 s not stale"

STACK_STATUS=UPDATE_IN_PROGRESS
out=$(stack_busy s07-lab3) || fail "in-progress stack not busy"
[ "$out" = UPDATE_IN_PROGRESS ] || fail "status not printed: '$out'"
STACK_STATUS=UPDATE_COMPLETE; stack_busy s07-lab3 >/dev/null && fail "complete stack busy"
STACK_STATUS=missing; stack_busy s07-lab3 >/dev/null && fail "missing stack busy"

now=$(date +%s)
reset; LOCK_BODY="2026-12-09-s07-ffff0000 $((now - 120))"
out=$(lock_acquire 2>&1) && fail "lost race returned 0"
[[ "$out" == *ffff0000* && "$out" == *"2 min"* ]] || fail "bad busy message: '$out'"
[ "$(calls delete-object)" = 0 ] || fail "deleted without FORCE"

reset; PUT=ok; lock_acquire >/dev/null || fail "free lock not acquired"
grep -q -- "--if-none-match" "$LOG" || fail "put-object not conditional"

reset; FORCE=1; LOCK_BODY="2026-12-09-s07-ffff0000 $((now - 1200))"
lock_acquire >/dev/null 2>&1 || fail "stale lock not taken over"
[ "$(calls delete-object)" = 1 ] || fail "stale lock not deleted"
[ "$(calls put-object)" = 2 ] || fail "put-object not retried"
grep -q -- '--if-match "etag1"' "$LOG" || fail "delete not conditional"

# own leftover lock (session expired mid-deploy): taken over without FORCE, whatever its age
reset; LOCK_BODY="$SESSION $((now - 60))"
lock_acquire >/dev/null 2>&1 || fail "own lock not taken over"
[ "$(calls delete-object)" = 1 ] || fail "own lock not deleted"
grep -q -- '--if-match "etag1"' "$LOG" || fail "own-lock delete not conditional"
# leading zero in started must not break the arithmetic
reset; LOCK_BODY="2026-12-09-s07-ffff0000 0000000010"
out=$(lock_acquire 2>&1); [[ "$out" == *"ffff0000 has been deploying for 0 min"* ]] || fail "leading zero: '$out'"

reset; FORCE=1; DEL=lost; LOCK_BODY="2026-12-09-s07-ffff0000 $((now - 1200))"
out=$(lock_acquire 2>&1) && fail "lost delete race returned 0"
[[ "$out" == *ffff0000* ]] || fail "no busy message after lost delete: '$out'"
[ "$(calls put-object)" = 1 ] || fail "retried put after lost delete"

reset; PUT=conflict; LOCK_BODY="2026-12-09-s07-ffff0000 $now"
out=$(lock_acquire 2>&1) && fail "409 returned 0"
[[ "$out" == *ffff0000* ]] || fail "409 not busy: '$out'"
reset; PUT=other; out=$(lock_acquire 2>&1) && fail "other error returned 0"
[[ "$out" == *AccessDenied* && "$out" != *"deploying for"* ]] || fail "412-in-text treated as held: '$out'"
reset; PUT=expired; out=$( (set -euo pipefail; lock_acquire) 2>&1 ); rc=$?
[ "$rc" = 1 ] && [[ "$out" == *"in the portal again"* ]] || fail "expired lock_acquire: $rc '$out'"

reset; LOCK_BODY='x $(touch '"$D"'/pwned) a[$(touch '"$D"'/pwned2)]'
out=$(lock_acquire 2>&1); [ ! -e "$D/pwned" ] && [ ! -e "$D/pwned2" ] || fail "lock body was executed"
reset; LOCK_BODY='$(touch '"$D"'/pwned) 5'
out=$(lock_acquire 2>&1); [[ "$out" == *"Someone has been deploying for 0 min"* ]] || fail "bad who not sanitised: '$out'"; [ ! -e "$D/pwned" ] || fail "executed"

reset; FORCE=1; LOCK_BODY="2026-12-09-s07-ffff0000 $((now - 300))"
lock_acquire >/dev/null 2>&1 && fail "fresh lock taken over"
[ "$(calls delete-object)" = 0 ] || fail "fresh lock deleted"

reset; LOCK_BODY="2026-12-09-s07-ffff0000 $now"
lock_release; [ "$(calls delete-object)" = 0 ] || fail "released someone else's lock"
LOCK_BODY="${SESSION}0 $now"
lock_release; [ "$(calls delete-object)" = 0 ] || fail "released a prefix-named session's lock"
LOCK_BODY="$SESSION $now"
lock_release; [ "$(calls delete-object)" = 1 ] || fail "own lock not released"
grep -q -- '--if-match "etag1"' "$LOG" || fail "release not conditional"
reset; LOCK_BODY=MISSING
( set -euo pipefail; lock_release ) || fail "release on missing lock exits under set -e"

out=$( (aws_or_explain sts get-caller-identity) 2>&1 ); rc=$?
[ "$rc" = 1 ] || fail "expired token exit code $rc"
[[ "$out" == *"in the portal again"* ]] || fail "no portal hint: '$out'"

LOCK_BODY=x
out=$( (set -euo pipefail; aws_or_explain sts get-caller-identity) 2>&1 ); rc=$?
[ "$rc" = 1 ] && [[ "$out" == *"in the portal again"* ]] || fail "set -e: rc=$rc '$out'"
[ "$(ls "${TMPDIR:-/tmp}" | grep -c "^guard\.")" = 1 ] || fail "temp file left behind" # only $D remains

rm -rf "$D"
echo ok
