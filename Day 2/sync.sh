#!/usr/bin/env bash
# Fetches the files of your team's last deploy into your CloudShell.
# Run it from this folder at the start of every milestone: ./sync.sh <qc|microscopy|tracker>
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
  qc|microscopy|tracker) SCENARIO=$1 ;;
  *) echo "Usage: ./sync.sh <qc|microscopy|tracker>"; exit 1 ;;
esac
source lib/guard.sh
aws_or_explain sts get-caller-identity >/dev/null # explains an expired sign-in before seat.sh can fail
source "../Day 1/seat.sh"

VERSION=$(team_version "$SCENARIO") || exit 1
if [ -z "$VERSION" ]; then
  echo "Nobody in your team has deployed $SCENARIO yet: nothing to fetch."
  exit 0
fi
team_fetch "$SCENARIO" "$VERSION"
