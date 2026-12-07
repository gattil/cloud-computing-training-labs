# Day 2: build a cloud pipeline as a team

Today your team builds a small pipeline in the cloud and presents it at the end. The same four steps work for every team: **store** the data, **process** it in a function, **record** the results in a table, **chain** the steps in a workflow. At each step your team makes one real decision and writes down why.

```mermaid
---
config:
  flowchart:
    wrappingWidth: 400
---
flowchart LR
    subgraph W["`**4. Chain** – a workflow runs steps 1-3 for every file _(Step Functions)_`"]
        A["`**1. Store**
your data files
_S3: folders in the cloud_`"] -->|"one file"| B["`**2. Process**
your Python code
reads the file
_Lambda: a function_`"]
        B -->|"result"| C["`**3. Record**
one row
per sample
_DynamoDB: a table_`"]
    end
```

- **S3**: storage for files, in folders. Your team has one folder, named after your seat.
- **Lambda**: runs your code only when it is called (you know it from Day 1).
- **DynamoDB**: a table in the cloud. One row ("item") per sample.
- **Step Functions**: a workflow. It calls your function in order and decides what happens when something fails.

## The day

| Time | Block |
|---|---|
| 0:00-0:20 | Toolbox tour (instructor): S3, Lambda (code in the console, layers, containers), DynamoDB, Step Functions, ECS (demo), a web page for the Lab 1 function ([Day 1, Lab 3](../Day%201/Lab%203%20-%20Web%20function/README.md)). Why the cloud for prototyping: pay per use, visible cost. |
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

Today you use two things, both in your browser:

| | What it is | What you use it for |
|---|---|---|
| **AWS console** | The web pages of AWS: one page per function, table and workflow | Most of the day: you type your code and your workflow here and watch them run |
| **CloudShell** | A terminal inside the console | The setup, uploads, and `./check.sh` |

1. In the portal, click **Open AWS workspace**. CloudShell opens, inside the AWS console.
2. Get the code. This works whether or not you have the folder from Day 1.

   📋 **Paste this into CloudShell**
   ```bash
   cd ~ && git clone https://github.com/gattil/cloud-computing-training-labs.git 2>/dev/null; cd ~/cloud-computing-training-labs && git pull && cd "Day 2"
   ```
3. Load your seat's names into this terminal (`$SEAT`, `$DATA_BUCKET` and others).

   📋 **Paste this into CloudShell**
   ```bash
   source "../Day 1/seat.sh"
   ```
   👀 **You should see**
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

Open your scenario's README. It has the setup, the milestones, decision cards, chatbot questions and hints. Its first section, **How to read this page**, explains the blocks every step is made of (🖱️ Do this, 📋 Paste this, 👀 You should see...).

## Set up once, then work in the console

**One person** per team runs `./setup.sh` with your scenario, for example `./setup.sh qc`. It creates your team's empty function, table and workflow, and prints a link to each. Send the links to your teammates. Your scenario README shows it step by step.

After that, nobody deploys anything from CloudShell: you fill in the function and the workflow in the AWS console, where the whole team sees the same thing. Running `./setup.sh` again is safe: it only shows the links.

## Share the work

Every milestone starts with a **Who does this?** box. Fill in names before you start: some tasks run in parallel (code, table design, diagram).

**One owner per thing.** The box names an owner for the function and one for the workflow. Only the owner types there. If two people change the same function at the same time, the last one to save wins and the other's work is gone. Teammates work out their part (memory and timeout, the table design, the failure path), tell the owner, and reload the page to see the newest version.

**Save often.** Your code is only kept when you click **Deploy** (function) or **Save** (workflow). A session lasts 1 hour: what you typed but did not save is lost when it ends.

## The four milestones

Each milestone is a goal, not a recipe. The texts show where to click; what to write is yours. Work it out with the hints, the AWS docs or a chatbot. `./check.sh` tells you when the goal is reached: ✅, or ❌ with a hint. It first prints `Signed in as seat s07, ...`; the texts leave that line out.

| # | Step | Goal | Check |
|---|---|---|---|
| 1 | **Store** | Your samples are in your seat's storage folder | `./check.sh store` |
| 2 | **Process** | Your function analyses one file and returns a result | `./check.sh process` |
| 3 | **Record** | The function saves its result in your table | `./check.sh record` |
| 4 | **Chain** | A workflow runs the function for each file and handles failures your way | `./check.sh chain` |

## Stretch goals (pick any, after milestone 4)

1. **Fan-out**: process about 20 samples in one workflow run, in parallel. Compare the time with one-by-one runs. Check: `./check.sh fanout`.
2. **Cost per sample**: from the function's run time and memory, work out the cost per sample, and per month at 1,000 samples a day.
3. **Break it on purpose**: feed the corrupted sample to your workflow and watch your failure path (decision card 4) run.
4. **The same function as a container**: pack your code in a container with `./container.sh` (as in Day 1, Lab 2) and compare the two functions.

Your scenario README has the details.

## The pitch

At 2:10 fill in the [pitch template](pitch-template.md) from your decision cards: a diagram, your four decisions with reasons, the cost, and what changes at 100× scale. Anyone in the team can present it; the code is not needed.

## If something goes wrong

- **Your session expired** (sessions last 1 hour; the console signs you out, and commands fail with an "expired" message). Click **Open AWS workspace** in the portal again. Your files in CloudShell are kept, and so is everything you saved in the console. Then run `cd ~/cloud-computing-training-labs/"Day 2" && source "../Day 1/seat.sh"` again. Sign in through the portal first: with an expired sign-in, `source` closes the CloudShell tab.
- **You lost the links**: run `./setup.sh` with your scenario again. It shows them and changes nothing.
- **The setup failed**: run it again. It first removes what the failed try left behind.
- **You want to start over with an empty project**: this deletes your function's code, your workflow and your table. Run `aws cloudformation delete-stack --stack-name "$SEAT-day2"`, then `aws cloudformation wait stack-delete-complete --stack-name "$SEAT-day2"`, then `./setup.sh` with your scenario.
- **"AccessDenied"**: you can only change things that start with your seat (for example `s07-...`). On your own resources, ask the instructor.
- **Really stuck**: call the instructor. Your team shares one seat, so the instructor can help right in it.
