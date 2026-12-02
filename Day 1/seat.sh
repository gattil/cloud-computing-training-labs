#!/usr/bin/env bash
# Works out which student "seat" you are signed in as, so every lab resource
# gets your own prefix (s07-...) and nobody overwrites anybody else's work.
# Sourced by the labs' deploy.sh scripts; you do not run it directly.

# Prints the seat id (e.g. s07) for a seat role ARN, fails for anything else.
seat_from_arn() {
  if [[ "$1" =~ :assumed-role/student-(s[0-9]{2})/ ]]; then
    echo "${BASH_REMATCH[1]}"
  else
    echo "You are not signed in as a student seat ($1)." >&2
    echo "Open the AWS workspace from the course portal and run this again there." >&2
    return 1
  fi
}

if [ "${1:-}" != "--no-detect" ]; then
  _arn=$(aws sts get-caller-identity --query Arn --output text) || exit 1
  SEAT=$(seat_from_arn "$_arn") || exit 1
  SESSION=${_arn##*/}
  ACCOUNT=$(aws sts get-caller-identity --query Account --output text) || exit 1
  LAB_REGION=eu-west-1
  echo "Signed in as seat $SEAT, deploying to $LAB_REGION"
fi
SAM_BUCKET="fhnw-labs-sam-$ACCOUNT-$LAB_REGION"
DATA_BUCKET="fhnw-labs-data-$ACCOUNT-$LAB_REGION"
export SEAT SESSION ACCOUNT LAB_REGION SAM_BUCKET DATA_BUCKET
