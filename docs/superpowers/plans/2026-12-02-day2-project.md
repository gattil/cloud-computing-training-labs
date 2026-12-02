# Day 2 Guided Cloud Project Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the Colab-based Day 2 with a 3-hour guided team project on the existing AWS seats: per-seat storage, DynamoDB and Step Functions in the seat policy, shared team seats in the portal, deploy-conflict guards, and goal-based lab material for three life-science scenarios.

**Architecture:** Three parts in two repos, built in this order. **A** (onboarding, Terraform + cleanup) widens the seat policy with seat-prefixed S3/DynamoDB/Step Functions and teaches the nightly cleanup to remove them. **B** (onboarding, Amplify + Vue) lets several students share one seat as a team, without changing any IAM at runtime. **C** (trainings, public) adds the Day 2 lab: deploy guard, outcome checks, and three scenario folders. **D** proves it end to end on one seat. Parts A and B are security-sensitive: each ends at a security-review gate, and the user applies/pushes.

**Tech Stack:** Terraform (AWS provider), Python 3 + pytest (cleanup), TypeScript + Vitest (Amplify Gen 2 functions, Vue 3 portal), Bash (CloudShell scripts), AWS SAM, Docker, Step Functions ASL.

**Spec:** `trainings/docs/superpowers/specs/2026-12-02-day2-project-design.md`

## Global Constraints

- Everything a student creates is named `$SEAT-...` (`s07-...`), region `eu-west-1` only. No IAM writes, EC2 or VPC for students.
- The portal's functions never get IAM write permissions. Teams share a seat; no runtime policy changes.
- Team size cap: **3**. Day 1 keeps one seat per student (a solo student is a team of one).
- Stale deploy lock: **15 minutes**. Fan-out Map `MaxConcurrency`: **10**.
- No AI tool required. Prompt cards work in any chatbot. No published reference solutions: hint ladders only (concept → docs pointer → small snippet).
- Milestones are goals with outcome checks, not command recipes. Deploy steps say "one person deploys, everyone else keeps editing". Parallel steps carry a "who does this?" box.
- Trainings repo is public: no account secrets, no class codes, no solutions. Beginner wording, every command copy-pasteable in CloudShell, expected output shown. Sessions last 1 hour: reuse the existing "reopen the workspace from the portal" wording.
- Onboarding rules: the **user** runs `terraform apply`, `ampx sandbox` and pushes (a push to `main` deploys the live portal). Never read `terraform.tfvars` or state. Commit only when the user asks. Keep in sync: session-name rules in `amplify/functions/shared/portal.ts` and `infrastructure/terraform/scripts/seat_link.py`; seat naming in `seats.tf`, `seats_policy.tf`, `cleanup.py`, `../trainings/Day 1/seat.sh`.
- Fixed resource names (checks depend on them): data bucket `fhnw-labs-data-<account>-eu-west-1`, seat folder `<seat>/`, stack `$SEAT-day2`, function `$SEAT-day2-process`, table `$SEAT-day2-results` (partition key `sampleId`, string, on-demand), state machine `$SEAT-day2-pipeline`, state-machine role `seats/$SEAT-states-exec`, image `$SEAT-lab2:day2-<timestamp>`, lock object `$SEAT/.deploy-lock`.

## Review Focus

1. **Inline policy size.** IAM caps a role's inline policies at 10,240 characters in total. The widened seat policy must stay under that. Expected: `terraform plan` succeeds and a size check (Task 1) prints each seat policy's length below the cap.
2. **Two team members deploy at the same second.** Exactly one wins. The other is told who is deploying and since when, and nothing is half-deployed. Lock acquisition must be atomic (S3 `If-None-Match: *`), not check-then-write (Task 8 test).
3. **Concurrent joins past the cap.** Four students join a 3-person team at once: three succeed and one gets `TEAM_FULL`, never four members (Task 5 load test).
4. **Session expires mid-milestone.** After 1 hour, `check.sh` and `deploy.sh` must say "reopen the workspace from the portal", not dump an `ExpiredToken` trace. A lock left by the expired session can be overridden after 15 minutes (Task 8 and Task 9 tests).
5. **Cleanup leaves nothing behind.** Tables, state machines and data-bucket objects created outside a stack are removed, and a stack containing a table and a state machine deletes cleanly with the cleanup role's permissions (Task 2 tests plus the Task 12 dry run).

---

## Part A: seat permissions and cleanup (onboarding repo)

### Task 1: Data bucket, DynamoDB and Step Functions in the seat policy

**Files:**
- Modify: `onboarding/infrastructure/terraform/seats.tf` (new bucket and `states-exec` roles, next to `sam_artifacts` and `seat_exec`)
- Modify: `onboarding/infrastructure/terraform/seats_policy.tf`
- Create: `onboarding/infrastructure/terraform/scripts/policy_size.sh`

**Interfaces:**
- Produces: bucket `aws_s3_bucket.lab_data` named `fhnw-labs-data-${var.account_id}-${var.region}` with output `lab_data_bucket`; roles `aws_iam_role.seat_states_exec[seat]` named `${seat}-states-exec`, path `/seats/`.

- [ ] **Step 1: Add the data bucket.** Copy the `sam_artifacts` pattern: private, `force_destroy = true`, public access block, lifecycle expiry 7 days. Add output `lab_data_bucket`.
- [ ] **Step 2: Add `seat_states_exec` roles.** Trust `states.amazonaws.com` with `aws:SourceAccount = var.account_id`. The inline policy allows `lambda:InvokeFunction` on `function:${seat}-*` and `function:${seat}-*:*` only.
- [ ] **Step 3: Extend the Lambda execution role (`seat_exec`).** It gets `s3:GetObject`/`s3:PutObject` on `lab_data/${seat}/*`, and `s3:ListBucket` on the bucket with `s3:prefix` like `${seat}/*`. It also gets `dynamodb:GetItem, PutItem, UpdateItem, DeleteItem, Query, Scan, BatchWriteItem, BatchGetItem` on `table/${seat}-*`.
- [ ] **Step 4: Extend the seat policy (`seats_policy.tf`).**
  - **Data:** `s3:GetObject, PutObject, DeleteObject` on `lab_data/${seat}/*`, and `s3:ListBucket` with prefix `${seat}/*`. Add `s3:ListAllMyBuckets` and `s3:GetBucketLocation` for the console.
  - **DynamoDB:** `dynamodb:*` on `table/${seat}-*` and `table/${seat}-*/index/*`, plus `dynamodb:ListTables` and `dynamodb:DescribeLimits` on `*`. Deny `dynamodb:CreateTableReplica`, `dynamodb:CreateGlobalTable`, `dynamodb:UpdateGlobalTable*` and `dynamodb:RestoreTable*`.
  - **Step Functions:** `states:*` on `stateMachine:${seat}-*` and `execution:${seat}-*:*`, plus `states:ListStateMachines` on `*`.
  - **PassRole:** `iam:PassRole` on the seat's `states-exec` role with `iam:PassedToService = states.amazonaws.com`. Mirror `ReadOwnExecutionRole` for it.
- [ ] **Step 5: Write `scripts/policy_size.sh`.** It reads `terraform show -json` from a plan file and prints, per seat role, the summed length of its inline policy documents with whitespace stripped. It exits 1 if any role is at or above 10,240.
- [ ] **Step 6: Verify formatting and validation.** Run `(cd infrastructure/terraform && terraform fmt -check && terraform validate)`. Expected: no output from fmt, then `Success! The configuration is valid.`
- [ ] **Step 7: Hand over to the user** to run `terraform plan -out day2.plan && bash scripts/policy_size.sh day2.plan`. Expected: plan shows 1 bucket and 25 roles added, 50 policies changed, and every size line ends `OK`. Do **not** apply before Task 3.
- [ ] **Step 8: Commit** (when the user asks): `feat(seats): per-seat data folder, DynamoDB tables and Step Functions`

### Task 2: Cleanup removes tables, state machines and data objects

**Files:**
- Modify: `onboarding/infrastructure/terraform/scripts/cleanup.py` (`run`, new steps after 2e)
- Modify: `onboarding/infrastructure/terraform/scripts/test_cleanup.py`
- Modify: `onboarding/infrastructure/terraform/seat_cleanup.tf` (`seat_cleanup` policy document)

**Interfaces:**
- Consumes: bucket name `fhnw-labs-data-{ACCOUNT_ID}-{LAB_REGION}` (Task 1).
- Produces: step lines `delete table <name>`, `delete state machine <name>`, `delete <n> object(s) from bucket fhnw-labs-data-...` in `run()`'s returned list.

- [ ] **Step 1: Write the failing tests** in `test_cleanup.py`. Use the existing `_Client` fakes and add `dynamodb` and `stepfunctions` clients.

```python
def test_deletes_only_seat_tables():
    # list_tables pages: ["s01-day2-results", "portal-Seat", "s99-x"]
    # -> only "delete table s01-day2-results" in steps; delete_table called once with that name
def test_deletes_only_seat_state_machines():
    # list_state_machines: names s03-day2-pipeline (arn ...:stateMachine:s03-day2-pipeline) and seat-cleanup-flow
    # -> delete_state_machine called once with the s03 arn
def test_empties_data_bucket():
    # list_objects_v2 on fhnw-labs-data-111122223333-eu-west-1 returns 2 keys
    # -> "delete 2 object(s) from bucket fhnw-labs-data-111122223333-eu-west-1" in steps
def test_dry_run_deletes_nothing_new():
    # act=False: no delete_table / delete_state_machine / delete_objects calls on any client
```

- [ ] **Step 2: Check the tests fail.** Run `(cd infrastructure/terraform/scripts && python3 -m pytest -q)`. Expected: the 4 new tests FAIL, the old ones pass.
- [ ] **Step 3: Implement the new steps in `run()`.** Add 2f (tables, paginator `list_tables`, filter `is_seat_name`), 2g (state machines, paginator `list_state_machines`, filter on `name`) and 2h (the data bucket, the same as 2d). They run after the stacks, so stack-owned resources are already gone. Update the module docstring's step list.
- [ ] **Step 4: Check the tests pass.** Run the same command. Expected: all pass.
- [ ] **Step 5: Extend the cleanup role policy.**
  - **Lists:** `dynamodb:ListTables` and `states:ListStateMachines`.
  - **Tables:** `dynamodb:DescribeTable` and `dynamodb:DeleteTable` on `table/s*`.
  - **State machines:** `states:DescribeStateMachine`, `states:DeleteStateMachine` and `states:ListTagsForResource` on `stateMachine:s*`.
  - **Data bucket:** `s3:ListBucket` and `s3:DeleteObject` on the data bucket and `/*`.

  CloudFormation deletes stack resources with this role's permissions, so this list covers stack-owned tables and state machines too.
- [ ] **Step 6: Verify Terraform.** Run `terraform fmt -check && terraform validate`. Expected: valid.
- [ ] **Step 7: Commit** (when asked): `feat(cleanup): delete seat tables, state machines and data objects`

### Task 3: Security review gate for Part A

- [ ] **Step 1: Dispatch `security-review`.** Give it the diff of Tasks 1–2 and this question: "Can a seat read, write or delete anything outside its own `sNN-` resources or `sNN/` folder? Can it pass a role other than its own? Can it run up unbounded cost (replicas, provisioned throughput, Express workflows at scale)? Does the cleanup role gain more than it needs?"
- [ ] **Step 2: Fix any confirmed findings** inside Tasks 1/2 and re-run their verification steps.
- [ ] **Step 3: Hand over to the user** to run `terraform apply day2.plan` (re-plan if the code changed), then the cleanup dry run from `seat_cleanup.tf`'s header. Expected: the dry run lists nothing.

---

## Part B: team seats in the portal (onboarding repo)

### Task 4: Team rules in the shared module, and session names per member

**Files:**
- Modify: `onboarding/amplify/functions/shared/portal.ts`, `portal.test.ts`
- Modify: `onboarding/infrastructure/terraform/scripts/seat_link.py`, `test_seat_link.py`

**Interfaces:**
- Produces:
  - `MAX_TEAM = 3`
  - `newTeamCode(): string` (6 characters from `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`, `crypto.randomInt`)
  - `isTeamCode(s: string): boolean`
  - `sessionName(course: string, seat: string, member?: string): string`, where `member` is the first 8 characters of the caller's `sub`, and the result is `${course}-${seat}-${member}` (or `${course}-${seat}` without a member)
  - Python `session_name(course, seat, member="")` with identical output.

- [ ] **Step 1: Write the failing tests.**

```ts
expect(sessionName('2026-12-09', 's07', 'a1b2c3d4')).toBe('2026-12-09-s07-a1b2c3d4')
expect(sessionName('2026-12-09', 's07')).toBe('2026-12-09-s07')            // break-glass / unchanged
expect(() => sessionName('x'.repeat(51), 's07', 'a1b2c3d4')).toThrow()      // course id now max 50
expect(() => sessionName('2026-12-09', 's07', 'a/b')).toThrow()
expect(newTeamCode()).toMatch(/^[A-HJ-NP-Z2-9]{6}$/)
expect(isTeamCode('ABC234')).toBe(true); expect(isTeamCode('abc234')).toBe(false); expect(isTeamCode('ABCDE0')).toBe(false)
```

  Mirror the `session_name` cases in `test_seat_link.py`.
- [ ] **Step 2: Check the tests fail.** Run `npx vitest run amplify/functions/shared` and `(cd infrastructure/terraform/scripts && python3 -m pytest -q test_seat_link.py)`. Expected: FAIL on the new cases.
- [ ] **Step 3: Implement both sides.** Lower the course-id limit message to "at most 50 characters" in both, and keep the comment that they mirror each other.
- [ ] **Step 4: Check the tests pass.** Run both commands again. Expected: PASS.
- [ ] **Step 5: Commit** (when asked): `feat(portal): team codes and per-member session names`

### Task 5: Create a team or join one in `claim-seat`; check membership in `sign-in-link`

**Files:**
- Modify: `onboarding/amplify/functions/claim-seat/handler.ts`, `handler.test.ts`
- Modify: `onboarding/amplify/functions/sign-in-link/handler.ts`, `handler.test.ts`
- Modify: `onboarding/amplify/data/resource.ts` (`SeatInfo` gains `team: a.string().required()`; `claimSeat` gains argument `team: a.string()`)
- Modify: `onboarding/scripts/load-test.ts`

**Interfaces:**
- Consumes: `MAX_TEAM`, `newTeamCode`, `isTeamCode`, `sessionName(course, seat, member)` (Task 4).
- Produces:
  - GraphQL `claimSeat(code: String!, team: String): SeatInfo!` and `mySeat: SeatInfo`, where `SeatInfo = { seat, courseId, team }`
  - errors `TEAM_NOT_FOUND`, `TEAM_FULL`
  - DynamoDB rows per course:
    - `sNN` gains `team`
    - `u#<sub>` gains `team`
    - new `t#<TEAM>` holds `{ seat, team, members: number }`

**Behaviour:**
- **No `team` argument:** the same transaction as today, plus a third item: Put `t#<code>` with `members = 1` and `attribute_not_exists(slot)`. On a code collision (that item's condition fails), retry with a new code, up to 3 times.
- **With `team`:** validate it with `isTeamCode`, otherwise `TEAM_NOT_FOUND`. Then run one transaction: Update `t#<team>` with `SET members = members + 1`, condition `attribute_exists(slot) AND members < :max`, and Put `u#<sub>` with `{seat, team}`, condition `attribute_not_exists(slot)`. If the first condition fails, read `t#`: missing gives `TEAM_NOT_FOUND`, otherwise `TEAM_FULL`. If the second fails, return the seat the caller already holds.
- **Unchanged:** the class code and course window are still checked first. A caller who already holds a seat gets it back whatever `team` says.
- **`sign-in-link`:** replace the `holder.owner !== caller.owner` check with `holder.team !== mine.team` (`NO_SEAT`). That fails safe on a half-released seat just as before. Use `sessionName(courseId, seat, caller.sub.slice(0, 8))`.

- [ ] **Step 1: Write the failing tests** in `claim-seat/handler.test.ts`, following the file's existing DynamoDB mock style.

```ts
it('creates a team when no team code is given')            // 3 TransactItems; result.team matches /^[A-HJ-NP-Z2-9]{6}$/
it('retries the team code on collision')                    // first tx cancelled on item 2 -> second tx with a different code
it('joins an existing team on the same seat')                // Update t#ABC234 + Put u#sub; returns {seat:'s04', team:'ABC234'}
it('refuses a fourth member with TEAM_FULL')                 // cancellation reason[0] ConditionalCheckFailed, t# row members 3
it('refuses an unknown team with TEAM_NOT_FOUND')            // t# row missing
it('refuses a malformed team code without touching DynamoDB')
it('returns the held seat when the caller already has one, ignoring team')
it('still checks class code and course window before teams') // WRONG_CODE / COURSE_CLOSED first
```

  In `sign-in-link/handler.test.ts`:

```ts
it('gives a link to every member of the seat team')          // holder.team === mine.team -> link; session name ends with -<sub8>
it('refuses when the seat row names another team')           // NO_SEAT
```
- [ ] **Step 2: Check the tests fail.** Run `npx vitest run amplify/functions`. Expected: the new cases FAIL.
- [ ] **Step 3: Implement the behaviour above** in both handlers, and update `resource.ts`. Do not log the team code alongside the class code; keep the "never log `event`" rule.
- [ ] **Step 4: Check the tests and the type check.** Run `npx vitest run && npx tsc --noEmit -p tsconfig.json`. Expected: all pass, no type errors.
- [ ] **Step 5: Extend `scripts/load-test.ts` with `--teams`.**
  - Students go in groups of 3. In each group, the first creates a team, then the other 2 plus one extra student join the same code at the same instant.
  - **Pass criteria (printed):** every group's 3 members hold the same seat; groups hold distinct seats; each extra joiner gets `TEAM_FULL`; every member's two links are `ok`.
- [ ] **Step 6: Commit** (when asked): `feat(portal): teams share a seat`

### Task 6: Team UI, errors, Day 2 lab entry and feedback milestones

**Files:**
- Modify: `onboarding/src/api.ts` (`SeatInfo` gains `team: string`; `claimSeat(code: string, team?: string)`)
- Modify: `onboarding/src/components/Portal.vue` (claim screen and seat screen/ticket)
- Modify: `onboarding/src/portal.ts`, `portal.test.ts` (`MESSAGES`)
- Modify: `onboarding/src/lab.ts`, `lab.test.ts`
- Modify: `onboarding/src/feedback.ts` (Day 2 entries, `FORM_VERSION`)

**Interfaces:**
- Consumes: `claimSeat(code, team?)` and `SeatInfo.team` (Task 5).

- [ ] **Step 1: Write the failing tests.**

```ts
expect(errorText(new Error('TEAM_FULL'))).toBe('That team already has 3 people. Start a new team or ask your instructor.')
expect(errorText(new Error('TEAM_NOT_FOUND'))).toBe('No team has that code. Check it with your teammate.')
expect(LABS[2]).toMatchObject({ id: '3', title: 'Day 2 project: a cloud pipeline', path: 'Day 2' })
expect(readmeUrl(LABS[2])).toBe('https://raw.githubusercontent.com/gattil/cloud-computing-training-labs/main/Day%202/README.md')
```
- [ ] **Step 2: Check the tests fail.** Run `npx vitest run src`. Expected: FAIL.
- [ ] **Step 3: Implement.**
  - **Claim screen:** add an optional field "Team code (leave empty to start a new team)". It reads `?team=` from the URL the same way `code` does, and is uppercased and trimmed before sending. The button reads "Get my seat".
  - **Seat screen and ticket:** show "Team **ABC234**. Share this code with your teammates (up to 3 people)."
  - **Lab entry:** add the LABS entry with text "In a team, build and pitch a small cloud pipeline for a life-science problem."
  - **Feedback:** replace the three `d2l*` notebook entries with `{ id: 'd2p', label: 'Team project', detail: 'Day 2', milestones: ['Team formed', 'Store', 'Process', 'Record', 'Chain', 'Stretch goal', 'Presented'] }` and bump `FORM_VERSION` to `'2026-12b'`.
- [ ] **Step 4: Run the full check.** Run `npx vitest run && npx tsc --noEmit -p tsconfig.json && npm run build`. Expected: all pass.
- [ ] **Step 5: Run the visual check.** Use the `run` skill (`npm run dev` against the user's sandbox) and screenshot the claim screen and seat screen with a team.
- [ ] **Step 6: Commit** (when asked): `feat(portal): team code on claim and seat screens; Day 2 project lab`

### Task 7: Docs and security review gate for Part B

**Files:**
- Modify: `onboarding/PORTAL_BACKEND.md` ("Release a seat": delete the `sNN` row, every `u#` row with that `team`, and the `t#<team>` row. Revoke sessions as before, adding `sNN-states-exec`.)
- Modify: `onboarding/docs/course-day-runbook.md` (Day 2 section: teams form in the first 15 minutes; run the load test with `--teams`; data bucket and cleanup dry run)
- Modify: `onboarding/CLAUDE.md` (sync list gains: session name `<course>-<seat>-<sub8>` in `portal.ts`/`seat_link.py`; the data bucket name in `seats.tf`, `cleanup.py` and `../trainings/Day 1/seat.sh`)

- [ ] **Step 1: Update the three docs** as listed above.
- [ ] **Step 2: Dispatch `security-review`.** Give it the Tasks 4–6 diff and this question: "Can a student obtain a sign-in link for a seat whose team they did not join? Can a team exceed 3 members under concurrency? Can team codes be enumerated usefully (6 characters, class code and sign-in required)? Does anything log a class code, team code or credential?"
- [ ] **Step 3: Fix confirmed findings** and re-run Tasks 5/6 verification.
- [ ] **Step 4: Hand over to the user.** They run `npx ampx sandbox --once`, then `node scripts/load-test.ts --n 12 --teams` against the sandbox. Expected: all pass criteria printed OK. Push to `main` only after Part D.

---

## Part C: Day 2 lab material (trainings repo, public)

### Task 8: Seat helper exports, and the deploy guard

**Files:**
- Modify: `trainings/Day 1/seat.sh` (export `DATA_BUCKET="fhnw-labs-data-$ACCOUNT-$LAB_REGION"` and `SESSION`, the session part of the ARN)
- Modify: `trainings/Day 1/test_seat.sh`
- Create: `trainings/Day 2/lib/guard.sh`
- Create: `trainings/Day 2/lib/test_guard.sh`

**Interfaces:**
- Produces, for scripts that `source "Day 2/lib/guard.sh"` after `seat.sh`:
  - `session_from_arn <arn>` → the session name
  - `stack_busy <stack>`: exit 0 and prints the status when the stack is `*_IN_PROGRESS`
  - `lock_is_stale <started_epoch> <now_epoch>`: exit 0 when the age is at least 900 s
  - `lock_acquire`: puts `$SEAT/.deploy-lock` with body `<SESSION> <epoch>` using `aws s3api put-object --if-none-match '*'`. On HTTP 412 it prints "<who> has been deploying for <n> min. Wait, or run again with FORCE=1 if that was more than 15 min ago." and returns 1. With `FORCE=1` and a stale lock, it deletes the lock and retries once.
  - `lock_release`: deletes the lock only if its body starts with `$SESSION`
  - `aws_or_explain <args...>`: runs `aws`, and on `ExpiredToken`/`InvalidClientTokenId`/`ExpiredTokenException` prints the standard "reopen the workspace from the portal" sentence and exits 1

- [ ] **Step 1: Write the failing tests** in `test_guard.sh`. Use the `test_seat.sh` style, with `aws` stubbed as a bash function that reads canned responses from variables.

```bash
# session_from_arn "arn:aws:sts::123456789012:assumed-role/student-s07/2026-12-09-s07-a1b2c3d4" == "2026-12-09-s07-a1b2c3d4"
# lock_is_stale 1000 1899 -> 1 (not stale); lock_is_stale 1000 1900 -> 0 (stale)
# stack_busy with stub status UPDATE_IN_PROGRESS -> 0 and prints it; with UPDATE_COMPLETE -> 1; with "does not exist" -> 1
# lock_acquire with stub put-object returning PreconditionFailed and lock body "2026-12-09-s07-ffff0000 <now-120>"
#   -> returns 1, output contains "ffff0000" and "2 min"
# FORCE=1 with a lock body 20 min old -> delete-object called, then put-object retried
# FORCE=1 with a lock body 5 min old -> no delete-object, returns 1
# lock_release with body owned by another session -> no delete-object
# aws_or_explain with stub stderr "ExpiredToken" -> exit 1, output contains "reopen" (standard wording)
```

  In `test_seat.sh`, add a case that `DATA_BUCKET` is derived from `ACCOUNT`, using `--no-detect` plus set variables.
- [ ] **Step 2: Check the tests fail.** Run `bash "Day 2/lib/test_guard.sh"` and `cd "Day 1" && bash test_seat.sh`. Expected: FAIL.
- [ ] **Step 3: Implement `guard.sh` and the `seat.sh` exports.**
- [ ] **Step 4: Check the tests pass.** Run both again. Expected: `ok` from both.
- [ ] **Step 5: Commit** (when asked): `feat(day2): deploy lock and stack guard for shared team seats`

### Task 9: Deploy and outcome-check scripts

**Files:**
- Create: `trainings/Day 2/deploy.sh`
- Create: `trainings/Day 2/check.sh`
- Create: `trainings/Day 2/lib/test_check.sh`

**Interfaces:**
- Consumes: Task 8 functions; scenario folder layout from Task 10 (`scenarios/<name>/{app/,template.yaml,statemachine.asl.json}`).
- Produces:
  - `./deploy.sh <qc|microscopy|tracker>`:
    - takes the guard (`stack_busy "$SEAT-day2"`, then `lock_acquire`, with a trap that runs `lock_release` on exit)
    - builds and pushes `$SEAT-lab2:day2-<ts>` exactly as Day 1 Lab 2 does
    - runs `sam deploy` for stack `$SEAT-day2` with `SeatPrefix`, `ImageUri` and `DataBucket`
    - prints the stack outputs
  - `./check.sh <store|process|record|chain|fanout> [scenario]`: prints `✅ <outcome>` or `❌ <what is missing> — <hint pointer>`. Exits 0 or 1.

**Outcome checks:**
- **store:** at least 1 object under `$SEAT/input/`.
- **process:** function `$SEAT-day2-process` exists and invoking it with `{"key": <first input key>}` returns JSON with a `sampleId`.
- **record:** `$SEAT-day2-results` holds at least 1 item.
- **chain:** the latest execution of `$SEAT-day2-pipeline` is `SUCCEEDED` and the table holds an item per input object.
- **fanout:** the state machine definition contains a `Map` state with `MaxConcurrency` at most 10 and at least 1 successful execution.

- [ ] **Step 1: Write the failing tests** in `test_check.sh`, with `aws` stubbed: one passing case and one failing case per check. Assert the failing messages name the missing thing, for example `❌ No files in s07/input/ yet`.
- [ ] **Step 2: Check the tests fail.** Run `bash "Day 2/lib/test_check.sh"`. Expected: FAIL.
- [ ] **Step 3: Implement `check.sh` and `deploy.sh`.** Every `aws` call goes through `aws_or_explain`.
- [ ] **Step 4: Check the tests pass.** Run the test script again. Expected: `ok`.
- [ ] **Step 5: Commit** (when asked): `feat(day2): deploy script and outcome checks`

### Task 10: Scenario starters (sequencing QC, microscopy, sample tracker)

**Files** (for each `<s>` in `qc`, `microscopy`, `tracker`):
- Create: `trainings/Day 2/scenarios/<s>/template.yaml`, `statemachine.asl.json`, `app/Dockerfile`, `app/handler.py`, `app/requirements.txt`, `app/test_handler.py`, `data/`

**Interfaces:**
- Consumes: the fixed names from Global Constraints, and template parameters `SeatPrefix`, `ImageUri` and `DataBucket`.
- Produces:
  - **template:**
    - **Function `${SeatPrefix}-day2-process`:** an image function, role `seats/${SeatPrefix}-lambda-exec`, env `DATA_BUCKET` and `TABLE`, `MemorySize` 512 (decision card 2 changes it), `Timeout` 60.
    - **Table `${SeatPrefix}-day2-results`:** `PAY_PER_REQUEST`, key `sampleId`.
    - **State machine `${SeatPrefix}-day2-pipeline`:** role `seats/${SeatPrefix}-states-exec`, definition from `statemachine.asl.json` with substitution `ProcessFunctionArn`.
    - **Outputs:** `FunctionName`, `TableName` and `StateMachineArn`.
  - **Handler contract:** `lambda_handler({"key": str}) -> {"sampleId": str, ...results}`. Students decide the result fields and whether the handler or the workflow writes the record.

**What is fixed, and what is left open:**
- **The handler skeleton** ships with working I/O helpers: `read_object(key) -> bytes` and `write_result(item: dict) -> None`. The analysis function `analyse(data: bytes) -> dict` raises `NotImplementedError("Milestone 2: your analysis goes here")`.
  - **qc:** read count, mean length, GC content and mean base quality from FASTQ.
  - **microscopy:** cell count by threshold plus connected components on a grayscale PNG (Pillow + numpy + scipy).
  - **tracker:** validate a result file and update the sample state.
- **`statemachine.asl.json`** is a skeleton: a `Pass` start state and a comment "Milestone 4: call your function for one file, then record the result". It deploys as-is, so milestones 1–3 work before 4.
- **Data:** per scenario, 3 small valid samples plus 1 corrupted sample for stretch goal 3, all under 200 KB in total. `qc` FASTQ can reuse sequences from the archived Day 2 notebooks. `microscopy` gets synthetic blob images made by a committed `data/make_images.py`.

- [ ] **Step 1: Write the failing tests** in `app/test_handler.py` per scenario. They cover only the shipped helpers, never `analyse`, so no solution is published.

```python
def test_handler_returns_sample_id_from_key(monkeypatch):  # analyse stubbed -> {"x": 1}; key "s07/input/S1.fastq" -> sampleId "S1"
def test_handler_reports_not_implemented_clearly():         # real analyse -> raises with "Milestone 2"
def test_samples_are_small():                               # sum of data/ file sizes < 200_000
```
- [ ] **Step 2: Check the tests fail.** Run `cd "Day 2/scenarios/<s>/app" && python3 -m pytest -q`. Expected: FAIL.
- [ ] **Step 3: Implement the skeletons, templates and data.**
- [ ] **Step 4: Check the tests pass and the templates validate.** Run pytest for each scenario, then `sam validate --lint -t template.yaml` for each scenario. Expected: pass and valid.
- [ ] **Step 5: Commit** (when asked): `feat(day2): scenario starters for QC, microscopy and sample tracker`

### Task 11: Lab text: overview, milestones, cards, hint ladders, pitch; archive the notebooks

**Files:**
- Create: `trainings/Day 2/README.md` (the portal's lab reader shows this)
- Create: `trainings/Day 2/scenarios/<s>/README.md` for each scenario
- Create: `trainings/Day 2/pitch-template.md`
- Move: `trainings/Day 2/Lab*_Notebook.ipynb`, `TP53_Analysis_Report.md`, `analysis_summary.json` and `archive/` to `trainings/Day 2/archive/colab/` (`git mv`)
- Modify: `trainings/CLAUDE.md` (Layout: the new `Day 2/`), `trainings/README.md`

**Content of `Day 2/README.md`:**
- The day plan table from the spec.
- **Forming a team in the portal:** one person starts a team, the others enter the team code. Explain that the team works in **one** AWS seat and each person has their own CloudShell.
- The rule "one person deploys, everyone else keeps editing", and what the lock message means.
- Picking a scenario.
- The four milestones as goals, each with its `./check.sh` command.
- The stretch goals (fan-out, cost per sample, break it on purpose), picked freely.
- The pitch.
- The standard 1-hour session wording.

**Content of each scenario README, per milestone:**
- **Goal:** one outcome sentence.
- **Who does this?:** a box with names to fill in. Mark the parallel tracks explicitly, for example in milestone 2: "A: analysis code · B: table schema (decision card 3) · C: diagram". Deploy steps are marked as one-person steps.
- **Decision card:** one question and 2–3 options with trade-offs. Card 2: memory/timeout versus cost. Card 3: what to record per sample. Card 4: retry, skip or flag on failure.
- **Prompt card(s):** a copy-paste prompt for any chatbot plus the expected shape of the answer.
- **Hint ladder:** three collapsed `<details>` levels: concept → AWS docs link → snippet of at most 5 lines. Never the full solution.
- **Check:** the `./check.sh` command and its ✅ output.

The tracker README adapts the milestone wording as the spec describes.

**Content of `pitch-template.md`:** a diagram slot, the four decisions with reasons, cost per sample and per month, and "what changes at 100× scale" (ECS, triggers, queues as diagram-only answers).

- [ ] **Step 1: Write the texts and move the archive.**
- [ ] **Step 2: Run a readability and safety check.** Run `grep -rn "TODO\|account\|<account id>\|CLASS_CODE" "Day 2" --include=*.md`. Expected: no hits. Every command block runs from the folder the text says.
- [ ] **Step 3: Run the link check.** Every `Day 2/**/README.md` link resolves: relative links exist, and AWS doc links return 200 (use `curl -sI`).
- [ ] **Step 4: Commit** (when asked): `docs(day2): guided team project replaces Colab notebooks`

---

## Part D: proof on a live seat

### Task 12: End-to-end run on one seat, then push

Run by the user, since the agent has no seat credentials. The agent prepares the checklist in `onboarding/docs/e2e-test-plan.md` (a new "Day 2" section) and records results there.

- [ ] **Step 1: Prepare.** Parts A and B are applied to the sandbox and demo account. Two test students form one team in the sandbox portal.
- [ ] **Step 2: Run the QC scenario from both students' CloudShells.**
  - Milestones 1–4, each `check.sh` ✅.
  - Both run `./deploy.sh qc` at the same time. Expected: one deploys, the other gets the lock message.
  - Run stretch goals 1–3. Expected: `check.sh fanout` ✅. Note the Lambda concurrency limit from `aws lambda get-account-settings`.
- [ ] **Step 3: Smoke-test the other scenarios.** For microscopy and tracker, milestone 2 deploys and `check.sh process` reports the `NotImplementedError` message clearly.
- [ ] **Step 4: Check session expiry.** After the 1-hour session expires, `check.sh` prints the "reopen" sentence.
- [ ] **Step 5: Check cleanup.** Run the cleanup dry run. Expected: it lists the seat's stack, table and data objects. Then run it for real; afterwards a second dry run lists nothing.
- [ ] **Step 6: Record and push.** Record the results in `e2e-test-plan.md`. On the user's go, push trainings, then onboarding (this deploys the live portal), and set the next course's `COURSE_ID` and window as the runbook says.
