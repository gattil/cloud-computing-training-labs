# FASTA Validator Lambda Function

## What is this?

This is an **AWS Lambda function**: a piece of code that runs in the cloud. You do not manage any server. It analyzes DNA sequences by counting nucleotides (the building blocks of DNA: A, C, G, T).

## What does it do?

**Input:** A DNA sequence like `"ACGTACGT"`

**Output:**
- Total length of the sequence
- Count of each nucleotide (A, C, G, T)

**Example:**
```
Input:  "ACGTACGT"
Output: Length = 8, A=2, C=2, G=2, T=2
```

---

## Before you start: open your workspace

You do not install anything on your laptop. Everything runs in your browser.

1. Open the **course portal** (the URL is given in class) and sign in.
2. Click **Open AWS workspace**. This opens **AWS CloudShell**: a terminal in your browser. You are already signed in to AWS. Python, git, Docker, the AWS CLI and the SAM CLI are already installed.
3. If you have not done it yet, get the code:
   ```bash
   git clone https://github.com/gattil/Cloud-Computing-Training-Labs.git && cd Cloud-Computing-Training-Labs/"Day 1"
   ```
4. Go into this lab's folder:
   ```bash
   cd "Lab 1 - AWS Lambda functions"
   ```

All the commands below are typed in CloudShell, inside this folder.

---

## How Lambda Functions Read Data (Understanding the Event Object)

### Lambda Function Flow Diagram

```mermaid
flowchart LR
    A[Input JSON] --> B[AWS Lambda]
    B --> C[event object]
    C --> D[lambda_handler]
    D --> E[Process Data]
    E --> F[Return Result]

    style A fill:#e1f5ff
    style B fill:#fff4e1
    style D fill:#f0e1ff
    style F fill:#e1ffe1
```

### What is the Event Object?

When AWS Lambda runs your function, it passes two parameters:
1. **event**: a dictionary (like a box) with all the input data
2. **context**: information about the Lambda run (we don't use it here)

### How Our Function Reads Data

Let's break down this line from `lambda_function.py`:
```python
sequence = event.get('sequence', 'ACGT')
```

**What this does:**
- `event` is a Python dictionary that looks like: `{'sequence': 'ACGTACGT'}`
- `.get('sequence', 'ACGT')` means: "Get the value for the key 'sequence'"
- `'ACGT'` is the **default value**: if 'sequence' is not found, use 'ACGT' instead

### Visual Example

```mermaid
sequenceDiagram
    participant User
    participant Lambda
    participant Code

    User->>Lambda: {"sequence": "ACGTACGT"}
    Lambda->>Code: event = {'sequence': 'ACGTACGT'}
    Code->>Code: sequence = event.get('sequence', 'ACGT')
    Note over Code: sequence = "ACGTACGT"
    Code->>Code: Count nucleotides
    Note over Code: A=2, C=2, G=2, T=2
    Code->>Lambda: Return result
    Lambda->>User: {"statusCode": 200, "body": {...}}
```

**Step 1: AWS receives a request**
```json
{
  "sequence": "ACGTACGT"
}
```

**Step 2: Lambda turns it into a Python dictionary and passes it as `event`**
```python
event = {'sequence': 'ACGTACGT'}
```

**Step 3: Your code extracts the data**
```python
sequence = event.get('sequence', 'ACGT')
# sequence now contains: "ACGTACGT"
```

**Step 4: Your code processes it**
```python
len(sequence)           # Returns: 8
sequence.count('A')     # Returns: 2
```

### Why Use .get() Instead of Direct Access?

```mermaid
flowchart TD
    A[Event Received] --> B{Does sequence<br/>exist in event?}

    B -->|Yes| C[Use provided value]
    B -->|No with .get| D[Use default ACGT]
    B -->|No with brackets| E[CRASH KeyError]

    C --> F[Function runs successfully]
    D --> F
    E --> G[Function fails]

    style C fill:#e1ffe1
    style D fill:#e1ffe1
    style E fill:#ffe1e1
    style F fill:#e1ffe1
    style G fill:#ffe1e1
```

**Option 1: Using .get() (Safer - What we use)**
```python
sequence = event.get('sequence', 'ACGT')
```
- If 'sequence' exists → uses that value
- If 'sequence' is missing → uses default 'ACGT'
- **Never crashes!**

**Option 2: Direct access (Risky)**
```python
sequence = event['sequence']
```
- If 'sequence' exists → works fine
- If 'sequence' is missing → **CRASHES with KeyError!**

### Testing Different Event Structures

You can change `event.json` to test different cases:

**Example 1: Normal input**
```json
{
  "sequence": "ACGTACGT"
}
```
Result: Uses "ACGTACGT"

**Example 2: Empty event (no sequence provided)**
```json
{}
```
Result: Uses default "ACGT"

**Example 3: Multiple fields (only 'sequence' is used)**
```json
{
  "sequence": "AAAA",
  "user": "student123",
  "timestamp": "2024-01-15"
}
```
Result: Uses "AAAA", ignores other fields

### Real-World Event Sources

```mermaid
flowchart TD
    A[Different Event Sources] --> B[API Gateway]
    A --> C[S3 Bucket]
    A --> D[Direct Invoke]
    A --> E[EventBridge]

    B --> F[Lambda Function]
    C --> F
    D --> F
    E --> F

    F --> G[Processes Event]
    G --> H[Returns Result]

    style A fill:#e1f5ff
    style F fill:#fff4e1
    style H fill:#e1ffe1
```

In real projects, the event can come from different AWS services:

**From API Gateway (web request):**
```json
{
  "body": "{\"sequence\": \"ACGT\"}",
  "headers": {...},
  "httpMethod": "POST"
}
```

**From S3 (file upload):**
```json
{
  "Records": [{
    "s3": {
      "bucket": {"name": "my-bucket"},
      "object": {"key": "sequence.txt"}
    }
  }]
}
```

**From our test (direct invoke):**
```json
{
  "sequence": "ACGTACGT"
}
```

Our simple function expects the direct format. You could change it to handle API Gateway or S3 events!

---

## How to Test (2 Methods)

```mermaid
flowchart LR
    A[Testing Methods] --> B[pytest<br/>Easiest]
    A --> D[AWS SAM CLI<br/>Most Realistic]

    B --> E[Run automated tests]
    D --> G[Simulate AWS environment]

    style B fill:#e1ffe1
    style D fill:#fff4e1
```

### Method 1: Using pytest (Easiest for Beginners)

**What is pytest?** A testing tool. It runs your tests and tells you if they pass or fail.

#### Step 1: Install pytest
In CloudShell, run:
```bash
pip install -r requirements.txt
```

#### Step 2: Understand the test file
The file `test_lambda_function.py` contains two tests:

1. **test_lambda_handler()**: tests with a specific DNA sequence
2. **test_default_sequence()**: tests what happens when no sequence is given

#### Step 3: Run the tests
```bash
pytest test_lambda_function.py -v
```

**What the `-v` flag does:** Shows verbose (detailed) output

**Expected output:**
```
test_lambda_function.py::test_lambda_handler PASSED
test_lambda_function.py::test_default_sequence PASSED
```

✅ **PASSED** = Your function works correctly!
❌ **FAILED** = Something is broken (the error message tells you what)

---

### Method 2: Using AWS SAM CLI (Optional, Most Realistic Local Test)

**What is SAM CLI?** The AWS Serverless Application Model CLI. It runs your function in a copy of the real AWS Lambda environment. It is already installed in CloudShell.

**Why use this?** It tests your function the way it runs in AWS, but still without deploying anything.

The file `template.yaml` tells SAM how to run your function (which file, which Python version). The file `event.json` contains the test input. Run:
```bash
sam local invoke -e event.json
```

**What happens:**
1. SAM creates a Docker container (a mini virtual computer)
2. Runs your Lambda function inside it
3. Shows you the result

The first run takes a minute, because SAM downloads the Lambda image.

**Expected output (at the end):**
```json
{"statusCode": 200, "body": {"sequence_length": 8, "nucleotide_counts": {"A": 2, "C": 2, "G": 2, "T": 2}}}
```

> **Working in an IDE on your own laptop?** PyCharm and VS Code can run `test_lambda_function.py` too: right-click the file and choose "Run pytest". This is optional. In class we use CloudShell.

---

## Testing with Different DNA Sequences

### Modify event.json

Open `event.json` and change the sequence. In CloudShell you can use the `nano` editor (`nano event.json`, save with `Ctrl+O`, exit with `Ctrl+X`):

```json
{
  "sequence": "AAATTTGGGCCC"
}
```

Then run `sam local invoke -e event.json` again to see the new result. After you deploy (next section), you can also send the new `event.json` to the cloud.

### Try these examples:

1. **All same nucleotide:** `"AAAA"` → Should count A=4, others=0
2. **Long sequence:** `"ACGTACGTACGTACGT"` → Should count length=16
3. **Empty sequence:** `""` → Should count length=0

---

## Deploy to AWS

Your function works locally. Now let's run it in the real cloud.

### Your seat

In this course, each student is a **seat**, for example `s07`. Everything you deploy gets your seat as a prefix automatically. You never type it. This way nobody overwrites anybody else's work.

### Step 1: Run the deploy script

```bash
./deploy.sh
```

**What `deploy.sh` does, in plain words:**
1. It reads your seat (for example `s07`) from your CloudShell sign-in.
2. It runs `sam deploy`. SAM zips your code and uploads it to AWS.
3. AWS creates a **stack** (a group of cloud resources) named `<seat>-lab1`, for example `s07-lab1`.
4. Inside the stack is your Lambda function, named `<seat>-fasta-validator`, for example `s07-fasta-validator`.
5. The function runs with a **role** that was prepared for you in advance (`<seat>-lambda-exec`). A role says what the function is allowed to do. Yours may only write logs.

```
 CloudShell                         AWS (eu-west-1)
 ┌──────────────┐   sam deploy    ┌───────────────────────────────┐
 │ your code    │ ──────────────▶ │ stack s07-lab1                │
 │ template.yaml│                 │   └─ function                 │
 └──────────────┘                 │      s07-fasta-validator      │
                                  └───────────────────────────────┘
```

It takes about one minute. At the end it prints a command, like this (with your seat):

```
Deployed. Call your function in the cloud with:

  aws lambda invoke --region eu-west-1 --function-name s07-fasta-validator \
    --cli-binary-format raw-in-base64-out --payload file://event.json out.json && cat out.json
```

### Step 2: Call your function in the cloud

Copy the command that **your** `deploy.sh` printed and run it. It sends `event.json` to your function. The answer is saved in `out.json` and then shown.

**Expected output:**
```json
{"statusCode": 200, "body": {"sequence_length": 8, "nucleotide_counts": {"A": 2, "C": 2, "G": 2, "T": 2}}}
```

(Before it, the AWS CLI also prints a short block with `"StatusCode": 200`. That means the call itself worked.)

Change `event.json` and run the command again. Your function in the cloud answers with the new counts.

---

## If you have time: explore the console

The AWS console is the AWS website. It shows the same things you just created.

1. In the course portal, click **Open AWS console**.
2. Search for **Lambda** and open it. Check that the region (top right) is **Ireland (eu-west-1)**.
3. Click your function, for example `s07-fasta-validator`. You see other students' functions too. You can only change your own.
4. Look around:
   - **Code** tab: your `lambda_function.py`, as it runs in the cloud.
   - **Test** tab: paste `{"sequence": "ACGTACGT"}` as the event and click **Test**.
   - **Monitor** tab: how often your function ran. Click **View CloudWatch logs** to see the log of each run.
   - **Configuration > Permissions**: the role your function runs as (`<seat>-lambda-exec`).

---

## Common Issues & Solutions

### "You are not signed in as a student seat"
**Solution:** You are not in the course workspace. Open the course portal and click **Open AWS workspace**, then run the command there.

### "AccessDenied" or "not authorized"
**Solution:** You can only change things that start with your seat (for example `s07-...`). Access denied on anything else is expected. If it happens on your own resources, ask the teacher.

### My session expired
**Solution:** For security, sessions last 1 hour. Click **Open AWS workspace** in the portal again. Your files in CloudShell are kept. If a deploy was running when it expired, run `./deploy.sh` again.

### "Permission denied" when running `./deploy.sh`
**Solution:** Run it with `bash deploy.sh` instead.

### "pytest: command not found"
**Solution:** Run `pip install -r requirements.txt` first. If it still fails, try `python3 -m pytest test_lambda_function.py -v`.

### "ModuleNotFoundError: No module named 'lambda_function'"
**Solution:** Make sure you are in the `Lab 1 - AWS Lambda functions` folder. Type `pwd` to check where you are.

### "Already signed in to another AWS account"
**Solution:** If your browser is already signed in to another AWS account, open the portal in a private (incognito) window.

---

## What's Next?

Once your function runs in the cloud, you can:
1. **Add more features**: check that sequences only contain A, C, G, T
2. **Handle errors**: what if someone sends invalid data?
3. **Run `./deploy.sh` again**: after a code change, the cloud version updates
4. **Go to Lab 2**: run a whole web service, with a public URL, on Lambda

---

## Glossary

- **Lambda function:** Code that runs in the cloud without managing servers
- **Event:** The input data sent to your Lambda function (JSON format)
- **Handler:** The main function that Lambda calls (lambda_handler in our case)
- **Assert:** A test statement that checks if something is true
- **pytest:** A Python testing framework
- **SAM:** AWS tool for building, testing and deploying serverless applications
- **CloudShell:** A terminal in your browser, already signed in to AWS
- **Seat:** Your personal student id in the course (for example `s07`)
- **Stack:** A group of cloud resources created together from a template
- **Role:** The identity your function runs as. It decides what the function may do.
