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

# --- Team copy ---------------------------------------------------------------
# Every successful deploy uploads the deployed files to $SEAT/team/<scenario>/, so the
# next deployer builds on top of it instead of silently undoing a teammate's work.
TEAM_FILES="app/handler.py app/requirements.txt template.yaml statemachine.asl.json"
_team_key() { echo "$SEAT/team/$1"; }

# Prints the version of the team copy of scenario $1; prints nothing when nobody deployed it yet.
# Lists first: the seat may only list its own folder, so reading a missing key gives AccessDenied, not 404.
team_version() {
  local key
  key=$(aws_or_explain s3api list-objects-v2 --bucket "$DATA_BUCKET" \
    --prefix "$(_team_key "$1")/version" --query 'Contents[0].Key' --output text) || return 1
  [ "$key" = None ] || [ -z "$key" ] && return 0
  aws_or_explain s3 cp "s3://$DATA_BUCKET/$(_team_key "$1")/version" -
}

# Succeeds when this CloudShell has the team's last deploy of scenario $1 (or there is none yet).
team_check() {
  local remote mine
  remote=$(team_version "$1") || return 1
  [ -z "$remote" ] && return 0
  mine=$(cat "scenarios/$1/.team-version" 2>/dev/null || true)
  [ "$remote" = "$mine" ] && return 0
  echo "A teammate deployed after your last sync. Run ./sync.sh $1 first, then deploy again."
  return 1
}

# Copies the files of scenario $1 into a new folder and prints it: the deploy saves this
# snapshot, not files you may be editing in another tab while it runs.
team_snapshot() {
  local f d
  d=$(mktemp -d "${TMPDIR:-/tmp}/team.XXXXXX")
  for f in $TEAM_FILES; do mkdir -p "$(dirname "$d/$f")"; cp "scenarios/$1/$f" "$d/$f"; done
  echo "$d"
}

# After a successful deploy: uploads snapshot $2 of scenario $1 as the team copy.
team_save() {
  local f v
  v="$SESSION $(date +%s)"
  for f in $TEAM_FILES; do
    aws_or_explain s3 cp --quiet "$2/$f" "s3://$DATA_BUCKET/$(_team_key "$1")/$f" || return 1
  done
  # version last: a sync that reads the files before it never records the new version
  echo "$v" | aws_or_explain s3 cp --quiet - "s3://$DATA_BUCKET/$(_team_key "$1")/version" || return 1
  _team_base "$1" "$2"
  echo "$v" > "scenarios/$1/.team-version"
}

# Remembers the files of scenario $1 just synced or deployed (from folder $2), so a later
# sync can tell your own edits from files that are only older.
_team_base() {
  local f
  for f in $TEAM_FILES; do
    mkdir -p "$(dirname "scenarios/$1/.team-base/$f")"; cp "$2/$f" "scenarios/$1/.team-base/$f"
  done
}

# Succeeds when you edited file $2 of scenario $1 since your last sync or deploy
# (before the first one: since you cloned the code; outside git: whenever it exists).
_team_edited() {
  local dir="scenarios/$1"
  [ -f "$dir/$2" ] || return 1
  [ -f "$dir/.team-base/$2" ] && { ! cmp -s "$dir/$2" "$dir/.team-base/$2"; return; }
  ! git -C "$dir" diff --quiet -- "$2" 2>/dev/null
}

# Replaces this CloudShell's files of scenario $1 with the team copy (version $2).
# A file you edited since your last sync or deploy is kept next to it as <file>.mine.
team_fetch() {
  local f tmp dir="scenarios/$1" kept=""
  tmp=$(_tmp)
  for f in $TEAM_FILES; do
    aws_or_explain s3 cp --quiet "s3://$DATA_BUCKET/$(_team_key "$1")/$f" "$tmp" || { rm -f "$tmp"; return 1; }
    if ! cmp -s "$tmp" "$dir/$f"; then
      _team_edited "$1" "$f" && cp "$dir/$f" "$dir/$f.mine" && kept="$kept $dir/$f.mine"
      cp "$tmp" "$dir/$f"
    fi
  done
  rm -f "$tmp"
  _team_base "$1" "scenarios/$1"
  echo "$2" > "$dir/.team-version"
  echo "Your files now match your team's last deploy."
  [ -z "$kept" ] || echo "Your own versions were kept as:$kept (copy back any change you still need; delete them otherwise)."
  return 0
}
