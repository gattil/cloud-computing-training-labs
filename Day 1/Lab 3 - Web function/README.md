# Lab 3: a Web Page for Your Lab 1 Function

## What is this?

This is a **web application** that runs on a new kind of AWS Lambda: a **Lambda Web Function**. It shows a web page where you drop one or more FASTA files. For every file you see its content and, next to it, whether all its sequences are valid DNA.

The page does not check the DNA itself. It sends every sequence to the **Lab 1 function** you wrote on Day 1, exactly as it is, and shows the answer.

**Key difference from Lab 1 and Lab 2:**
- **Lab 1:** a Lambda function. AWS calls your `lambda_handler` with an event. You return a value.
- **Lab 2:** a web service in a container. The **Lambda Web Adapter** turns Lambda's events into HTTP requests for Flask.
- **Lab 3:** a **Web Function**. Lambda runs an ordinary web server and gives it a URL. No handler, no adapter.

> Lab 3 builds on Lab 1: the page calls the function you deployed there.

## What does it do?

**Input:** one or more FASTA files, dropped on the page

**Output, for each file:**
- The content, with the correct text encoding (for example `Zürich` in a file saved on an old Windows PC)
- Letters that are not A, C, G or T, highlighted in red
- On the side: **Passed** or **Failed**, and for each sequence its length and GC content, or the reason it failed

**Example:**
```
File:    mixed.fasta (3 sequences)
Result:  Failed. 1 of 3 sequences failed.
         sample_B contaminated read: 7 characters are not A, C, G or T
```

---

## Before you start: open your workspace

> **Deploy Lab 1 first.** This lab calls your Lab 1 function, so it must exist in AWS before you start. Lab services are deleted every evening: if you deployed Lab 1 on an earlier day, go to the Lab 1 folder and run `./deploy.sh` again today.

1. Open the **course portal** and click **Open AWS workspace**. This opens **AWS CloudShell**. The AWS CLI is already installed.
2. Check the Node.js version. The app uses **Node.js 26**, the version AWS Lambda runs it on:
   ```bash
   node --version
   ```
   **Expected:** `v26.` followed by more numbers. If you see a lower number, run Methods 1 and 2 on your own laptop with [Node.js 26](https://nodejs.org) instead.
3. If you have not done it yet, get the code:
   ```bash
   git clone https://github.com/gattil/cloud-computing-training-labs.git && cd cloud-computing-training-labs
   ```
4. Go into the Lab 3 folder (from the `cloud-computing-training-labs` folder):
   ```bash
   cd "Day 1/Lab 3 - Web function"
   ```

---

## How the Pieces Fit Together

![Lab 3 architecture: your browser calls the Web Function s07-fasta-check over HTTPS; it invokes your Lab 1 function s07-fasta-validator once per sequence; both write logs to CloudWatch; the Web Function runs as the IAM role s07-lambda-exec; ./deploy.sh uploads the code to S3 and CloudFormation stack s07-lab3 creates the Web Function.](../img/lab3-architecture.png)

**Solid arrows** are what happens when you use the page. **Dashed arrows** are set up once, by `./deploy.sh`, or run in the background (logs). The source is [`lab3-architecture.drawio`](../img/lab3-architecture.drawio): open it at [app.diagrams.net](https://app.diagrams.net) to change it.

What happens inside one request, step by step:

```mermaid
sequenceDiagram
    participant Browser
    participant Web as Web Function (Node.js)
    participant Lab1 as Lab 1 function (Python)

    Browser->>Browser: Read the file, find its encoding, show it
    Browser->>Web: POST /api/validate {"text": "..."}
    loop once per sequence
        Web->>Lab1: invoke {"sequence": "ACGT..."}
        Lab1->>Web: {"sequence_length": 4, "nucleotide_counts": {...}}
    end
    Web->>Browser: {"valid": true, "records": [...]}
```

**Two kinds of Lambda working together:**

| | Event Function (Lab 1) | Web Function (Lab 3) |
|---|---|---|
| **You write** | a `lambda_handler(event, context)` | an ordinary web server |
| **Called by** | AWS: an invoke, a file upload, a workflow | a browser, over HTTPS |
| **Requests at once, per copy** | one | many |
| **You pay for** | the time it runs | the CPU it actually uses (waiting is free) |
| **Good for** | steps in a pipeline (your Day 2 project) | pages and APIs someone is waiting for |

### Pass or fail?

Your Lab 1 function never says "invalid". It only counts A, C, G and T. The web function compares those counts with the length:

```
ACGTACGT   length 8, A+C+G+T = 8   ->  Passed
ACGTNNRY   length 8, A+C+G+T = 4   ->  Failed: 4 characters are not A, C, G or T
```

---

## Understanding the Code Structure

| File | What it does |
|---|---|
| `index.js` | Starts the web server and connects it to your Lab 1 function |
| `app.js` | The web server: the page, and the route `POST /api/validate` |
| `public/` | The page: `index.html`, `styles.css`, and `main.js` (runs in the browser) |
| `samples/` | Four test files: clean, with bad letters, with a Latin-1 header, and not DNA at all |
| `test/` | Automatic tests. They do not need AWS. |
| `template.yaml` | What AWS creates: the Web Function, its role and its limits |
| `deploy.sh` | Uploads the code and creates the stack `sNN-lab3` |

### `index.js`: start the server

```javascript
const [host, port] = (process.env.AWS_LAMBDA_HTTP_ENDPOINT || '127.0.0.1:3000').split(':');
createApp({ invoke }).listen(Number(port), host, ...);
```
**What this does:**
- Lambda tells the app where to listen in `AWS_LAMBDA_HTTP_ENDPOINT`. On your laptop that variable does not exist, so it uses port 3000.
- `listen(...)` starts the web server. That is all a Web Function needs: there is no handler.

```javascript
new InvokeCommand({ FunctionName: VALIDATOR_FUNCTION, Payload: JSON.stringify({ sequence }) })
```
**What this does:** Calls your Lab 1 function with `{"sequence": "..."}`, the same as `event.json` in Lab 1. If `VALIDATOR_FUNCTION` is not set, the same counting runs locally instead, so you can try the page without AWS.

### `app.js`: the route

```javascript
app.post('/api/validate', async (req, res) => {
  const records = parseFasta(text);
  ...
  const bodies = await Promise.all(batch.map((r) => invoke(r.sequence.toUpperCase())));
```
**What this does:**
- `parseFasta` splits the file into sequences: a `>name` line, then the DNA lines below it.
- `Promise.all` calls Lab 1 for up to 10 sequences at the same time.
- `toUpperCase()`: lowercase `acgt` is valid DNA too, but Lab 1 only counts capitals.

### `public/main.js`: reading the file in the browser

```javascript
if (has(0xef, 0xbb, 0xbf)) return { text: ..., encoding: 'UTF-8 with BOM' };
...
const text = new TextDecoder('utf-8', { fatal: true }).decode(bytes);
```
**What this does:** A file is only bytes. The page looks at those bytes to find out how the text was saved (UTF-8, UTF-16, or Windows-1252 from older programs). It never guesses from the file name. A wrong guess turns `Zürich` into `ZÃ¼rich`.

---

## How to Test and Deploy (3 Methods)

```mermaid
flowchart LR
    A[Methods] --> B[Automatic tests<br/>Easiest]
    A --> C[Run the server<br/>CloudShell or laptop]
    A --> D[Deploy to AWS<br/>Own account]

    style B fill:#e1ffe1
    style C fill:#e1f5ff
    style D fill:#fff4e1
```

### Method 1: Automatic Tests (Easiest for Beginners)

#### Step 1: Install the libraries
```bash
npm ci
```

**What this does:** Installs Express (the web server library), helmet (security settings for web pages) and the AWS SDK, at the exact versions in `package-lock.json`.

#### Step 2: Run the tests
```bash
npm test
```

**Expected output (the end):**
```
ℹ tests 5
ℹ pass 5
ℹ fail 0
```

One test pretends that Lab 1 is down, so you also see an error message with `boom` in it. That is expected.

---

### Method 2: Run the Server

#### Step 1: Start the server
```bash
npm start
```

**What you should see:**
```
Listening on http://127.0.0.1:3000, validator: local stand-in
```

`local stand-in` means: no AWS, the counting runs inside the app. The server now waits for requests. Leave this tab open.

#### Step 2: Test with curl (in a second CloudShell tab)
Open a second tab: **Actions > New tab**. Go to the same folder, then run:
```bash
curl -X POST localhost:3000/api/validate -H "Content-Type: application/json" \
  -d '{"text": ">sample_A\nACGTACGT\n>sample_B\nACGTNNRY\n"}'
```

**Expected response:**
```json
{"valid":false,"records":[{"header":"sample_A","length":8,"counts":{"A":2,"C":2,"G":2,"T":2},"valid":true,"gc":0.5},{"header":"sample_B","length":8,"counts":{"A":1,"C":1,"G":1,"T":1},"valid":false,"reason":"4 characters are not A, C, G or T"}]}
```

#### Step 3: See the page (on your laptop)
CloudShell has no browser, so to see the page, run Steps 1 and 2 on your own laptop (with [Node.js 26](https://nodejs.org)). Open <http://127.0.0.1:3000> and drop the four files from the `samples/` folder:
- `latin1.fasta` shows `Zürich` correctly: the page found **Windows-1252**.
- `mixed.fasta`: the bad letters are highlighted, and the side panel says which sequence failed and why.
- `notes.txt` is not DNA. It fails, and the other files are not affected.

#### Step 4: Stop the server
Go back to the first tab and press `Ctrl+C`.

---

### Method 3: Deploy to AWS

**What this does:** Puts the web page on AWS as a Web Function, with a public HTTPS address, and connects it to your Lab 1 function.

#### Step 1: Deploy
```bash
./deploy.sh
```

**What this does:**
- Checks that your Lab 1 function (`sNN-fasta-validator`) exists. The page cannot work without it.
- `npm ci --omit=dev` installs only what the app needs to run. It is uploaded together with your code.
- `sam deploy` uploads this folder and asks CloudFormation to create stack `sNN-lab3`: the Web Function `sNN-fasta-check`, its first **revision** (one version of the code and settings) and its public address.
- `template.yaml` sets everything else: Node.js 26, the role prepared for your seat, the name of your Lab 1 function, at most 2 copies (`MaxEnvironments`) and 100 requests per second (`RateLimit`), so a flood of requests stays cheap.

**What you should see (the end):**
```
Deployed. Open your page in the browser:

  https://....on.aws
```

The first deploy takes one or two minutes.

#### Step 2: Open the page
Open the address in a browser and drop the four files from `samples/`. You see **Passed** and **Failed**, as on your laptop, but now every sequence was checked by your Lab 1 function.

Why may the page call Lab 1? The role it runs as (`sNN-lambda-exec`, made for your seat in advance) may write logs and call the functions of your own seat, and nothing else. AWS gives every identity only the permissions it needs (**least privilege**).

#### Step 3: See Lab 1 at work
```bash
source ../seat.sh
aws logs tail "/aws/lambda/$SEAT-fasta-validator" --since 5m --region eu-west-1
```

**What you should see:** one `START ... END ... REPORT` block per sequence. Your Day 1 function did the checking.

#### Step 4: Look at it in the console
In the portal, click **Open AWS console**, then go to **Lambda** in region **Europe (Ireland)**. Find `sNN-fasta-check` under **Web functions**: its revisions, its endpoint, and the **Monitor** tab.

Everything you deployed is deleted at 22:00. To deploy again on another day, deploy Lab 1 first, then run `./deploy.sh` here again.

---

## Who Can Open the Page?

A Web Function address has one of two settings (`AuthType` in `template.yaml`):

| Setting | Who gets in | Good for |
|---|---|---|
| `IamAuth` | Only requests signed with AWS credentials | Programs calling other programs |
| `ApplicationManaged` (used here) | Anyone with the address | Web pages |

A browser cannot sign requests with AWS credentials. With `IamAuth` the page would not open for anyone. So the app protects itself:
- Files over 1 MB, and files with more than 100 sequences, are refused.
- At most 100 requests per second and 2 copies (`RateLimit`, `MaxEnvironments` in `template.yaml`).
- File content is shown as plain text, never run as HTML. `helmet` adds the usual browser security settings.
- It is deleted every evening at 22:00.

> **Your address is public.** Anyone who has it can use the page. A real lab tool would add a sign-in, for example with Amazon Cognito.

---

## Comparing Lab 1, Lab 2 and Lab 3

| Aspect | Lab 1: Function | Lab 2: Container | Lab 3: Web Function |
|--------|-----------------|------------------|--------------------|
| **What you give AWS** | A Python file | A container image | A folder with a Node.js app |
| **Input** | Event object | HTTP request | HTTP request |
| **Needs an adapter** | No | Yes (Lambda Web Adapter) | No |
| **Requests at once, per copy** | One | One | Many |
| **How you call it** | `aws lambda invoke` | curl, public URL | Browser, public URL |
| **Languages** | Many | Anything in a container | Node.js (Python in preview) |

### When to Use Each?

**Use a function (Lab 1) when:**
- A step reacts to an event: a file upload, a message, a workflow
- Nobody waits for the answer in a browser

**Use a container (Lab 2) when:**
- You need special tools inside, or a language Web Functions do not support
- The same image must also run elsewhere

**Use a Web Function (Lab 3) when:**
- People open a page or an API and wait for the answer
- The app spends most of its time waiting for other services (here: Lab 1). Waiting is not billed.

---

## Common Issues and Solutions

### Issue 1: "Address already in use" (port 3000)
**Problem:** Another copy of the server is still running.
**Solution:** Go to the tab where it runs and press `Ctrl+C`.

### Issue 2: "Cannot find package 'express'"
**Problem:** The libraries are not installed.
**Solution:**
```bash
npm ci
```

### Issue 3: "Your Lab 1 function ... is not deployed"
**Problem:** The page needs your Lab 1 function, and seats are cleared every evening.
**Solution:** Go to the Lab 1 folder, run `./deploy.sh`, then come back and run `./deploy.sh` here again.

### Issue 4: Every file says "The validator function did not answer"
**Problem:** Your Lab 1 function is missing or failing.
**Solution:** Check that it exists and answers:
```bash
source ../seat.sh
aws lambda get-function --function-name "$SEAT-fasta-validator" --region eu-west-1 --query Configuration.State
```
**Expected:** `"Active"`. If not, deploy Lab 1 again.

### Issue 5: The page shows an error, or does not load at all, after a deploy
**Problem:** The app did not start. A deploy says "done" even when the code fails to start.
**Solution:** Read the web function's logs:
```bash
source ../seat.sh
aws logs tail "/aws/lambda/web/$SEAT-fasta-check" --since 10m --region eu-west-1
```

### Issue 6: `sam deploy` fails with "AccessDenied"
**Problem:** Every name must start with your seat (`s07-...`). `template.yaml` does that for you, unless you changed `FunctionName`.
**Solution:** Undo the change, or ask your instructor.

### Issue 7: My session expired
**Problem:** In class, sessions last 1 hour.
**Solution:** Click **Open AWS workspace** in the portal again. Your files in CloudShell are kept.

---

## Next Steps

After this lab, you understand:
- ✅ The difference between event functions and web functions
- ✅ How one Lambda function calls another one
- ✅ Why text files need the right encoding
- ✅ Least privilege: a role may only do what you allow
- ✅ Why a public address needs its own protection

**Try these experiments:**
1. Add a `/api/health` route that returns `{"status": "ok"}`, and test it with curl
2. Accept `N` (an unknown base) as valid, and decide whether that belongs in the web function or in Lab 1
3. Show the GC content of each file as a bar in the side panel
