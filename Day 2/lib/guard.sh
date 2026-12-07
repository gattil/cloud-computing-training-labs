#!/usr/bin/env bash
# Small helpers shared by the Day 2 scripts; you do not run this file directly.

# Prints the status of a CloudFormation stack; prints nothing when the stack does not exist.
stack_status() {
  aws cloudformation describe-stacks --stack-name "$1" \
    --query 'Stacks[0].StackStatus' --output text 2>/dev/null || true
}

_tmp() { mktemp "${TMPDIR:-/tmp}/guard.XXXXXX"; }

# Exits with the standard message when $1 (aws error text) says the sign-in has expired.
_exit_if_expired() {
  if [[ "$1" == *ExpiredToken* || "$1" == *InvalidClientTokenId* ]]; then
    echo "Your session has expired (they last 1 hour). Click **Open AWS workspace** in the portal again. Your files in CloudShell are kept, and so is everything you saved in the console." >&2
    exit 1
  fi
}

# Runs aws; if the sign-in has expired, explains what to do instead of showing the raw error.
aws_or_explain() {
  local errf rc=0 err
  errf=$(_tmp)
  aws "$@" 2>"$errf" || rc=$?
  err=$(cat "$errf"); rm -f "$errf"
  _exit_if_expired "$err"
  [ -n "$err" ] && echo "$err" >&2
  return $rc
}
