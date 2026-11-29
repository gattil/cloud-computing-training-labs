#!/usr/bin/env bash
# Builds your container, stores it in AWS and deploys it as a web service.
# Run it from this folder: ./deploy.sh
set -euo pipefail
cd "$(dirname "$0")"
source ../seat.sh

REGISTRY="$ACCOUNT.dkr.ecr.$LAB_REGION.amazonaws.com"
# A new tag on every run, so AWS notices that the image changed.
IMAGE="$REGISTRY/$SEAT-lab2:$(date +%Y%m%d%H%M%S)"

# 1. Build the container image from the Dockerfile (linux/amd64 is what Lambda runs by default)
# (the variable switches off build attestations, which Lambda cannot read)
BUILDX_NO_DEFAULT_ATTESTATIONS=1 docker build --platform linux/amd64 -t "$IMAGE" .

# 2. Log in to the image registry (ECR) and upload the image
aws ecr get-login-password --region "$LAB_REGION" \
  | docker login --username AWS --password-stdin "$REGISTRY"
docker push "$IMAGE"

# 3. Deploy: create (or update) the service from template.yaml
sam deploy \
  --template-file template.yaml \
  --stack-name "$SEAT-lab2" \
  --region "$LAB_REGION" \
  --s3-bucket "$SAM_BUCKET" \
  --s3-prefix "$SEAT/lab2" \
  --image-repository "$REGISTRY/$SEAT-lab2" \
  --parameter-overrides "SeatPrefix=$SEAT" "ImageUri=$IMAGE" \
  --no-confirm-changeset \
  --no-fail-on-empty-changeset

URL=$(aws cloudformation describe-stacks --region "$LAB_REGION" --stack-name "$SEAT-lab2" \
  --query "Stacks[0].Outputs[?OutputKey=='ServiceUrl'].OutputValue" --output text)

cat <<EOF

Deployed. Your service is live at:

  $URL

Try it from anywhere:

  curl -X POST ${URL}validate \\
    -H "Content-Type: application/json" \\
    -d '{"sequence": "ACGTACGT"}'
EOF
