#!/usr/bin/env bash
# Self-check for seat.sh. Run: bash test_seat.sh
cd "$(dirname "$0")" || exit 1
source ./seat.sh --no-detect || { echo "FAIL: cannot load seat.sh"; exit 1; }

fail() { echo "FAIL: $1"; exit 1; }

out=$(seat_from_arn "arn:aws:sts::640168425258:assumed-role/student-s07/2026-12-02-s07") \
  || fail "seat arn rejected"
[ "$out" = "s07" ] || fail "expected s07, got '$out'"

out=$(seat_from_arn "arn:aws:sts::088391093549:assumed-role/AWSReservedSSO_AdministratorAccess_abc/me" 2>&1) \
  && fail "admin arn accepted"
[[ "$out" == *seat* ]] || fail "no helpful message for admin arn: '$out'"

seat_from_arn "arn:aws:iam::640168425258:user/portal-broker" >/dev/null 2>&1 \
  && fail "broker user accepted"

echo ok
