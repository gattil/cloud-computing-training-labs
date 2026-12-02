#!/usr/bin/env bash
# Deploys the web page to AWS as a Web Function. Run it from this folder: ./deploy.sh
set -euo pipefail
cd "$(dirname "$0")"
source ../seat.sh

# The page calls your Lab 1 function, so that must exist first.
if ! aws lambda get-function --function-name "$SEAT-fasta-validator" --region "$LAB_REGION" >/dev/null 2>&1; then
  echo "Your Lab 1 function $SEAT-fasta-validator is not deployed. Run ./deploy.sh in the Lab 1 folder first." >&2
  exit 1
fi

# Install only what the app needs to run; it is uploaded together with the code.
npm ci --omit=dev

# Same as Lab 1: upload the code, then CloudFormation creates the Web Function, its revision and its address.
sam deploy \
  --template-file template.yaml \
  --stack-name "$SEAT-lab3" \
  --region "$LAB_REGION" \
  --s3-bucket "$SAM_BUCKET" \
  --s3-prefix "$SEAT/lab3" \
  --parameter-overrides "SeatPrefix=$SEAT" \
  --no-confirm-changeset \
  --no-fail-on-empty-changeset

URL=$(aws cloudformation describe-stacks --stack-name "$SEAT-lab3" --region "$LAB_REGION" \
  --query "Stacks[0].Outputs[?OutputKey=='PageUrl'].OutputValue" --output text)
cat <<END

Deployed. Open your page in the browser:

  $URL
END
