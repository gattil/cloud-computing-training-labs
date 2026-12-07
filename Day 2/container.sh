#!/usr/bin/env bash
# Stretch goal: packs scenarios/<scenario>/app into a container and runs it as a second
# function, next to the one you edit in the console. It does not touch that one.
# Run it from this folder: ./container.sh <qc|microscopy|tracker>
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
  qc|microscopy|tracker) SCENARIO=$1 ;;
  *) echo "Usage: ./container.sh <qc|microscopy|tracker>"; exit 1 ;;
esac
source lib/guard.sh
aws_or_explain sts get-caller-identity >/dev/null # explains an expired sign-in before seat.sh can fail
source "../Day 1/seat.sh"

STACK="$SEAT-day2-container"
STATUS=$(stack_status "$STACK")
case "$STATUS" in
  *_IN_PROGRESS)
    echo "A teammate is running this right now ($STATUS). Wait a few minutes and run again."
    exit 1 ;;
  ROLLBACK_COMPLETE) # what a failed first run leaves behind; it blocks every new try
    aws_or_explain cloudformation delete-stack --region "$LAB_REGION" --stack-name "$STACK"
    aws_or_explain cloudformation wait stack-delete-complete --region "$LAB_REGION" --stack-name "$STACK" ;;
esac

REGISTRY="$ACCOUNT.dkr.ecr.$LAB_REGION.amazonaws.com"
# A new tag on every run, so AWS notices that the image changed.
IMAGE="$REGISTRY/$SEAT-lab2:day2-$(date +%Y%m%d%H%M%S)"

# 1. Build the container image (linux/amd64 is what Lambda runs by default)
BUILDX_NO_DEFAULT_ATTESTATIONS=1 docker build --platform linux/amd64 -t "$IMAGE" "scenarios/$SCENARIO/app"

# 2. Log in to the image registry (ECR) and upload the image
PASSWORD=$(aws_or_explain ecr get-login-password --region "$LAB_REGION")
echo "$PASSWORD" | docker login --username AWS --password-stdin "$REGISTRY"
docker push "$IMAGE"

# 3. Create (or update) the second function from container.yaml
sam deploy \
  --template-file container.yaml \
  --stack-name "$STACK" \
  --region "$LAB_REGION" \
  --image-repository "$REGISTRY/$SEAT-lab2" \
  --parameter-overrides "SeatPrefix=$SEAT" "ImageUri=$IMAGE" "DataBucket=$DATA_BUCKET" \
  --no-confirm-changeset \
  --no-fail-on-empty-changeset

echo
echo "Your container function is ready: $SEAT-day2-process-container"
