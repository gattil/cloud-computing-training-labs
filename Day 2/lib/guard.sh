#!/usr/bin/env bash
# Keeps teammates who share one seat from deploying the same stack at once.
# Sourced by the Day 2 deploy scripts after seat.sh; you do not run it directly.
# Needs SEAT, SESSION and DATA_BUCKET (all set by seat.sh).

_lock_key() { echo "$SEAT/.deploy-lock"; }

# Prints the session name (last part) of a seat role ARN.
session_from_arn() { echo "${1##*/}"; }

# Succeeds, and prints the status, when a CloudFormation stack is mid-update.
stack_busy() {
  local status
  status=$(aws cloudformation describe-stacks --stack-name "$1" \
    --query 'Stacks[0].StackStatus' --output text 2>/dev/null) || return 1
  case "$status" in *_IN_PROGRESS) echo "$status"; return 0 ;; esac
  return 1
}

# Succeeds when a lock started at $1 is at least 15 minutes old at time $2.
lock_is_stale() { [ $(($2 - $1)) -ge 900 ]; }

_tmp() { mktemp "${TMPDIR:-/tmp}/guard.XXXXXX"; }

# Exits with the standard message when $1 (aws error text) says the sign-in has expired.
_exit_if_expired() {
  if [[ "$1" == *ExpiredToken* || "$1" == *InvalidClientTokenId* ]]; then
    echo "Your session has expired (they last 1 hour). Click **Open AWS workspace** in the portal again. Your files in CloudShell are kept. If a deploy was running when it expired, run ./deploy.sh again." >&2
    exit 1
  fi
}

# Takes the team lock, or says who holds it. Removes your own leftover lock (your session
# expired mid-deploy), and with FORCE=1 a lock older than 15 min.
lock_acquire() {
  local f err body who started now try etag
  f=$(_tmp)
  for try in 1 2; do
    now=$(date +%s)
    echo "$SESSION $now" > "$f"
    if err=$(aws s3api put-object --bucket "$DATA_BUCKET" --key "$(_lock_key)" \
        --body "$f" --if-none-match '*' 2>&1 >/dev/null); then
      rm -f "$f"; return 0
    fi
    case "$err" in
      *PreconditionFailed*|*ConditionalRequestConflict*) ;;
      *) rm -f "$f"; _exit_if_expired "$err"; echo "$err" >&2; return 1 ;;
    esac
    # etag first: if the lock changes after this, the conditional delete below fails safely
    etag=$(aws s3api head-object --bucket "$DATA_BUCKET" \
      --key "$(_lock_key)" --query ETag --output text 2>/dev/null || true)
    body=$(aws s3 cp "s3://$DATA_BUCKET/$(_lock_key)" - 2>/dev/null || true)
    read -r who started _ <<< "$body"
    [[ "$started" =~ ^[1-9][0-9]*$ ]] || started=$now
    [[ "$who" =~ ^[A-Za-z0-9._@=,+-]+$ ]] || who=Someone
    if [ "$try" = 1 ] && [ -n "$etag" ] && { [ "$who" = "$SESSION" ] \
        || { [ "${FORCE:-}" = 1 ] && lock_is_stale "$started" "$now"; }; }; then
      if ! err=$(aws s3api delete-object --bucket "$DATA_BUCKET" --key "$(_lock_key)" \
          --if-match "$etag" 2>&1 >/dev/null); then
        case "$err" in
          *PreconditionFailed*) break ;; # someone else just took the lock
          *) rm -f "$f"; _exit_if_expired "$err"; echo "$err" >&2; return 1 ;;
        esac
      fi
    fi
  done
  rm -f "$f"
  echo "${who:-Someone} has been deploying for $(( (now - ${started:-$now}) / 60 )) min." \
    "Wait, or run again with FORCE=1 if that was more than 15 min ago."
  return 1
}

# Gives the lock back, but only if this session took it (and nobody replaced it meanwhile).
lock_release() {
  local body etag
  etag=$(aws s3api head-object --bucket "$DATA_BUCKET" --key "$(_lock_key)" \
    --query ETag --output text 2>/dev/null || true)
  body=$(aws s3 cp "s3://$DATA_BUCKET/$(_lock_key)" - 2>/dev/null || true)
  case "$body" in
    "$SESSION "*)
      [ -n "$etag" ] && { aws s3api delete-object --bucket "$DATA_BUCKET" \
        --key "$(_lock_key)" --if-match "$etag" >/dev/null 2>&1 || true; } ;;
  esac
  return 0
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
