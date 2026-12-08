# Scenario A: sequencing QC pipeline

FASTQ files arrive from the sequencer. Your pipeline computes quality numbers for each sample (read count, read length, GC content, base quality) and keeps them in a table.

![Your starting diagram: you upload the FASTQ files to an S3 folder; a Step Functions workflow calls your Lambda function for each file; the function reads one file and writes one item to a DynamoDB table. The yellow cards and dashed boxes are for your team to fill in.](../../img/architecture-qc.png)

This is your **starting diagram**. The solid parts are what you build in milestones 1-4. Fill in a yellow card each time you make a decision, and draw your failure path (card 4) in the dashed box. To edit it, download [`architecture.drawio`](../../architecture.drawio), open it at [app.diagrams.net](https://app.diagrams.net) and pick the page **qc**. The [overview](../../README.md#the-services-you-use-today) shows each service's icon and where to find it in the console.

## How to read this page

Every step uses the same blocks, always in this order:

| Block | What it means |
|---|---|
| 🖱️ **Do this** | Clicks in the AWS console, or one action in CloudShell. This is the work. |
| 📋 **Paste this** | Text to copy. The line above it says **where** it goes: CloudShell, the Lambda editor, a test event, the workflow editor. |
| 👀 **You should see** | What appears when it worked. You never type this. |
| 🤔 **Decide** | A decision card: your team picks one option and writes down why. |
| 💬 **Ask a chatbot** | A question to paste into any chatbot (ChatGPT, Claude, Gemini...). The answer is a draft: read it before you use it. |
| ✅ **Check** | A command for CloudShell that tells you whether the milestone is reached. |

Wherever you see `s07`, read your own seat. Write each decision and its reason on your [pitch template](../../pitch-template.md).

**What is in this folder** (you only need it for the setup and the stretch goals):
- `data/input/`: three small FASTQ files (`S1`, `S2`, `S3`: 60, 40 and 50 reads)
- `data/broken/`: one damaged file (`S4`), for stretch goal 3 only
- `app/handler.py`: the start of your function. `analyse()` is empty: that is milestone 2.
- `statemachine.asl.json`: the start of your workflow. It does nothing yet: that is milestone 4.
- `template.yaml`: what `./setup.sh qc` creates: function, table, workflow

---

## Step 0: open your terminal (everyone)

**Who does this?** Everyone, in their own CloudShell. **Run it again** after every new sign-in (sessions last 1 hour) and in every new CloudShell tab.

### 🖱️ Do this

In the course portal, click **Open AWS workspace**. CloudShell opens, inside the AWS console.

### 📋 Paste this into CloudShell

It gets the code (or updates it), goes into the `Day 2` folder and loads your seat's names (`$SEAT`, `$DATA_BUCKET` and others).

```bash
cd ~ && git clone https://github.com/gattil/cloud-computing-training-labs.git 2>/dev/null; cd ~/cloud-computing-training-labs && git pull && cd "Day 2" && source "../Day 1/seat.sh"
```

### 👀 You should see

```
Signed in as seat s07, deploying to eu-west-1
```

All commands on this page run in this `Day 2` folder.

---

## Setup: create the empty project (once per team)

**Who does this?** One person.

### 🖱️ Do this

In CloudShell, after Step 0, run the setup. It takes about two minutes.

### 📋 Paste this into CloudShell

```bash
./setup.sh qc
```

### 👀 You should see

```
Your project is ready.
Open these in your browser (hold Ctrl or Cmd and click):

  Files     https://eu-west-1.console.aws.amazon.com/s3/buckets/...&prefix=s07/
  Function  https://eu-west-1.console.aws.amazon.com/lambda/home?...s07-day2-process?tab=code
  Table     https://eu-west-1.console.aws.amazon.com/dynamodbv2/home?...s07-day2-results
  Workflow  https://eu-west-1.console.aws.amazon.com/states/home?...s07-day2-pipeline

Your function's ARN (its full name; you need it in milestone 4):

  arn:aws:lambda:eu-west-1:...:function:s07-day2-process
```

![CloudShell after ./setup.sh: "Your project is ready.", the four links and the function's ARN](../../img/setup-done.png)

Send the four links to your teammates (team chat). Anyone can run `./setup.sh qc` again to see them: it never changes a project that already exists.

From here on you work in the **AWS console**, in your browser. CloudShell is only for uploads and checks.

---

## Milestone 1: Store

**Goal:** your three samples are in your seat's storage folder, `s07/input/`.

**Who does this?** One person. The others start reading milestone 2.

### 🖱️ Do this

1. Upload the samples from CloudShell (the files are already there).
2. Open the **Files** link from the setup. Click the folder `input/`: you see your three files.

### 📋 Paste this into CloudShell

```bash
aws s3 cp scenarios/qc/data/input/ "s3://$DATA_BUCKET/$SEAT/input/" --recursive
```

### 👀 You should see

In CloudShell, one line per file:
```
upload: scenarios/qc/data/input/S1.fastq to s3://.../s07/input/S1.fastq
```
In the console: `S1.fastq`, `S2.fastq` and `S3.fastq` in the folder `input/`.

![CloudShell: three upload lines, then ./check.sh store says 3 files in s01/input/](../../img/qc-m1-upload.png)

![S3 console, folder input/: S1.fastq, S2.fastq and S3.fastq](../../img/qc-m1-files.png)

> Always use the **Files** link. If you open S3 another way and see "Access denied", that is because you may only look into your own folder.

### 🤔 Decide: how do you name your samples? (decision card 1)

The table uses the file name as the sample ID (`S1.fastq` → `S1`).
- **Keep the names** (`S1`): short, but two runs of the sequencer with an `S1` overwrite each other.
- **Add the run or date** (`2026-12-02_S1`): unique and sortable, longer IDs.

If you rename, use your new names wherever this page says `S1`.

### ✅ Check

New CloudShell tab, or signed in again? Run [Step 0](#step-0-open-your-terminal-everyone) first.

```bash
./check.sh store
```
```
✅ 3 file(s) in s07/input/
```

---

## Milestone 2: Process

**Goal:** your function reads one FASTQ file and returns its QC numbers.

**Who does this?** Agree who takes which track. They run in parallel.

| Track | Task |
|---|---|
| A | Owner of the function: writes `analyse()` in the Lambda console |
| B | Designs the table: decision card 3 (milestone 3) |
| C | Fills in the starting diagram (top of this page) for the pitch; decision card 2 (tells A the choice) |

**Only A types in the function.** The console has no "undo" between people: if two of you edit the same function at once, the last one to click **Deploy** wins. The others open the same page to read, and reload it to see A's newest code.

### 💬 Ask a chatbot

> I write a Python function `analyse(data)` for AWS Lambda. `data` is the content of a FASTQ file as bytes. Return a dict with the number of reads, the mean read length, the GC content in percent and the mean base quality (Phred+33). Use only the Python standard library. Return plain Python numbers (int or float), rounded to 2 decimals. If the file is not valid FASTQ, raise a ValueError with a clear message. Explain each line.

**A good answer looks like this:** 15 to 30 lines. It turns the bytes into text (`data.decode()`), splits it into lines, takes them 4 at a time, counts G and C, turns each quality letter into a number with `ord(letter) - 33`, and ends with `return {...}`. Keep the name `analyse(data)`; do not let it change `lambda_handler`.

<details>
<summary>Hint 1: the idea</summary>

A FASTQ file has 4 lines per read: `@read name`, the bases, `+`, and one quality letter per base. GC content = (number of G + number of C) / number of bases × 100. A quality letter's score is its character code minus 33.
</details>

<details>
<summary>Hint 2: the docs</summary>

How Lambda calls your Python code: [Lambda function handler in Python](https://docs.aws.amazon.com/lambda/latest/dg/python-handler.html). Quality letters: the "Encoding" part of [FASTQ format](https://en.wikipedia.org/wiki/FASTQ_format#Encoding).
</details>

<details>
<summary>Hint 3: a start</summary>

```python
lines = data.decode().splitlines()
bases = lines[1::4]      # every 4th line, starting at the 2nd: the bases
quals = lines[3::4]      # every 4th line, starting at the 4th: the quality letters
```
</details>

### 🖱️ Do this: put your code into the function

1. Open the **Function** link from the setup. You are on the page of `s07-day2-process`, on the **Code** tab. The editor shows the file `handler.py`.
2. Find `def analyse(data):`. Replace the line `raise NotImplementedError("Milestone 2: your analysis goes here")` with your own code. Keep the 4 spaces at the start of each line.
3. Click **Deploy** (next to the editor). Until you do, AWS still runs the old code.

![Lambda console, Code tab: handler.py in the editor, the Deploy and Test buttons on the left](../../img/qc-m2-code.png)

### 👀 You should see

A green bar: `Successfully updated the function s07-day2-process`.

![Green bar at the top of the Lambda console: Successfully updated the function](../../img/deployed.png)

### 🖱️ Do this: run the function on one file

1. Click the **Test** tab.
2. **Event name:** type `S1`.
3. **Event JSON:** delete what is there and paste the line below.
4. Click **Save**, then **Test**.

![Test tab: Event name S1 and the Event JSON with the key of S1.fastq](../../img/qc-m2-test-event.png)

### 📋 Paste this into Event JSON

Use your own seat instead of `s07`.

```json
{"key": "s07/input/S1.fastq"}
```

### 👀 You should see

A green box, `Executing function: succeeded`. Click **Details**: your numbers plus the sample ID, for example

```json
{"reads": 60, "meanLength": 99.6, "gc": 50.67, "meanQuality": 35.0, "sampleId": "S1"}
```

![Green test result: Executing function succeeded, with the response under Details](../../img/qc-m2-test-ok.png)

A red box means your code stopped: read the `errorMessage`. `Milestone 2: your analysis goes here` means you did not click **Deploy** yet.

![Red test result whose errorMessage says: Milestone 2: your analysis goes here](../../img/test-failed.png)

### 🤔 Decide: how much memory, how long? (decision card 2)

Lambda bills memory × run time, and more memory also means more CPU.
- **128 MB:** cheapest per second, but slower CPU. Fine for small text files.
- **512 MB** (the start value): a middle ground.
- **1769 MB:** one full CPU. Costs more per second, but may finish so much faster that it costs about the same.

And the timeout: short (10 s) stops a stuck run early; long (60 s) leaves room for big files. Stretch goal 2 lets you measure this.

**To change them** (A does it): **Configuration** tab → **General configuration** → **Edit** → set **Memory** and **Timeout** → **Save**.

### ✅ Check

New CloudShell tab, or signed in again? Run [Step 0](#step-0-open-your-terminal-everyone) first.

```bash
./check.sh process
```
```
✅ The process function returns a sampleId
```

---

## Milestone 3: Record

**Goal:** each time the function runs, its result is saved as one item in your table `s07-day2-results`.

**Who does this?** Agree who takes which track.

| Track | Task |
|---|---|
| A | Owner of the function: adds the `write_result(...)` call |
| B | Decision card 3: what is in each item (tells A) |
| C | Finds the items in the DynamoDB console |

`write_result(item)` is already in `handler.py`. It saves a dict as one item. Every item needs a `"sampleId"`: it is the table's key, so a second result for `S1` replaces the first.

### 🤔 Decide: what do you record per sample? (decision card 3)

- **Only the QC numbers:** small and simple, but later nobody knows where or when they came from.
- **Numbers + the file key + the time of analysis:** you can trace every result back to its file. A few more fields.
- **Numbers + a verdict** (`"pass"` or `"fail"` against thresholds you choose): the lab sees at a glance what to resequence, but you must agree on the thresholds and defend them.

### 💬 Ask a chatbot

> In AWS DynamoDB, what is a partition key? My table has the partition key "sampleId". What happens when I save two items with the same sampleId? Explain in 5 sentences for a biologist.

**A good answer looks like this:** a short explanation that the key identifies one item (like a sample ID in a lab book) and that the second save overwrites the first.

<details>
<summary>Hint 1: the idea</summary>

`lambda_handler` already has the result and the sample ID. Save them together, then return.
</details>

<details>
<summary>Hint 2: the docs</summary>

[Core components of DynamoDB](https://docs.aws.amazon.com/amazondynamodb/latest/developerguide/HowItWorks.CoreComponents.html): tables, items, attributes and primary keys.
</details>

<details>
<summary>Hint 3: a start</summary>

```python
write_result(...)   # at the "Milestone 3" comment: save the same dict that the return line sends back
```
</details>

### 🖱️ Do this: save the result

1. Open the **Function** link, **Code** tab.
2. In `lambda_handler`, find the comment `# Milestone 3: save the result here with write_result(...)`. Add your `write_result(...)` line there.
3. Click **Deploy**.
4. **Test** tab → **Test** (your event `S1` is still there).

### 🖱️ Do this: look at the table

1. Open the **Table** link from the setup. You are on **Explore items**, with `s07-day2-results` selected.
2. Under **Scan, query or search items**, keep **Scan** and click **Run**.

### 👀 You should see

One row with `sampleId` `S1` and one column per number. Run the function test again: still one row, because the same key replaces the item.

![DynamoDB Explore items after Run: Completed, one item returned, sampleId S1](../../img/qc-m3-table.png)

If the function test shows `is not JSON serializable`, your result holds something that is not a number, text, list or dict. Turn it into one of those.

### ✅ Check

New CloudShell tab, or signed in again? Run [Step 0](#step-0-open-your-terminal-everyone) first.

```bash
./check.sh process && ./check.sh record
```
```
✅ The process function returns a sampleId
✅ Results table has items
```

---

## Milestone 4: Chain

**Goal:** a workflow processes each file you give it, and when the function fails, the workflow follows the path your team chose.

**Who does this?** Agree who takes which track.

| Track | Task |
|---|---|
| B | Owner of the workflow: decision card 4, drafts the workflow and puts it into the console |
| A | Helps B check the draft against decision card 4. If your choice needs a change in the function, A makes it |
| C | Starts runs and watches them |

The workflow gets one file per run, as `{"key": "s07/input/S1.fastq"}`. It may only call your function: saving is the function's job (milestone 3).

### 🤔 Decide: what happens when a sample fails? (decision card 4)

- **Retry:** try again a few times (`Retry`). Good for short hiccups; a damaged file fails every time and costs every try.
- **Skip:** catch the error and end the run normally (`Catch`). Nothing stops, but nobody notices the missing sample.
- **Flag:** mark the sample for a human. For example the function returns `"status": "needs_review"` instead of crashing (and saves it), and a `Choice` state sends flagged samples down their own path. More work, nothing gets lost.

### 💬 Ask a chatbot

Put in your function's ARN (the last line of `./setup.sh qc`) and your choice from decision card 4.

> Write an AWS Step Functions state machine in Amazon States Language (JSON). It has a Task state that calls the Lambda function with the ARN (paste your function's ARN here). The run input is {"key": "..."} and goes to the function unchanged. If the function fails: (write your choice from decision card 4). The workflow must not call any other service. Explain each field.

**A good answer looks like this:** a JSON object with `"StartAt"` and `"States"`, a state with `"Type": "Task"` and your function's ARN as `"Resource"`, plus a `"Retry"` or `"Catch"` list, or a `"Choice"` state, depending on your card; 15 to 30 lines. If the chatbot adds a DynamoDB or S3 step, remove it: your workflow is not allowed to call them. If it writes `"Resource": "arn:aws:states:::lambda:invoke"` with a `Payload`, that works too, but the function's answer then sits under `Payload` (it matters for a `Choice` state).

<details>
<summary>Hint 1: the idea</summary>

A `Task` state calls your function and passes the run input to it. `Retry` and `Catch` on that state say what happens when it fails. A `Choice` state picks the next state from a value in the function's answer.
</details>

<details>
<summary>Hint 2: the docs</summary>

[Invoke Lambda with Step Functions](https://docs.aws.amazon.com/step-functions/latest/dg/connect-lambda.html) and [Handling errors in Step Functions workflows](https://docs.aws.amazon.com/step-functions/latest/dg/concepts-error-handling.html).
</details>

<details>
<summary>Hint 3: a start</summary>

```json
"Type": "Task",
"Resource": "arn:aws:lambda:eu-west-1:...:function:s07-day2-process",
"Catch": [{ "ErrorEquals": ["States.ALL"], "Next": "YourFailurePath" }],
```
</details>

### 🖱️ Do this: put your workflow into the console

1. Open the **Workflow** link from the setup. You are on the page of `s07-day2-pipeline`.
2. Click **Edit**. The workflow editor opens.
3. At the top, switch from **Design** to **Code**. You see the workflow as JSON, with one state called `Start` that does nothing.
4. Select everything in the editor, delete it, and paste your workflow.
5. Click **Save**. If a box asks about the role or its permissions, keep the role as it is and confirm.

### 👀 You should see

The picture next to the code now shows your states (your Task, and your failure path). A red mark in the code means the JSON is not valid: a missing comma or bracket is the usual reason.

![Step Functions editor in Code view: the JSON on the left, the picture of the states on the right](../../img/workflow-code.png)

### 🖱️ Do this: start a run

1. Click **Execute**. A new browser tab opens with the **Start execution** box (on the workflow's page, the button **Start execution** opens the same box).
2. In **Input**, delete what is there and paste the line below.
3. Click **Start execution**.
4. Do the same for `S2` and `S3`.

![Start execution box: the Input holds the key of S1.fastq](../../img/qc-m4-start.png)

### 📋 Paste this into Input

Use your own seat instead of `s07`.

```json
{"key": "s07/input/S1.fastq"}
```

### 👀 You should see

The run's page, with the **Graph view**: green states worked; a red state shows its error when you click it. At the top: **Succeeded**.

![A finished workflow run: Execution status Succeeded](../../img/workflow-run.png)

### ✅ Check

New CloudShell tab, or signed in again? Run [Step 0](#step-0-open-your-terminal-everyone) first.

Wait until the runs have finished.

```bash
./check.sh chain
```
```
✅ Pipeline succeeded and the table has 3 items for 3 files
```

---

## Stretch goals (pick any)

Pass `./check.sh chain` first. Goals 1 and 3 can turn it red again, on purpose.

### 1. Fan-out

**Goal:** one workflow run processes about 20 samples, up to 10 at the same time.

#### 🖱️ Do this

1. Make more samples by copying yours under new names, and write the list of files into `run.json` (first block below).
2. In the workflow editor (**Edit** → **Code**), change the workflow so a `Map` state runs your Task for each item, with `"MaxConcurrency"` between 1 and 10 (all teams share one AWS account). **Save**.
3. Start one run with the whole list (second block below).
4. Compare the run time with `MaxConcurrency` 10 and 1. Docs: [Map state in inline mode](https://docs.aws.amazon.com/step-functions/latest/dg/state-map-inline.html).

#### 📋 Paste this into CloudShell

```bash
for i in 1 2 3 4 5 6; do for f in S1 S2 S3; do aws s3 cp "s3://$DATA_BUCKET/$SEAT/input/$f.fastq" "s3://$DATA_BUCKET/$SEAT/input/${f}_copy$i.fastq"; done; done
aws s3api list-objects-v2 --bucket "$DATA_BUCKET" --prefix "$SEAT/input/" --query '{keys: Contents[].{key: Key}}' --output json > run.json
```

`run.json` looks like `{"keys": [{"key": "s07/input/S1.fastq"}, ...]}`: each item is exactly what your function expects. After you saved the workflow:

```bash
aws stepfunctions start-execution --state-machine-arn "arn:aws:states:$LAB_REGION:$ACCOUNT:stateMachine:$SEAT-day2-pipeline" --input file://run.json
```

<details>
<summary>Hint: a start</summary>

```json
"Type": "Map",
"ItemsPath": "$.keys",
"MaxConcurrency": 10,
"ItemProcessor": { "StartAt": "...", "States": { ... } },
```
</details>

#### ✅ Check

```bash
./check.sh fanout
```
```
✅ Map state with MaxConcurrency 10 or less and a successful run
```

### 2. Cost per sample

**Goal:** a cost per sample, and per month at 1,000 samples a day, for your pitch.

#### 🖱️ Do this

1. Open the **Function** link → **Test** tab → **Test**. Run it twice: the first run includes start-up time.
2. Click **Details** and read the **Summary**.
3. Work out the cost: memory in GB × billed seconds × price per GB-second, plus a price per request. Find the prices for Europe (Ireland) on [AWS Lambda pricing](https://aws.amazon.com/lambda/pricing/), and add the workflow ([Step Functions pricing](https://aws.amazon.com/step-functions/pricing/)) and the table writes ([DynamoDB pricing](https://aws.amazon.com/dynamodb/pricing/on-demand/)). The prices are in US dollars: convert to CHF at today's rate.
4. Try another memory size (decision card 2) and compare.

#### 👀 You should see

```
Duration: 41.20 ms   Billed duration: 42 ms   Resources configured: 512 MB   Max memory used: 78 MB
```

### 3. Break it on purpose

**Goal:** see your failure path from decision card 4 run on a damaged file.

`data/broken/S4.fastq` lost its end: the last read has no quality line.

#### 🖱️ Do this

1. Upload the damaged file to its own folder, never into `input/` (block below).
2. Open the **Workflow** link → **Start execution** with the input `{"key": "s07/broken/S4.fastq"}` (your own seat). If your workflow has the `Map` state from stretch goal 1, it expects a list: use `{"keys": [{"key": "s07/broken/S4.fastq"}]}`.
3. Look at the run. Did it follow your path?

#### 📋 Paste this into CloudShell

```bash
aws s3 cp scenarios/qc/data/broken/S4.fastq "s3://$DATA_BUCKET/$SEAT/broken/S4.fastq"
```

#### 👀 You should see

Your failure path in the graph. If the run is green and `S4` has normal numbers in the table, your `analyse()` did not notice the damage: make it check that the file has 4 lines per read, click **Deploy** and try again.

If your path ends the run as failed, `./check.sh chain` now shows `❌ The last pipeline run is FAILED`. That is expected. Start a run on a good file to make it green again.

### 4. The same function as a container

**Goal:** your code runs a second time, packed in a container (as in Day 1, Lab 2), and you can say what differs.

A container holds your code and everything it needs in one image. You cannot edit it in the console: every change means building and uploading the image again.

#### 🖱️ Do this

1. Fetch your code from the console function into CloudShell (first block below).
2. Build the container and create the second function, `s07-day2-process-container`. The first run takes a few minutes (second block).
3. In the Lambda console, open **Functions** → `s07-day2-process-container`. Look at the **Image** tab where the other function has **Code**. Run the same test event on both and compare the **Summary** (duration, **Init duration**, memory).

#### 📋 Paste this into CloudShell

```bash
curl -s "$(aws lambda get-function --function-name "$SEAT-day2-process" --query Code.Location --output text)" -o code.zip && unzip -o code.zip handler.py -d scenarios/qc/app/ && rm code.zip
```

```bash
./container.sh qc
```

#### 👀 You should see

```
Your container function is ready: s07-day2-process-container
```

For your pitch: which one starts faster? Which one is easier to change? When would you need the container?
