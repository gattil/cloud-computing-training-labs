#!/usr/bin/env bash
# Creates your team's empty project: a function, a table and a workflow.
# One person per team runs it once, at the start: ./setup.sh <qc|microscopy|tracker>
# After that you fill the three in yourself, in the AWS console.
# Run it again any time to see the links: it never changes a project that already exists.
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
  qc|microscopy|tracker) SCENARIO=$1 ;;
  *) echo "Usage: ./setup.sh <qc|microscopy|tracker>"; exit 1 ;;
esac
source lib/guard.sh
aws_or_explain sts get-caller-identity >/dev/null # explains an expired sign-in before seat.sh can fail
source "../Day 1/seat.sh"

STACK="$SEAT-day2"
STATUS=$(stack_status "$STACK")
case "$STATUS" in
  "") ;;
  ROLLBACK_COMPLETE) # what a failed first setup leaves behind; it blocks every new try
    echo "Removing what is left of a failed setup..."
    aws_or_explain cloudformation delete-stack --region "$LAB_REGION" --stack-name "$STACK"
    aws_or_explain cloudformation wait stack-delete-complete --region "$LAB_REGION" --stack-name "$STACK"
    STATUS="" ;;
  *_IN_PROGRESS)
    echo "A teammate is setting up your project right now ($STATUS). Wait two minutes and run this again."
    exit 1 ;;
esac

if [ -z "$STATUS" ]; then
  # Copy only handler.py, so your function holds just that file (no Dockerfile or tests).
  W=$(mktemp -d "${TMPDIR:-/tmp}/setup.XXXXXX")
  trap 'rm -rf "$W"' EXIT
  cp -R "scenarios/$SCENARIO/." "$W/"
  rm -rf "$W/app" && mkdir "$W/app"
  cp "scenarios/$SCENARIO/app/handler.py" "$W/app/"
  sam deploy \
    --template-file "$W/template.yaml" \
    --stack-name "$STACK" \
    --region "$LAB_REGION" \
    --s3-bucket "$SAM_BUCKET" \
    --s3-prefix "$SEAT/day2" \
    --parameter-overrides "SeatPrefix=$SEAT" "DataBucket=$DATA_BUCKET" \
    --no-confirm-changeset
  echo
  echo "Your project is ready."
else
  # Setting up again would replace what your team typed in the console with the empty start.
  echo
  echo "Your team already has its project. Nothing was changed."
fi

C="https://$LAB_REGION.console.aws.amazon.com"
cat <<EOF
Open these in your browser (hold Ctrl or Cmd and click):

  Files     $C/s3/buckets/$DATA_BUCKET?region=$LAB_REGION&prefix=$SEAT/
  Function  $C/lambda/home?region=$LAB_REGION#/functions/$SEAT-day2-process?tab=code
  Table     $C/dynamodbv2/home?region=$LAB_REGION#item-explorer?table=$SEAT-day2-results
  Workflow  $C/states/home?region=$LAB_REGION#/statemachines/view/arn:aws:states:$LAB_REGION:$ACCOUNT:stateMachine:$SEAT-day2-pipeline

Your function's ARN (its full name; you need it in milestone 4):

  arn:aws:lambda:$LAB_REGION:$ACCOUNT:function:$SEAT-day2-process
EOF
