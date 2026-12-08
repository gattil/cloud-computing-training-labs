# Day 2: build a cloud pipeline as a team

Today your team builds a small pipeline in the cloud and presents it at the end. The same four steps work for every team: **store** the data, **process** it in a function, **record** the results in a table, **chain** the steps in a workflow. At each step your team makes one real decision and writes down why.

![Starting diagram: your team uploads files to an S3 folder, a Step Functions workflow calls a Lambda function for each file, the function reads one file and writes one item to a DynamoDB table. Yellow cards and dashed boxes are left for your team to fill in.](img/architecture-overview.png)

This is the **starting diagram** for every team. The solid parts are fixed: they are what `./setup.sh` creates and what runs at the end of milestone 4. The yellow cards and the dashed boxes are yours: fill them in as you make each decision, and use the result for your pitch. Your scenario README has the same diagram with your own files. To edit it, download [`architecture.drawio`](architecture.drawio) and open it at [app.diagrams.net](https://app.diagrams.net) (it has one page per scenario).

### The services you use today

Each service has an icon. You find the same icon in the AWS console, in the docs and on every AWS diagram.

| | Service | What it does for you | Find it in the console |
|---|---|---|---|
| ![S3 icon](img/aws/s3.png) | **Amazon S3** | Storage for files, in folders. Your team has one folder, named after your seat. | Search **S3** in the search bar at the top |
| ![Lambda icon](img/aws/lambda.png) | **AWS Lambda** | Runs your code only when it is called (you know it from Day 1). | Search **Lambda** |
| ![DynamoDB icon](img/aws/dynamodb.png) | **Amazon DynamoDB** | A table in the cloud. One row ("item") per sample. | Search **DynamoDB**, then **Tables** |
| ![Step Functions icon](img/aws/step-functions.png) | **AWS Step Functions** | A workflow. It calls your function in order and decides what happens when something fails. | Search **Step Functions**, then **State machines** |
| ![CloudShell icon](img/aws/cloudshell.png) | **AWS CloudShell** | A terminal in your browser, already signed in to your seat. | The **>_** icon at the top of the console |

You meet these in the stretch goals and the pitch:

| | Service | What it does | Where you meet it |
|---|---|---|---|
| ![ECR icon](img/aws/ecr.png) | **Amazon ECR** | Stores container images | Stretch goal 4 (`./container.sh`) |
| ![ECS icon](img/aws/ecs.png) | **Amazon ECS** | Runs containers that are always on or run longer than Lambda allows | Toolbox tour (demo), pitch section 4 |
| ![SQS icon](img/aws/sqs.png) | **Amazon SQS** | A queue that holds work until there is capacity | Pitch section 4 |

## The day

| Time | Block |
|---|---|
| 15 min | Toolbox tour (instructor): S3, Lambda (code in the console, layers, containers), DynamoDB, Step Functions, ECS (demo), a web page for the Lab 1 function ([Day 1, Lab 3](../Day%201/Lab%203%20-%20Web%20function/README.md)). Why the cloud for prototyping: pay per use, visible cost. |
| 15 min | Teams form, pick a scenario, sketch the pipeline on the [pitch template](pitch-template.md), starting from your scenario's starting diagram |
| 1h 45 min | Milestones 1-4, then a stretch goal. We check-in after approx 1h |
| 15 min | Prepare the pitch from your decision cards |
| 20 min | Presentations: about 6 minutes per team plus questions |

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

Your scenario README walks you through everything, starting with **Step 0: open your terminal**.

## Pick a scenario

| Scenario | Input | Your function | Your table |
|---|---|---|---|
| [Sequencing QC](scenarios/qc/README.md) | FASTQ files | computes read count, length, GC content, quality | QC numbers per sample |
| [Microscopy images](scenarios/microscopy/README.md) | PNG images of cells | counts cells | measurements per image |
| [Lab sample tracker](scenarios/tracker/README.md) | lab result files (CSV) | checks a result file | the state of each sample |

Open your scenario's README. It has Step 0 (open your terminal), the setup, the milestones, decision cards, chatbot questions and hints. Its first section, **How to read this page**, explains the blocks every step is made of (🖱️ Do this, 📋 Paste this, 👀 You should see...).

## Share the work

Every milestone starts with a **Who does this?** line or table. Before you start a milestone, agree out loud who does what: some tasks run in parallel (code, table design, diagram).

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

After about 2 hours fill in the [pitch template](pitch-template.md) from your decision cards: a diagram, your four decisions with reasons, the cost, and what changes at 100× scale. Anyone in the team 
can present it; the code is not needed.

## If something goes wrong

- **Your session expired** (sessions last 1 hour; the console signs you out, and commands fail with an "expired" message). Click **Open AWS workspace** in the portal again, then run Step 0 of your scenario README again. Your files in CloudShell are kept, and so is everything you saved in the console.
- **You lost the links**: run `./setup.sh` with your scenario again. It shows them and changes nothing.
- **The setup failed**: run it again. It first removes what the failed try left behind.
- **You want to start over with an empty project**: this deletes your function's code, your workflow and your table. Run `aws cloudformation delete-stack --stack-name "$SEAT-day2"`, then `aws cloudformation wait stack-delete-complete --stack-name "$SEAT-day2"`, then `./setup.sh` with your scenario.
- **"AccessDenied"**: you can only change things that start with your seat (for example `s07-...`). On your own resources, ask the instructor.
- **Really stuck**: call the instructor. Your team shares one seat, so the instructor can help right in it.
