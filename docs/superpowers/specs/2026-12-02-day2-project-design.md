# Day 2 redesign: guided cloud project for life scientists

Date: 2026-12-02 · Status: draft for instructor approval

## Why

Day 1 (AWS seats, Lambda function, container on Lambda) went well: no seat issues, most students finished Lab 2. The current Day 2 (three Google Colab notebooks: NCBI sequence analysis, variant calling, LLM interpretation via HuggingFace) forces a switch to Google Colab and a change of perspective from cloud to notebook science. The instructor wants Day 2 to **build on the Day 1 foundations** instead.

Intent, in the instructor's words: students learn **which tools the cloud offers, why it matters, and how to use it properly to prototype business ideas**. At the end of the day each team **presents a small architecture draft** for a simple pipeline using several services.

## Audience

- Next course: **12 students** (next week). Survey of the previous cohort (9): 6 write Python (mostly 1-3 years), 3 have never programmed, essentially nobody has cloud experience. All are life scientists. Some are interested in infrastructure/administration and container orchestration.
- Day 2 is **about 3 hours**, including presentations.

## Goals

- Teams of 3 (4 teams), mixed: a Python person, a non-coder, ideally one infra-curious student per team. Non-coders own the diagram, the decision cards, the cost estimate and the pitch.
- A **guided project**: the same four predictable milestones for every team, with real student decisions at each step. Milestones are **goals, not recipes**: students work out how to reach them (AI, AWS docs, console), so the labs avoid long copy-paste command lists.
- Everything runs on the existing AWS seats in CloudShell. No Colab, no laptop installs, no personal accounts.
- Each team presents: architecture diagram, what actually runs, its decisions with reasons, a cost estimate, and next steps.

## Non-goals

- No AI tool is provided or required. No Amazon Q, no Kiro (Kiro inside the account needs Kiro Enterprise, ~$20/user/month; personal sign-in was ruled out as too slow on the day).
- No ECS/Fargate built by students: it needs VPC/EC2 permissions the seat policy deliberately withholds. ECS stays an instructor demo and a box on the diagram.
- No automatic S3 triggers, no SNS notifications, no public front-end stretch goal.
- No reuse of the Colab notebooks as such, and no Day 2 Lab 3 (LLM interpretation).

## Anti-goals (failure even if it "works")

- Teams spend the afternoon on AccessDenied errors or broken environments instead of decisions.
- Non-coders watch someone else type for 3 hours.
- A team falls behind at milestone 1 and never reaches milestone 4 or the pitch.
- Students create resources the nightly cleanup does not remove, or that leak outside their seat.

## Day plan (3 hours)

| Time | Block |
|---|---|
| 0:00-0:20 | Toolbox tour (instructor): S3, Lambda containers (Day 1), DynamoDB, Step Functions, ECS (demo). Why the cloud for prototyping: pay per use, visible cost. |
| 0:20-0:35 | Teams form, pick a scenario, sketch the pipeline on a template, one service per box |
| 0:35-2:10 | Milestones 1-4, then a stretch goal. Instructor check-in around 1:15. |
| 2:10-2:30 | Prepare the pitch from the decision cards |
| 2:30-3:00 | Presentations: 4 teams × ~6 min plus questions |

Seat sessions last 1 hour (role chaining), so students reopen the workspace from the portal at least twice. READMEs repeat the existing wording for this.

## Scenarios (teams pick one)

- **A. Sequencing QC pipeline**: FASTQ in storage → container function computes QC (read count, length, GC content, base quality) → record per sample. Reuse the analysis logic from the old Day 2 Lab 1 (GC/composition) and Lab 2 (variants) notebooks as function code where it fits.
- **B. Microscopy image pipeline**: images in storage → container function counts cells (simple threshold/blob count on small sample images) → record per image.
- **C. Lab sample tracker**: same milestones, adapted (instructor: it may adapt): storage holds result files, the function registers samples and results, the table holds sample state, and the workflow chains "result arrives → validate → update sample".

## The four milestones (same for every scenario)

| # | Milestone | Fixed (provided) | Students decide (decision card) |
|---|---|---|---|
| 1 | **Store**: upload input data to the seat's storage folder | commands, sample data | which samples, folder layout |
| 2 | **Process**: deploy one container function (Day 1 Lab 2 pattern: Dockerfile + SAM template, stack `$SEAT-day2`) | Dockerfile, template, handler skeleton | analysis logic (fill the gaps, with or without AI), memory/timeout and what that costs |
| 3 | **Record**: write results to the seat's DynamoDB table | table and permissions | what to record per sample (schema) |
| 4 | **Chain**: a Step Functions workflow runs process → record | workflow skeleton | what happens on failure: retry, skip or flag |

Each milestone provides:
- a **goal** stated as an outcome (e.g. "QC results for every sample are in your table"), not a sequence of commands
- a **decision card**: one question, 2-3 options with trade-offs; the team writes its choice and reason into its pitch notes
- a **check command** that verifies the outcome, not the method, and prints ✅ or what is missing
- a **hint ladder** instead of solutions: hint 1 names the concept, hint 2 points to the service or docs page, hint 3 gives a small snippet. Teams open only what they need. No full reference solutions are published.
- **prompt cards**: short, tested prompts for each coding step that work in any chatbot, each with the expected result. Students with their own AI subscription use it. Nobody needs one.
- **work split**: steps that are independent (e.g. writing the analysis code vs designing the table schema vs sketching the workflow) are clearly marked as parallel, with a "who does this?" box the team fills in before starting. Steps that deploy are marked as one-person steps.

Safety net when a team is truly stuck: the instructor helps directly in the team's seat (shared team seats make this easy) and the team continues from there.

## Stretch goals (teams pick freely after milestone 4)

1. **Fan-out**: Step Functions Map state over ~20 samples; compare wall time and cost with sequential runs.
2. **Cost per sample**: from CloudWatch duration and memory, compute CHF per sample and per month at 1,000 samples/day.
3. **Break it on purpose**: feed a corrupted input and watch the failure path chosen on decision card 4 actually run.

## Pitch

A one-page template (diagram plus four decision cards plus cost plus "what changes at 100× scale": ECS, triggers, queues as diagram-only answers). It should be usable by a non-coder from the decision notes alone.

## Infrastructure changes (onboarding repo, approved by the instructor)

Same containment model as today: everything scoped to the seat prefix `sNN-` in `eu-west-1`, no IAM writes, no EC2/VPC.

1. **Per-seat storage**: one shared, pre-created data bucket (private, lifecycle expiry like the SAM artifacts bucket) with one folder per seat. The seat role gets list/get/put/delete on its own folder (console and CLI). `sNN-lambda-exec` gets get/put on its own folder.
2. **Per-seat DynamoDB**: tables named `sNN-*`, created by students inside their SAM stack. The seat role gets DynamoDB permissions on `table/sNN-*` (including the create/delete that CloudFormation needs, since stacks act with caller permissions) plus console list. `sNN-lambda-exec` gets item read/write on `table/sNN-*`.
3. **Step Functions**: state machines `sNN-*` (create inside the stack, start, describe, console views). A pre-created execution role per seat (`sNN-states-exec`) that may only invoke `function:sNN-*`, and `iam:PassRole` for it with `iam:PassedToService = states.amazonaws.com`. CloudWatch Logs for state machines are optional. Leave them off if they complicate the policy.
4. **Cleanup** (`scripts/cleanup.py` + its IAM policy): also delete seat-prefixed DynamoDB tables and state machines outside stacks, and empty the data bucket's seat folders. Extend `test_cleanup.py` accordingly.
5. Concurrency: 12 seats share one account. The existing deny on reserved concurrency stays. Fan-out (stretch 1) must cap Map concurrency (e.g. MaxConcurrency 10) in the skeleton.

These touch live seat permissions (security-sensitive). The policy change should be reviewed before apply and tested on one seat (deploy all four milestones plus the stretch goals end to end) before the course.

## Lab material (trainings repo, public)

- New `Day 2/` content in the Day 1 style (README per step, beginner wording, every command copy-pasteable in CloudShell, expected output shown, `seat.sh` reuse). The old Colab notebooks move to `Day 2/archive/`.
- Scenario starter folders with sample data small enough for CloudShell and Lambda.
- Prompt cards, decision cards, check commands, pitch template.

## Teams in the portal (onboarding repo, approved by the instructor)

Teams share one seat. No IAM policies are changed at runtime: the portal's functions never get IAM write permissions.

- A student creates a team or joins one (e.g. with a short team code shown to the creator). Every member of a team gets sign-in links for the **same** seat role, and the seat is claimed once per team.
- Each member gets their own console session and their own CloudShell (separate session names), but all act on the same `sNN-` resources.
- This changes sign-in and seat assignment, so it gets a security review before it is built, and the existing load test and runbook are updated for team claims.
- My calls (instructor to check): team size capped at 3; a student who arrives late can still join an existing team; Day 1 keeps one seat per student.

## Deployment conflicts (team members share one stack)

Two members deploying the same stack at once is the main risk of shared seats. It is handled in two places:

1. **Deploy scripts guard the stack.** Before deploying, the script refuses if the team's stack is in any `*_IN_PROGRESS` state, and says so in plain words. It also takes a short-lived team lock (e.g. an object in the seat's data folder holding the member's session name and a timestamp) and tells a second member who is deploying and since when. A stale lock (older than a few minutes) can be overridden with an explicit flag. The check command for each milestone uses the same guard.
2. **Lab text assigns the work.** Parallel steps are marked with a "who does this?" box, and deploy steps say "one person deploys, everyone else keeps editing".

## Portal lab list and feedback (onboarding repo)

- `src/lab.ts` `LABS`: add the Day 2 project entry so the lab reader shows it.
- `src/feedback.ts`: replace the three "Notebook lab" Day 2 entries with the project and its milestones (Store, Process, Record, Chain, Stretch goal, Presented).

## Calls made during the design (not instructor decisions, check while reading)

- The container image reuses the existing per-seat ECR repo `sNN-lab2` with a `day2` tag, so no new ECR permissions are needed.
- The account's Lambda concurrency limit is read during the one-seat test (`aws lambda get-account-settings`), before the Map concurrency cap is fixed.

## Left to the builder

Exact service settings and code; sample datasets; the wording of cards; how check commands are implemented; slide content for the toolbox tour.

## Decisions taken with the instructor

- Teams share one seat through a new team feature in the portal, not runtime policy changes.
- Milestones are goal-based with outcome checks and a hint ladder; no published reference solutions, which also respects the public repo rule.
- Deploy conflicts are prevented both in the deploy scripts and by explicit work assignment in the lab text.
- Storage and Step Functions are added to the seat policy; ECS stays an instructor demo.
- No AI tool provided; prompt cards for any chatbot.
- Stretch goals 1-3, teams pick freely.
