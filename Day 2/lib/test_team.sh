#!/usr/bin/env bash
# Self-check for the team copy (guard.sh team_* and sync.sh). Run: bash "Day 2/lib/test_team.sh"
cd "$(dirname "$0")" || exit 1
fail() { echo "FAIL: $1"; exit 1; }

D=$(mktemp -d "${TMPDIR:-/tmp}/teamtest.XXXXXX"); mkdir -p "$D/bin" "$D/s3"
# Stub aws on PATH: S3 is the folder $D/s3; EXPIRED=1 makes every call fail like an expired sign-in.
cat > "$D/bin/aws" <<'STUB'
#!/usr/bin/env bash
[ "${EXPIRED:-}" = 1 ] && { echo "An error occurred (ExpiredToken)" >&2; exit 255; }
[ "$1" = sts ] && { [[ "$*" == *Account* ]] && echo 123456789012 || echo "arn:aws:sts::123456789012:assumed-role/student-s07/${STUB_SESSION:-a}"; exit 0; }
if [ "$1 $2" = "s3api list-objects-v2" ]; then # --bucket b --prefix p ...
  for f in "$S3/$6"*; do [ -f "$f" ] && { echo "${f#$S3/}"; exit 0; }; done; echo None; exit 0
fi
[ "$1 $2" = "s3 cp" ] || exit 0
# like the real seat policy: a missing key is AccessDenied, not 404
deny() { echo "fatal error: An error occurred (403) when calling the HeadObject operation: Forbidden" >&2; exit 1; }
shift 2; [ "$1" = --quiet ] && shift
src=$1 dst=$2
case "$src" in s3://*)
  f="$S3/${src#s3://*/}"; [ -f "$f" ] || deny
  [ "$dst" = - ] && cat "$f" || cp "$f" "$dst" ;;
*) f="$S3/${dst#s3://*/}"; mkdir -p "$(dirname "$f")"; [ "$src" = - ] && cat > "$f" || cp "$src" "$f" ;;
esac
STUB
chmod +x "$D/bin/aws"
export PATH="$D/bin:$PATH" S3="$D/s3" TMPDIR="$D"

# Two teammates' CloudShells: copies of the Day 2 folder (scenario qc only).
for who in A B; do
  mkdir -p "$D/$who/Day 2/scenarios" "$D/$who/Day 1"
  cp -R ../lib ../sync.sh "$D/$who/Day 2/"; cp -R ../scenarios/qc "$D/$who/Day 2/scenarios/"
  cp "../../Day 1/seat.sh" "$D/$who/Day 1/"
  git -C "$D/$who" init -q && git -C "$D/$who" add -A && git -C "$D/$who" -c user.name=t -c user.email=t@t commit -qm clone
done
A="$D/A/Day 2"; B="$D/B/Day 2"; H=scenarios/qc/app/handler.py
# deploy_as <who>: the team part of deploy.sh (docker and sam left out)
deploy_as() (
  cd "$D/$1/Day 2" && export STUB_SESSION=$1 && source "../Day 1/seat.sh" >/dev/null && source lib/guard.sh &&
  team_check qc && snap=$(team_snapshot qc) && { [ -z "${EDIT_DURING:-}" ] || echo "# edited during the deploy" >> "$H"; } &&
  team_save qc "$snap" && rm -rf "$snap"
)
sync_as() ( cd "$D/$1/Day 2" && STUB_SESSION=$1 bash sync.sh qc 2>&1 | grep -v "^Signed in" )

out=$(sync_as B); [[ "$out" == *"Nobody in your team has deployed"* ]] || fail "sync before any deploy: '$out'"

echo "# A's analysis" >> "$A/$H"
EDIT_DURING=1 deploy_as A >/dev/null || fail "first deploy blocked"
grep -q "A's analysis" "$S3/s07/team/qc/app/handler.py" || fail "A's handler not saved"
grep -q "edited during" "$S3/s07/team/qc/app/handler.py" && fail "team copy took an edit made during the deploy"
sed -i.bak '/edited during/d' "$A/$H" && rm "$A/$H.bak"
deploy_as A >/dev/null || fail "A blocked by own deploy"

echo "# B's workflow" >> "$B/scenarios/qc/statemachine.asl.json"
out=$(deploy_as B) && fail "stale B deploy not blocked"
[[ "$out" == *"./sync.sh qc first"* ]] || fail "block message: '$out'"
cmp -s "$S3/s07/team/qc/app/handler.py" "$A/$H" || fail "blocked deploy changed team copy"

out=$(sync_as B)
cmp -s "$B/$H" "$A/$H" || fail "sync did not fetch A's handler"
[[ "$out" == *"statemachine.asl.json.mine"* && "$out" != *"handler.py.mine"* ]] || fail "kept-files message: '$out'"
grep -q "B's workflow" "$B/scenarios/qc/statemachine.asl.json.mine" || fail "B's edit lost"
[ ! -e "$B/$H.mine" ] || fail "handler.py.mine written although B's handler was only older" 
cp "$B/scenarios/qc/statemachine.asl.json.mine" "$B/scenarios/qc/statemachine.asl.json"
deploy_as B >/dev/null || fail "synced B blocked"
grep -q "A's analysis" "$S3/s07/team/qc/app/handler.py" || fail "B's deploy undid A's work"
grep -q "B's workflow" "$S3/s07/team/qc/statemachine.asl.json" || fail "B's workflow not saved"

out=$(sync_as A); [[ "$out" == *"match your team"* && "$out" != *".mine"* ]] || fail "A sync: '$out'"
echo "# B's local edit" >> "$B/$H"; echo "# A again" >> "$A/$H"; deploy_as A >/dev/null || fail "A redeploy"
out=$(sync_as B); [[ "$out" == *"handler.py.mine"* && "$out" != *"statemachine.asl.json.mine"* ]] || fail "second sync kept: '$out'"
grep -q "B's local edit" "$B/$H.mine" || fail "B's later edit lost"

out=$(cd "$A" && EXPIRED=1 bash sync.sh qc 2>&1) && fail "expired sync returned 0"
[[ "$out" == *"in the portal again"* ]] || fail "expired sync: '$out'"
out=$(cd "$A" && bash sync.sh 2>&1) && fail "sync without scenario returned 0"
[[ "$out" == *Usage* ]] || fail "sync usage: '$out'"

rm -rf "$D"
echo ok
