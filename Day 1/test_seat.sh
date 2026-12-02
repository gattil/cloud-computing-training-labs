#!/usr/bin/env bash
# Self-check for seat.sh. Run: bash test_seat.sh
cd "$(dirname "$0")" || exit 1
source ./seat.sh --no-detect || { echo "FAIL: cannot load seat.sh"; exit 1; }

fail() { echo "FAIL: $1"; exit 1; }

out=$(seat_from_arn "arn:aws:sts::123456789012:assumed-role/student-s07/2026-12-02-s07") \
  || fail "seat arn rejected"
[ "$out" = "s07" ] || fail "expected s07, got '$out'"

out=$(seat_from_arn "arn:aws:sts::210987654321:assumed-role/AWSReservedSSO_AdministratorAccess_abc/me" 2>&1) \
  && fail "admin arn accepted"
[[ "$out" == *seat* ]] || fail "no helpful message for admin arn: '$out'"

seat_from_arn "arn:aws:iam::123456789012:user/example-user" >/dev/null 2>&1 \
  && fail "iam user accepted"

ACCOUNT=123456789012 LAB_REGION=eu-west-1 source ./seat.sh --no-detect
[ "$DATA_BUCKET" = "fhnw-labs-data-123456789012-eu-west-1" ] || fail "DATA_BUCKET is '$DATA_BUCKET'"

echo ok
