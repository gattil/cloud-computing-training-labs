#!/usr/bin/env bash
# Builds your container, stores it in AWS and deploys the team project.
# Run it from this folder: ./deploy.sh <qc|microscopy|tracker>
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
  qc|microscopy|tracker) SCENARIO=$1 ;;
  *) echo "Usage: ./deploy.sh <qc|microscopy|tracker>"; exit 1 ;;
esac
source lib/guard.sh
aws_or_explain sts get-caller-identity >/dev/null # explains an expired sign-in before seat.sh can fail
source "../Day 1/seat.sh"

if STATUS=$(stack_busy "$SEAT-day2"); then
  echo "Your stack is still updating ($STATUS). Wait a few minutes and run again."
  exit 1
fi
lock_acquire || exit 1
trap lock_release EXIT
team_check "$SCENARIO" || exit 1
SNAPSHOT=$(team_snapshot "$SCENARIO")
trap 'lock_release; rm -rf "$SNAPSHOT"' EXIT

REGISTRY="$ACCOUNT.dkr.ecr.$LAB_REGION.amazonaws.com"
# A new tag on every run, so AWS notices that the image changed.
IMAGE="$REGISTRY/$SEAT-lab2:day2-$(date +%Y%m%d%H%M%S)"

# 1. Build the container image (linux/amd64 is what Lambda runs by default)
BUILDX_NO_DEFAULT_ATTESTATIONS=1 docker build --platform linux/amd64 -t "$IMAGE" "scenarios/$SCENARIO/app"

# 2. Log in to the image registry (ECR) and upload the image
PASSWORD=$(aws_or_explain ecr get-login-password --region "$LAB_REGION")
echo "$PASSWORD" | docker login --username AWS --password-stdin "$REGISTRY"
docker push "$IMAGE"

# 3. Deploy: create (or update) the project from template.yaml
sam deploy \
  --template-file "scenarios/$SCENARIO/template.yaml" \
  --stack-name "$SEAT-day2" \
  --region "$LAB_REGION" \
  --s3-bucket "$SAM_BUCKET" \
  --s3-prefix "$SEAT/day2" \
  --image-repository "$REGISTRY/$SEAT-lab2" \
  --parameter-overrides "SeatPrefix=$SEAT" "ImageUri=$IMAGE" "DataBucket=$DATA_BUCKET" \
  --no-confirm-changeset \
  --no-fail-on-empty-changeset

team_save "$SCENARIO" "$SNAPSHOT"

echo
echo "Deployed. Your files are now the team copy: teammates run ./sync.sh $SCENARIO to get them."
echo "What was created:"
aws_or_explain cloudformation describe-stacks --region "$LAB_REGION" --stack-name "$SEAT-day2" \
  --query 'Stacks[0].Outputs[].[OutputKey,OutputValue]' --output text
