#!/usr/bin/env bash
# Microscopy only: packs Pillow, numpy and scipy into a "layer", a box of libraries
# that you then attach to your function in the Lambda console.
# One person per team runs it once: ./layer.sh
set -euo pipefail
cd "$(dirname "$0")"
source lib/guard.sh
aws_or_explain sts get-caller-identity >/dev/null # explains an expired sign-in before seat.sh can fail
source "../Day 1/seat.sh"

D=$(mktemp -d "${TMPDIR:-/tmp}/layer.XXXXXX")
trap 'rm -rf "$D"' EXIT

# 1. Download the libraries. They must fit Lambda's computer (Linux, Python 3.12), not CloudShell's.
echo "Downloading Pillow, numpy and scipy (about a minute)..."
python3 -m pip install --quiet --disable-pip-version-check --no-cache-dir --target "$D/python" \
  --platform manylinux2014_x86_64 --implementation cp --python-version 3.12 --only-binary=:all: \
  -r scenarios/microscopy/app/requirements.txt

# 2. Lambda allows 250 MB for code plus layers: leave out the libraries' own test files.
find "$D/python" -type d \( -name tests -o -name __pycache__ \) -prune -exec rm -rf {} +
(cd "$D" && zip -qr layer.zip python)

# 3. Upload the zip file and publish it as a layer. It is too big to send directly, so it goes through S3.
KEY="$SEAT/day2/layer.zip"
aws_or_explain s3 cp --quiet "$D/layer.zip" "s3://$SAM_BUCKET/$KEY"
ARN=$(aws_or_explain lambda publish-layer-version --region "$LAB_REGION" \
  --layer-name "$SEAT-day2-libs" --content "S3Bucket=$SAM_BUCKET,S3Key=$KEY" \
  --compatible-runtimes python3.12 --compatible-architectures x86_64 \
  --query LayerVersionArn --output text)

echo
echo "Your layer is ready. Copy this line (its ARN), you paste it in the Lambda console:"
echo
echo "  $ARN"
