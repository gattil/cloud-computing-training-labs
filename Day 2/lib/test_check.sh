#!/usr/bin/env bash
# Self-check for check.sh and setup.sh. Run: bash "Day 2/lib/test_check.sh"
cd "$(dirname "$0")/.." || exit 1
fail() { echo "FAIL: $1"; exit 1; }
command -v jq >/dev/null || fail "jq is needed for these tests"

D=$(mktemp -d "${TMPDIR:-/tmp}/checktest.XXXXXX"); mkdir "$D/bin"
# Stub aws on PATH: no network, answers come from the variables the tests set.
cat > "$D/bin/aws" <<'STUB'
#!/usr/bin/env bash
[ "${LATE:-}" = inv ] && [ "$2" = invoke ] && { echo "An error occurred (ExpiredToken)" >&2; exit 255; }
case "$1" in lambda|dynamodb|stepfunctions)
  [ "${LATE:-}" = 1 ] && { echo "An error occurred (ExpiredToken)" >&2; exit 255; } ;;
esac
case "$1 $2" in
  "sts get-caller-identity")
    [ "${EXPIRED_STS:-}" = 1 ] && { echo "An error occurred (ExpiredToken)" >&2; exit 255; }
    [[ "$*" == *Account* ]] && echo 123456789012 || echo "arn:aws:sts::123456789012:assumed-role/student-s07/2026-12-09-s07-a1b2c3d4" ;;
  "cloudformation describe-stacks") echo "${STACK_STATUS:-}" ;;
  "s3api list-objects-v2")
    [ "${EXPIRED:-}" = 1 ] && { echo "An error occurred (ExpiredToken)" >&2; exit 255; }
    echo "${KEYS:-None}" ;;
  "lambda get-function") [ "${FN:-yes}" = yes ] || { echo "ResourceNotFoundException" >&2; exit 254; } ;;
  "lambda invoke") eval "out=\${$#}"; echo "${INVOKED:-"{}"}" > "$out" ;;
  "dynamodb scan") [ "${NOTABLE:-}" = 1 ] && { echo "ResourceNotFoundException" >&2; exit 254; }; echo "${COUNT:-0}" ;;
  "stepfunctions list-executions"|"stepfunctions describe-state-machine")
    [ "${NOSM:-}" = 1 ] && { echo "StateMachineDoesNotExist" >&2; exit 254; }
    [ "$2" = describe-state-machine ] && { echo "${DEF:-}"; exit 0; }
    [[ "$*" == *SUCCEEDED* ]] && echo "${OKEXEC:-None}" || echo "${LAST:-None}" ;;
esac
STUB
# setup.sh must never reach sam in these tests
printf '#!/usr/bin/env bash\necho "SAM CALLED: $*"\n[ "$1" = deploy ] && echo "CODE: $(ls "$(dirname "$3")/app" 2>/dev/null)"; [ -f "$(dirname "$3")/statemachine.asl.json" ] && echo "WORKFLOW FILE OK"\n' > "$D/bin/sam"
chmod +x "$D/bin/aws" "$D/bin/sam"
export PATH="$D/bin:$PATH" TMPDIR="$D"

# run <check>: sets $out and $rc, runs with the same strict mode a student's shell gets
run() { out=$(bash check.sh "$@" 2>&1) && rc=0 || rc=$?; out=$(echo "$out" | grep -v "^Signed in"); }
want_ok()  { run "$@"; [ "$rc" = 0 ] && [[ "$out" == "✅"* ]] || fail "$* should pass: rc=$rc '$out'"; }
want_bad() { local needle=$1; shift; run "$@"
  [ "$rc" = 1 ] && [[ "$out" == *"❌"*"$needle"* ]] || fail "$* should fail with '$needle': rc=$rc '$out'"; }

# store
export KEYS="None"; want_bad "No files in s07/input/ yet" store
export KEYS="s07/input/"; want_bad "No files in s07/input/ yet" store # folder keys do not count
export KEYS="s07/input/a.csv"; want_ok store

# process
export FN=no; want_bad "Function s07-day2-process does not exist" process; [[ "$out" != *ResourceNotFound* ]] || fail "raw error shown: $out"
export FN=yes KEYS="None"; want_bad "No files in s07/input/ yet" process
export KEYS="s07/input/a.csv" INVOKED='{"error":"boom"}'; want_bad "sampleId" process
export INVOKED='{"errorMessage":"Milestone 2: your analysis goes here","errorType":"NotImplementedError"}'
want_bad "The function failed: Milestone 2: your analysis goes here" process; [[ "$out" == *"fix analyse()"* ]] || fail "no analyse hint: $out"
export INVOKED='{"sampleId":"S1"}'; want_ok process

# record
export COUNT=0; want_bad "s07-day2-results is empty" record
export COUNT=3; want_ok record

# chain
export LAST=None; want_bad "No pipeline run yet" chain
export LAST=FAILED; want_bad "FAILED" chain
export LAST=RUNNING; want_bad "still running" chain; [[ "$out" != *"red step"* ]] || fail "running told to find red step"
export LAST=SUCCEEDED KEYS="s07/input/a.csv	s07/input/b.csv" COUNT=1; want_bad "1 of 2" chain
export COUNT=2; want_ok chain

# fanout
mapdef() { echo "{\"StartAt\":\"M\",\"States\":{\"M\":{\"Type\":\"Map\",$1 \"End\":true}}}"; }
export OKEXEC=arn:x
export DEF='{"StartAt":"A","States":{"A":{"Type":"Task","End":true}}}'; want_bad "Map" fanout
export DEF=$(mapdef '"MaxConcurrency":50,"ItemProcessor":{"StartAt":"X","States":{}},'); want_bad "MaxConcurrency" fanout
export DEF=$(mapdef '"ItemProcessor":{"StartAt":"X","States":{}},'); want_bad "MaxConcurrency" fanout
export DEF=$(mapdef '"MaxConcurrency":5,"ItemProcessor":{"ProcessorConfig":{"Mode":"DISTRIBUTED"}},'); want_bad "inline" fanout
export DEF=$(mapdef '"MaxConcurrency":5,"ItemProcessor":{"StartAt":"X","States":{}},'); export OKEXEC=None; want_bad "successful run" fanout; export OKEXEC=arn:x
want_ok fanout
export DEF=$(jq -nc '{StartAt:"M",States:{M:{Type:"Map",MaxConcurrency:5,ItemProcessor:{StartAt:"X",States:{N:{Type:"Map",MaxConcurrency:50,ItemProcessor:{StartAt:"Y",States:{}},End:true}}},Next:"Z"}}}'); want_bad "MaxConcurrency" fanout
export DEF=$(mapdef '"MaxConcurrency":10,"Iterator":{"StartAt":"X","States":{}},'); want_ok fanout

# expired sign-in: standard message, exit 1, not a raw error
export EXPIRED=1; run store; unset EXPIRED; [ "$rc" = 1 ] && [[ "$out" == *"in the portal again"* ]] || fail "no portal hint: $out"

# missing resources: plain message, no raw AWS error, exit 1
export NOTABLE=1 KEYS="s07/input/a.csv" LAST=SUCCEEDED
want_bad "Table s07-day2-results does not exist yet" record
want_bad "Table s07-day2-results does not exist yet" chain
unset NOTABLE; export NOSM=1
want_bad "State machine s07-day2-pipeline does not exist yet" chain
want_bad "State machine s07-day2-pipeline does not exist yet" fanout
[[ "$out" != *StateMachineDoesNotExist* ]] || fail "raw AWS error shown: '$out'"
unset NOSM

# expired at the very start (before seat.sh): standard message, exit 1, for both scripts
export EXPIRED_STS=1
run store; [ "$rc" = 1 ] && [[ "$out" == *"in the portal again"* && "$out" != *"ExpiredToken"* ]] || fail "check expired start: '$out'"
out=$(bash setup.sh qc 2>&1) && fail "setup ran with expired sign-in"
[[ "$out" == *"in the portal again"* && "$out" != *"ExpiredToken"* ]] || fail "setup expired start: '$out'"
unset EXPIRED_STS

# sign-in expires mid-run: standard message, no false "does not exist", exit 1, no temp file left
export LATE=1 KEYS="s07/input/a.csv" FN=yes
for c in process record chain fanout; do
  run $c
  [ "$rc" = 1 ] && [[ "$out" == *"in the portal again"* && "$out" != *"does not exist"* && "$out" != *"❌"* ]] \
    || fail "mid-run expiry on $c: rc=$rc '$out'"
done
[ "$(ls "$D" | grep -c '^check\.')" = 0 ] || fail "check temp file left behind"
export LATE=inv; run process
[ "$rc" = 1 ] && [[ "$out" == *"in the portal again"* && "$out" != *"❌"* ]] || fail "expiry during invoke: rc=$rc '$out'"
[ "$(ls "$D" | grep -c '^check\.')" = 0 ] || fail "invoke temp file left behind"
unset LATE

# unknown check and unknown scenario: friendly usage, exit 1, before any aws call
run nonsense; [ "$rc" = 1 ] && [[ "$out" == *"Usage"* ]] || fail "check usage: '$out'"
out=$(bash setup.sh nonsense 2>&1) && fail "setup accepted unknown scenario"
[[ "$out" == *"Usage"*"qc|microscopy|tracker"* ]] || fail "setup usage: '$out'"

# setup on a project that exists: changes nothing, shows the links, exit 0
out=$(STACK_STATUS=UPDATE_COMPLETE bash setup.sh qc 2>&1) || fail "setup on an existing project failed: '$out'"
[[ "$out" == *"Nothing was changed"* && "$out" == *"functions/s07-day2-process"* && "$out" != *"SAM CALLED"* ]] \
  || fail "setup on an existing project: '$out'"
# a teammate's setup is still running: wait, exit 1
out=$(STACK_STATUS=CREATE_IN_PROGRESS bash setup.sh qc 2>&1) && fail "setup ran during a teammate's setup"
[[ "$out" == *"Wait two minutes"* && "$out" != *"SAM CALLED"* ]] || fail "setup during setup: '$out'"
# no project yet: creates it without the container parameters
out=$(bash setup.sh qc 2>&1) || fail "first setup failed: '$out'"
[[ "$out" == *"SAM CALLED: deploy"*"/template.yaml"* && "$out" == *"CODE: handler.py"$'\n'* && "$out" == *"WORKFLOW FILE OK"* && "$out" == *"Your project is ready"* && "$out" != *ImageUri* ]] \
  || fail "first setup: '$out'"

rm -rf "$D"
echo ok
