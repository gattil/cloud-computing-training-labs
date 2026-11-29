#!/usr/bin/env bash
# Deploys your Lambda function to AWS. Run it from this folder: ./deploy.sh
set -euo pipefail
cd "$(dirname "$0")"
source ../seat.sh

# sam deploy uploads your code and asks CloudFormation to create the function.
# --stack-name          : the name of the "stack" (the set of resources) to create
# --s3-bucket/prefix    : where the zipped code is uploaded first
# --parameter-overrides : fills in SeatPrefix in template.yaml
sam deploy \
  --template-file template.yaml \
  --stack-name "$SEAT-lab1" \
  --region "$LAB_REGION" \
  --s3-bucket "$SAM_BUCKET" \
  --s3-prefix "$SEAT/lab1" \
  --parameter-overrides "SeatPrefix=$SEAT" \
  --no-confirm-changeset \
  --no-fail-on-empty-changeset

cat <<EOF

Deployed. Call your function in the cloud with:

  aws lambda invoke --region $LAB_REGION --function-name $SEAT-fasta-validator \\
    --cli-binary-format raw-in-base64-out --payload file://event.json out.json && cat out.json
EOF
