# Day 2: build a cloud pipeline as a team

Today your team builds a small pipeline in the cloud and presents it at the end. The same four steps work for every team: **store** the data, **process** it in a container function, **record** the results in a table, **chain** the steps in a workflow. At each step your team makes one real decision and writes down why.

```
 Storage (S3)        Function (Lambda)        Table (DynamoDB)
 ┌───────────┐ file  ┌─────────────────┐ save  ┌──────────────┐
 │ s07/input │ ────▶ │ s07-day2-process│ ────▶ │ s07-day2-    │
 └───────────┘       └─────────────────┘       │ results      │
        ▲                    ▲                 └──────────────┘
        └──── Workflow (Step Functions): s07-day2-pipeline
```

- **S3**: storage for files, in folders. Your team has one folder, named after your seat.
- **Lambda**: runs your code only when it is called (you know it from Day 1).
- **DynamoDB**: a table in the cloud. One row ("item") per sample.
- **Step Functions**: a workflow. It calls your function in order and decides what happens when something fails.

## The day

| Time | Block |
|---|---|
| 0:00-0:20 | Toolbox tour (instructor): S3, Lambda containers, DynamoDB, Step Functions, ECS (demo), a web page for the Lab 1 function ([Day 1, Lab 3](../Day%201/Lab%203%20-%20Web%20function/README.md)). Why the cloud for prototyping: pay per use, visible cost. |
| 0:20-0:35 | Teams form, pick a scenario, sketch the pipeline on the [pitch template](pitch-template.md), one service per box |
| 0:35-2:10 | Milestones 1-4, then a stretch goal. Instructor check-in around 1:15. |
| 2:10-2:30 | Prepare the pitch from your decision cards |
| 2:30-3:00 | Presentations: about 6 minutes per team plus questions |

## Form a team in the portal

1. **One person** opens the course portal, enters the class code and chooses **Start a new team**. The portal shows the team code ("Team K7MQ2XPA. Share this code with your teammates").
2. **The others** enter the same class code, choose **Join a team** and type that team code.

Started a team by mistake? As long as nobody has joined it, click **Join a different team** under your team code and type your teammates' code.

Your whole team now works in **one** AWS seat (for example `s07`): everything you create is shared. Each person still has their **own CloudShell**, with their own files.

## Before you start (everyone)

1. In the portal, click **Open AWS workspace**. CloudShell opens.
2. Get the code. This works whether or not you have the folder from Day 1:
   ```bash
   cd ~ && git clone https://github.com/gattil/cloud-computing-training-labs.git 2>/dev/null; cd ~/cloud-computing-training-labs && git pull && cd "Day 2"
   ```
3. Load your seat's names into this terminal (`$SEAT`, `$DATA_BUCKET` and others):
   ```bash
   source "../Day 1/seat.sh"
   ```
   **What you should see:**
   ```
   Signed in as seat s07, deploying to eu-west-1
   ```

All commands in today's texts run from this `Day 2` folder. Run step 3 again in every new tab and after every new sign-in.

## Pick a scenario

| Scenario | Input | Your function | Your table |
|---|---|---|---|
| [Sequencing QC](scenarios/qc/README.md) | FASTQ files | computes read count, length, GC content, quality | QC numbers per sample |
| [Microscopy images](scenarios/microscopy/README.md) | PNG images of cells | counts cells | measurements per image |
| [Lab sample tracker](scenarios/tracker/README.md) | lab result files (CSV) | checks a result file | the state of each sample |

Open your scenario's README. It has the milestones, decision cards, prompt cards and hints.

## Share the work

Every milestone starts with a **Who does this?** box. Fill in names before you start: some tasks run in parallel (code, table design, diagram).

**The milestone's owner deploys.** The **Who does this?** box names each milestone's owner: the owner changes the files and runs `./deploy.sh` in their own CloudShell, because a deploy uses the files of the person who runs it. Teammates work out their part (memory and timeout, the workflow, the table design) and tell the owner.

**At the start of every milestone, everyone runs `./sync.sh`** with your scenario, for example `./sync.sh qc`. Every deploy saves its files as your team's copy, and `sync.sh` puts that copy into your CloudShell, so the next owner builds on top of the last deploy instead of undoing it. If you forget, `./deploy.sh` stops before it changes anything:

```
A teammate deployed after your last sync. Run ./sync.sh qc first, then deploy again.
```

If you had changed a file since your last sync, `sync.sh` keeps your version next to it (for example `handler.py.mine`) and says so. Copy back what you still need, then delete it.

Only one deploy can run at a time. If someone else is already deploying, you see:

```
course-s07-3f9a1c2b has been deploying for 2 min. Wait, or run again with FORCE=1 if that was more than 15 min ago.
```

The name is the teammate's session; each person sees their own with `aws sts get-caller-identity --query Arn --output text` (the last part). Wait for them. If their deploy really stopped (for example their session expired) more than 15 minutes ago, run `FORCE=1 ./deploy.sh qc` (with your scenario). If the stack is still busy from the last deploy, you see `Your stack is still updating (UPDATE_IN_PROGRESS). Wait a few minutes and run again.`

**If the owner has to leave**, they deploy what they have first. Then anyone runs `./sync.sh` and takes over. If that deploy fails, they paste the files they changed into the team chat instead.

## The four milestones

Each milestone is a goal, not a recipe. Work out the way with the hints, the AWS docs, the console or a chatbot. `./check.sh` tells you when the goal is reached: ✅, or ❌ with a hint. Like `./deploy.sh`, it first prints `Signed in as seat s07, ...`; the texts leave that line out.

| # | Step | Goal | Check |
|---|---|---|---|
| 1 | **Store** | Your samples are in your seat's storage folder | `./check.sh store` |
| 2 | **Process** | Your container function analyses one file and returns a result | `./check.sh process` |
| 3 | **Record** | The function saves its result in your table | `./check.sh record` |
| 4 | **Chain** | A workflow runs the function for each file and handles failures your way | `./check.sh chain` |

## Stretch goals (pick any, after milestone 4)

1. **Fan-out**: process about 20 samples in one workflow run, in parallel. Compare the time with one-by-one runs. Check: `./check.sh fanout`.
2. **Cost per sample**: from the function's run time and memory, work out the cost per sample, and per month at 1,000 samples a day.
3. **Break it on purpose**: feed the corrupted sample to your workflow and watch your failure path (decision card 4) run.

Your scenario README has the details.

## The pitch

At 2:10 fill in the [pitch template](pitch-template.md) from your decision cards: a diagram, your four decisions with reasons, the cost, and what changes at 100× scale. Anyone in the team can present it; the code is not needed.

## If something goes wrong

- **Your session expired** (sessions last 1 hour; commands fail with an "expired" message). Click **Open AWS workspace** in the portal again. Your files in CloudShell are kept. If a deploy was running when it expired, run `./deploy.sh` again. Then run `cd ~/cloud-computing-training-labs/"Day 2" && source "../Day 1/seat.sh"` again. Sign in through the portal first: with an expired sign-in, `source` closes the CloudShell tab.
- **The first deploy failed and every deploy after it fails too** (the stack is stuck in `ROLLBACK_COMPLETE`): run `aws cloudformation delete-stack --stack-name "$SEAT-day2"`, then `aws cloudformation wait stack-delete-complete --stack-name "$SEAT-day2"`, then deploy again.
- **"AccessDenied"**: you can only change things that start with your seat (for example `s07-...`). On your own resources, ask the instructor.
- **Really stuck**: call the instructor. Your team shares one seat, so the instructor can help right in it.
