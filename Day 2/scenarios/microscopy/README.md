# Scenario B: microscopy image pipeline

The microscope saves grayscale images of cells. Your pipeline counts the cells in each image and keeps the measurements in a table.

```
 s07/input/cells1.png ─▶ s07-day2-process (count cells) ─▶ s07-day2-results (one item per image)
                          ▲ called by the workflow s07-day2-pipeline
```

**What is in this folder:**
- `data/input/`: three small images (`cells1`, `cells2`, `cells3`, 128 × 128 pixels): bright cells on a dark background
- `data/broken/`: one damaged image (`cells4`), for stretch goal 3 only
- `app/handler.py`: your function. `analyse()` is empty: that is milestone 2.
- `template.yaml`: what `./deploy.sh microscopy` creates: function, table, workflow
- `statemachine.asl.json`: the workflow. It does nothing yet: that is milestone 4.

All commands run from the `Day 2` folder, after `source "../Day 1/seat.sh"` (see the [Day 2 README](../../README.md)). Write each decision and its reason on your [pitch template](../../pitch-template.md).

---

## Milestone 1: Store

**Goal:** your three images are in your seat's storage folder, `$SEAT/input/`.

**Who does this?** One person: ______ (the others start reading milestone 2)

**Upload the images:**
```bash
aws s3 cp scenarios/microscopy/data/input/ "s3://$DATA_BUCKET/$SEAT/input/" --recursive
```
**What you should see** (one line per file):
```
upload: scenarios/microscopy/data/input/cells1.png to s3://.../s07/input/cells1.png
```

**Decision card 1: how do you name your images?** The table uses the file name as the sample ID (`cells1.png` → `cells1`).
- **Keep the names** (`cells1`): short, but the next experiment's `cells1` overwrites this one.
- **Add plate, well and date** (`2026-12-02_plateA_B3`): unique and easy to trace back, longer IDs.

If you rename, use your new names wherever a command below says `cells1`.

**Check:**
```bash
./check.sh store
```
```
✅ 3 file(s) in s07/input/
```

---

## Milestone 2: Process

**Goal:** your container function reads one image and returns its cell count.

**Who does this?** These run in parallel:

| Track | Task | Name |
|---|---|---|
| A | Write `analyse()` in `app/handler.py`, then deploy | |
| B | Design the table: decision card 3 (milestone 3) | |
| C | Draw the pipeline diagram on the pitch template; decision card 2 (tell A your choice) | |
| Deploy | **A**, the owner of this milestone, in A's CloudShell: `./deploy.sh microscopy`. The others tell A their changes. | |

**Deploy early.** The first deploy takes a few minutes and creates the function, the table and the workflow. A runs it now and, while it runs, writes the code in a second tab (**Actions > New tab**, then `cd ~/cloud-computing-training-labs/"Day 2" && source "../Day 1/seat.sh"`):
```bash
./deploy.sh microscopy
```
The end looks like this:
```
Deployed. Your files are now the team copy: teammates run ./sync.sh microscopy to get them.
What was created:
FunctionName    s07-day2-process
StateMachineArn arn:aws:states:eu-west-1:...:stateMachine:s07-day2-pipeline
TableName       s07-day2-results
```

**Track A: write `analyse()`.** Open the file with `nano scenarios/microscopy/app/handler.py` (save with `Ctrl+O`, `Enter`; quit with `Ctrl+X`). `analyse(data)` gets the image as bytes and returns a dict, for example `{"cells": 12, "meanArea": 41.5}`. Try it in CloudShell before deploying. Install the image libraries once, then run it:
```bash
pip install --no-cache-dir boto3 numpy scipy Pillow
cd scenarios/microscopy/app && python3 -c 'import handler; print(handler.analyse(open("../data/input/cells1.png", "rb").read()))'; cd ../../..
```
`cells1` has 12 cells, `cells2` 25, `cells3` 40 (some touch, so a count close to that is fine). Then deploy it: `./deploy.sh microscopy`.

**Decision card 2: how much memory, how long?** In `template.yaml`, `MemorySize` (MB) and `Timeout` (seconds) set the size of the function. Tell A your choice; A changes the file and deploys. Lambda bills memory × run time, and more memory also means more CPU.
- **128 MB:** cheapest per second, but loading numpy and scipy may be slow or run out of memory.
- **512 MB** (the start value): a middle ground.
- **1769 MB:** one full CPU. Costs more per second, but may finish so much faster that it costs about the same.

And the timeout: short (10 s) stops a stuck run early; long (60 s) leaves room for big images. Stretch goal 2 lets you measure this.

**Prompt card** (paste into any chatbot, fill in your choices):
> I write a Python function `analyse(data)` for AWS Lambda. `data` is the content of a grayscale PNG image as bytes: bright round cells on a dark background, with a little noise. Count the cells: keep the pixels brighter than a threshold, then count the groups of touching bright pixels with scipy.ndimage.label. Also return the mean cell area in pixels. Use Pillow, numpy and scipy, and import them inside the function. Return plain Python numbers (use int() and float()). If the image cannot be read, let the error happen. Explain each line.

**Expected shape:** 10 to 20 lines. It opens the bytes with `Image.open(io.BytesIO(data))`, turns the image into a numpy array, compares it with a threshold, calls `ndimage.label(...)` and ends with `return {...}`. Keep the name `analyse(data)`; do not let it change `lambda_handler`.

<details>
<summary>Hint 1: the idea</summary>

An image is a grid of numbers (0 = black, 255 = white). Pixels above a threshold are "cell"; everything else is background. Groups of touching cell pixels are one cell each ("connected components"). Very small groups are noise: you may ignore them.
</details>

<details>
<summary>Hint 2: the docs</summary>

How Lambda calls your Python code: [Lambda function handler in Python](https://docs.aws.amazon.com/lambda/latest/dg/python-handler.html). Counting groups: [scipy.ndimage.label](https://docs.scipy.org/doc/scipy/reference/generated/scipy.ndimage.label.html).
</details>

<details>
<summary>Hint 3: a start</summary>

```python
import io
import numpy as np
from PIL import Image
pixels = np.array(Image.open(io.BytesIO(data)).convert("L"))
mask = pixels > 100      # bright enough to be a cell: your team picks the number
```
</details>

**Try the deployed function** with one file:
```bash
aws lambda invoke --function-name "$SEAT-day2-process" --cli-binary-format raw-in-base64-out --payload "{\"key\": \"$SEAT/input/cells1.png\"}" out.json && cat out.json
```
You see your numbers plus `"sampleId": "cells1"`. If you see `errorMessage`, read it: `Milestone 2: your analysis goes here` means the deployed code is still the empty one.

**Check:**
```bash
./check.sh process
```
```
✅ The process function returns a sampleId
```

---

## Milestone 3: Record

**Goal:** each time the function runs, its result is saved as one item in your table `$SEAT-day2-results`.

**Everyone first:** `./sync.sh microscopy`. It fetches the files of your team's last deploy into your CloudShell.

**Who does this?**

| Track | Task | Name |
|---|---|---|
| A | Call `write_result(...)` in `lambda_handler` (see the `Milestone 3` comment), then deploy | |
| B | Decision card 3: what is in each item | |
| C | Find the items in the DynamoDB console | |
| Deploy | **A**, the owner of this milestone, in A's CloudShell: `./deploy.sh microscopy`. The others tell A their changes. | |

`write_result(item)` is already in `handler.py`. It saves a dict as one item. Every item needs a `"sampleId"`: it is the table's key, so a second result for `cells1` replaces the first.

**Decision card 3: what do you record per image?**
- **Only the cell count:** small and simple, but nobody can repeat or question the count later.
- **Count + mean cell area + the threshold you used:** anyone can repeat the analysis and compare runs. A few more fields.
- **Count + a verdict** (for example `"ok"` or `"too_dense"` above a number of cells you choose): the lab sees at a glance which wells to look at, but you must agree on the limit and defend it.

**Prompt card:**
> In AWS DynamoDB, what is a partition key? My table has the partition key "sampleId". What happens when I save two items with the same sampleId? Explain in 5 sentences for a biologist.

**Expected shape:** a short explanation that the key identifies one item (like a sample ID in a lab book) and that the second save overwrites the first.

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

After the deploy, run the function once (the process check does that for you), then check the table:
```bash
./check.sh process && ./check.sh record
```
```
✅ The process function returns a sampleId
✅ Results table has items
```
To see the items: **Open AWS console** in the portal → **DynamoDB** → **Tables** → `s07-day2-results` → **Explore table items**. Or `aws dynamodb scan --table-name "$SEAT-day2-results"`.

If you see `is not JSON serializable` (for example `int64`), a number is a numpy number, not a plain Python one. Turn it into one with `float(...)` or `int(...)`.

---

## Milestone 4: Chain

**Goal:** a workflow processes each file you give it, and when the function fails, the workflow follows the path your team chose.

**Everyone first:** `./sync.sh microscopy`. It fetches the files of your team's last deploy into your CloudShell.

**Who does this?**

| Track | Task | Name |
|---|---|---|
| B | Decision card 4; draft the workflow with the prompt card, put it into `statemachine.asl.json`, then deploy | |
| A | Help B check the draft against decision card 4. If your choice needs a change in `handler.py`, write it and send it to B (team chat) | |
| C | Start runs and watch them in the Step Functions console | |
| Deploy | **B**, the owner of this milestone, in B's CloudShell: `./deploy.sh microscopy`. The others tell B their changes. | |

The workflow gets one file per run, as `{"key": "s07/input/cells1.png"}`. It may only call your function: saving is the function's job (milestone 3). In the file, write `"${ProcessFunctionArn}"` where you need your function: AWS fills in the real one.

**Decision card 4: what happens when a sample fails?**
- **Retry:** try again a few times (`Retry`). Good for short hiccups; a damaged file fails every time and costs every try.
- **Skip:** catch the error and end the run normally (`Catch`). Nothing stops, but nobody notices the missing sample.
- **Flag:** mark the sample for a human. For example the function returns `"status": "needs_review"` instead of crashing (and saves it), and a `Choice` state sends flagged samples down their own path. More work, nothing gets lost.

**Prompt card:**
> Write an AWS Step Functions state machine in Amazon States Language (JSON). It has a Task state that calls a Lambda function whose ARN is written exactly as "${ProcessFunctionArn}". The run input is {"key": "..."} and goes to the function unchanged. If the function fails: (write your choice from decision card 4). The workflow must not call any other service. Explain each field.

**Expected shape:** a JSON object with `"StartAt"` and `"States"`, a state with `"Type": "Task"` and `"Resource": "${ProcessFunctionArn}"`, plus a `"Retry"` or `"Catch"` list, or a `"Choice"` state, depending on your card; 15 to 30 lines. If the chatbot adds a DynamoDB or S3 step, remove it: your workflow is not allowed to call them. If it writes `"Resource": "arn:aws:states:::lambda:invoke"` with a `Payload`, that works too, but the function's answer then sits under `Payload` (it matters for a `Choice` state).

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
"Resource": "${ProcessFunctionArn}",
"Catch": [{ "ErrorEquals": ["States.ALL"], "Next": "YourFailurePath" }],
```
</details>

Before deploying, check that the file is valid JSON (it prints `OK`):
```bash
python3 -m json.tool scenarios/microscopy/statemachine.asl.json > /dev/null && echo OK
```

After the deploy, start one run per file:
```bash
for f in cells1 cells2 cells3; do aws stepfunctions start-execution --state-machine-arn "arn:aws:states:$LAB_REGION:$ACCOUNT:stateMachine:$SEAT-day2-pipeline" --input "{\"key\": \"$SEAT/input/$f.png\"}"; done
```
Watch them: console → **Step Functions** → `s07-day2-pipeline` → click a run → **Graph view**. Green states worked; a red state shows its error.

**Check** (wait until the runs have finished):
```bash
./check.sh chain
```
```
✅ Pipeline succeeded and the table has 3 items for 3 files
```

---

## Stretch goals (pick any)

Pass `./check.sh chain` first. Before each goal everyone runs `./sync.sh microscopy`; whoever works on the goal deploys. Goals 1 and 3 can turn it red again, on purpose.

### 1. Fan-out

**Goal:** one workflow run processes about 20 samples, up to 10 at the same time.

Make more samples by copying yours under new names (still in `input/`), and write the list of files into `run.json`:
```bash
for i in 1 2 3 4 5 6; do for f in cells1 cells2 cells3; do aws s3 cp "s3://$DATA_BUCKET/$SEAT/input/$f.png" "s3://$DATA_BUCKET/$SEAT/input/${f}_copy$i.png"; done; done
aws s3api list-objects-v2 --bucket "$DATA_BUCKET" --prefix "$SEAT/input/" --query '{keys: Contents[].{key: Key}}' --output json > run.json
```
`run.json` looks like `{"keys": [{"key": "s07/input/cells1.png"}, ...]}`: each item is exactly what your function expects. Change the workflow so a `Map` state runs your Task for each item, with `"MaxConcurrency"` between 1 and 10 (all teams share one AWS account). Deploy, then start one run:
```bash
aws stepfunctions start-execution --state-machine-arn "arn:aws:states:$LAB_REGION:$ACCOUNT:stateMachine:$SEAT-day2-pipeline" --input file://run.json
```
Compare the run time with `MaxConcurrency` 10 and 1. Docs: [Map state in inline mode](https://docs.aws.amazon.com/step-functions/latest/dg/state-map-inline.html).

<details>
<summary>Hint: a start</summary>

```json
"Type": "Map",
"ItemsPath": "$.keys",
"MaxConcurrency": 10,
"ItemProcessor": { "StartAt": "...", "States": { ... } },
```
</details>

```bash
./check.sh fanout
```
```
✅ Map state with MaxConcurrency 10 or less and a successful run
```

### 2. Cost per sample

**Goal:** a cost per sample, and per month at 1,000 samples a day, for your pitch.

Run the function once and read its bill line (run it twice: the first run includes start-up time):
```bash
aws lambda invoke --function-name "$SEAT-day2-process" --cli-binary-format raw-in-base64-out --payload "{\"key\": \"$SEAT/input/cells1.png\"}" --log-type Tail --query LogResult --output text out.json | base64 -d | grep REPORT
```
```
REPORT RequestId: ...  Duration: 41.20 ms  Billed Duration: 42 ms  Memory Size: 512 MB  Max Memory Used: 78 MB
```
Lambda cost = memory in GB × billed seconds × price per GB-second, plus a price per request. Find the prices for Europe (Ireland) on [AWS Lambda pricing](https://aws.amazon.com/lambda/pricing/), and add the workflow ([Step Functions pricing](https://aws.amazon.com/step-functions/pricing/)) and the table writes ([DynamoDB pricing](https://aws.amazon.com/dynamodb/pricing/on-demand/)). The prices are in US dollars: convert to CHF at today's rate. Try another `MemorySize` (decision card 2) and compare.

### 3. Break it on purpose

**Goal:** see your failure path from decision card 4 run on a damaged file.

`data/broken/cells4.png` is only the first half of an image, as after a failed upload. Upload it to its own folder (never into `input/`) and run the workflow on it:
```bash
aws s3 cp scenarios/microscopy/data/broken/cells4.png "s3://$DATA_BUCKET/$SEAT/broken/cells4.png"
aws stepfunctions start-execution --state-machine-arn "arn:aws:states:$LAB_REGION:$ACCOUNT:stateMachine:$SEAT-day2-pipeline" --input "{\"key\": \"$SEAT/broken/cells4.png\"}"
```
Open the run in the console. Did it follow your path? Pillow should raise an error when it reads the pixels. If the run is green and `cells4` has a normal count, something in your code hid that error: let it happen (or return a flag, if that is your card 4 choice), then deploy and try again.

If your path ends the run as failed, `./check.sh chain` now shows `❌ The last pipeline run is FAILED`. That is expected. Start a run on a good file to make it green again.
