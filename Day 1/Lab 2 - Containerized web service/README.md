# FASTA Validator Web Service

## What is this?

This is a **web service**: a program you call over the internet with web (HTTP) requests. In Lab 1 you wrote a single function. Here you write a small web application, pack it in a **container**, and run it on AWS Lambda with a public URL.

**Key difference from Lab 1:**
- **Lab 1:** a Lambda function. AWS calls your `lambda_handler` with an event. You return a value.
- **Lab 2:** a web service in a container. Anyone with the URL sends an HTTP request. Your Flask app sends back an HTTP response.

Both run on AWS Lambda in this course. Both start when a request comes in and stop when it is quiet.

## What does it do?

**Same job as Lab 1, but reachable on the web:**

**Input:** Send a web request with a DNA sequence like `"ACGTACGT"`

**Output:**
- Total length of the sequence
- The sequence itself
- Count of each nucleotide (A, C, G, T)

**Example:**
```
Input:  POST request with {"sequence": "ACGTACGT"}
Output: {"nucleotide_counts":{"A":2,"C":2,"G":2,"T":2},"sequence":"ACGTACGT","sequence_length":8}
```

---

## Before you start: open your workspace

You do not install anything on your laptop.

1. Open the **course portal** (the URL is given in class) and click **Open AWS workspace**. This opens **AWS CloudShell**, a terminal in your browser. Python, git, Docker, the AWS CLI and the SAM CLI are already installed.
2. If you have not done it in Lab 1, get the code:
   ```bash
   git clone https://github.com/gattil/Cloud-Computing-Training-Labs.git && cd Cloud-Computing-Training-Labs/"Day 1"
   ```
3. Go into this lab's folder (from the `Day 1` folder):
   ```bash
   cd "Lab 2 - Containerized web service"
   ```

---

## Understanding Web Services vs Functions

```mermaid
flowchart TD
    A[User Request] --> B{Service Type}

    B -->|Lab 1: Function| C[AWS calls lambda_handler]
    C --> D[event in]
    D --> E[return value out]

    B -->|Lab 2: Web Service| G[HTTP request to a URL]
    G --> H[Flask picks the route]
    H --> I[HTTP response out]

    style C fill:#fff4e1
    style E fill:#fff4e1
    style G fill:#e1f5ff
    style I fill:#e1f5ff
```

**Function (Lab 1):**
- One handler, one job
- You give AWS a Python file
- Like a specialist you phone: one question, one answer

**Web service (Lab 2):**
- Can have many routes (addresses), like `/validate`, `/health`, ...
- You give AWS a container image with the whole app inside
- Like a small shop with several counters: each counter (route) does one thing
- The same container also runs on your laptop, on a server, or on another cloud

---

## How Web Services Work (Understanding Flask)

### What is Flask?

**Flask** is a Python framework that makes it easy to create web services. Think of it as a helpful assistant that:
- Listens for web requests
- Calls your code to process them
- Sends back responses

### Web Service Flow Diagram

```mermaid
sequenceDiagram
    participant User
    participant Internet
    participant Flask
    participant Code

    User->>Internet: POST /validate {"sequence": "ACGT"}
    Internet->>Flask: HTTP Request
    Flask->>Code: validate() function
    Code->>Code: Count nucleotides
    Code->>Flask: Return result
    Flask->>Internet: HTTP Response (JSON)
    Internet->>User: {"sequence_length": 4, ...}
```

### Understanding the Code Structure

Let's break down `main.py`:

```python
from flask import Flask, request, jsonify

app = Flask(__name__)
```
**What this does:**
- Import Flask tools
- Create a Flask application called `app`

```python
@app.route('/validate', methods=['POST'])
def validate():
```
**What this does:**
- `@app.route('/validate', methods=['POST'])` tells Flask: "When someone sends a POST request to `/validate`, run the `validate()` function"
- This is called a **route**: like a street address for your function

```python
data = request.get_json()
sequence = data.get('sequence', 'ACGT')
```
**What this does:**
- `request.get_json()` gets the JSON data from the web request
- `data.get('sequence', 'ACGT')` extracts the sequence (same logic as Lab 1!)

```python
return jsonify(result)
```
**What this does:**
- Converts the Python dictionary to JSON format
- Sends it back as a web response

### HTTP Methods Explained

```mermaid
flowchart LR
    A[HTTP Methods] --> B[GET<br/>Read data]
    A --> C[POST<br/>Send data]
    A --> D[PUT<br/>Update data]
    A --> E[DELETE<br/>Remove data]

    B --> F[Like asking a question]
    C --> G[Like sending a letter]

    style C fill:#e1ffe1
    style G fill:#e1ffe1
```

**Our service uses POST because:**
- We send data (the DNA sequence) to the server
- GET requests don't have a body for data
- POST is the standard for sending information

---

## What is Docker? (Understanding Containers)

### The Problem Docker Solves

```mermaid
flowchart TD
    A[Your Computer] --> B[Python 3.12<br/>Flask 2.3.3<br/>Works perfectly!]

    C[Server Computer] --> D[Python 3.8<br/>Flask 1.0<br/>Doesn't work!]

    E[Docker Container] --> F[Includes everything:<br/>Python 3.12<br/>Flask 2.3.3<br/>Your code<br/>Works everywhere!]

    style B fill:#e1ffe1
    style D fill:#ffe1e1
    style F fill:#e1ffe1
```

**Without Docker:** "It works on my machine!" 😞
**With Docker:** "It works everywhere!" 😊

### What is a Container?

Think of a Docker container like a **shipping container**:
- Contains everything needed (your code + Python + libraries)
- Can be moved anywhere (your computer, AWS, Google Cloud, ...)
- Always works the same way

A **container image** is the packed container, ready to ship. An **image registry** is a warehouse for images. On AWS the registry is called **ECR** (Elastic Container Registry).

### Understanding the Dockerfile

The `Dockerfile` is like a recipe for creating your container:

```dockerfile
FROM public.ecr.aws/docker/library/python:3.12-slim
```
**What this does:** Start with a basic Linux computer that has Python 3.12 installed

```dockerfile
COPY --from=public.ecr.aws/awsguru/aws-lambda-adapter:0.9.1 /lambda-adapter /opt/extensions/lambda-adapter
```
**What this does:** Adds the **AWS Lambda Web Adapter**. Lambda normally calls a handler function with an event; the adapter turns each event into a normal HTTP request and passes it to Flask on port 8080. Nothing else in the container changes, so the same image still runs anywhere Docker runs.

```dockerfile
WORKDIR /app
```
**What this does:** Create a folder called `/app` and work inside it

```dockerfile
COPY requirements.txt .
RUN pip install -r requirements.txt
```
**What this does:**
- Copy the list of needed libraries
- Install them (Flask and gunicorn)

```dockerfile
COPY main.py .
```
**What this does:** Copy your Python code into the container

```dockerfile
CMD exec gunicorn --bind :8080 --workers 1 --threads 2 main:app
```
**What this does:** Start the web service using gunicorn (a production web server)

### Why Gunicorn Instead of Flask Directly?

```mermaid
flowchart LR
    A[Development] --> B[Flask built-in server<br/>Good for testing]
    C[Production] --> D[Gunicorn<br/>Handles many users<br/>More reliable]

    style B fill:#fff4e1
    style D fill:#e1ffe1
```

**Flask's built-in server:** Like a bicycle, fine for one person
**Gunicorn:** Like a bus, can handle many people at once

---

## How to Test and Deploy (3 Methods)

```mermaid
flowchart LR
    A[Methods] --> B[Local Testing<br/>Easiest]
    A --> C[Docker Testing<br/>Optional]
    A --> D[Deploy to AWS<br/>Public URL]

    B --> E[Run Flask in CloudShell]
    C --> F[Run the container in CloudShell]
    D --> G[Run on AWS Lambda]

    style B fill:#e1ffe1
    style C fill:#e1f5ff
    style D fill:#fff4e1
```

### Method 1: Local Testing (Easiest for Beginners)

**What this does:** Runs the web service directly in CloudShell

#### Step 1: Install dependencies and start the service
```bash
pip install -r requirements.txt && python main.py
```

**What you should see:**
```
* Running on all addresses (0.0.0.0)
* Running on http://127.0.0.1:8080
```

The service now waits for requests. Leave this tab open.

#### Step 2: Test with curl (in a second CloudShell tab)
Open a second tab: **Actions > New tab**. In the new tab run:
```bash
curl -X POST localhost:8080/validate -H "Content-Type: application/json" -d '{"sequence": "ACGTACGT"}'
```

**Expected response:**
```json
{"nucleotide_counts":{"A":2,"C":2,"G":2,"T":2},"sequence":"ACGTACGT","sequence_length":8}
```

#### Step 3: Stop the service
Go back to the first tab and press `Ctrl+C`.

---

### Method 2: Docker Testing (Optional)

**What this does:** Runs your service inside its container, the same way it will run in the cloud. Docker is already installed in CloudShell.

#### Step 1: Build the container image
```bash
docker build -t fasta-service .
```

**What this does:** Creates a container image called `fasta-service` from your Dockerfile

#### Step 2: Run the container
```bash
docker run -p 8080:8080 fasta-service
```

**What this does:**
- Starts your container
- `-p 8080:8080` means "connect container port 8080 to CloudShell port 8080"

#### Step 3: Test (same as Method 1)
In your second tab:
```bash
curl -X POST localhost:8080/validate -H "Content-Type: application/json" -d '{"sequence": "ACGTACGT"}'
```

#### Step 4: Stop the container
Press `Ctrl+C` in the first tab.

---

### Method 3: Deploy to AWS

**What this does:** Puts your container on AWS Lambda, with a public URL.

Stop any local service first (`Ctrl+C`). Then run:

```bash
./deploy.sh
```

**What `deploy.sh` does, in plain words:**
1. It reads your **seat** (for example `s07`) from your CloudShell sign-in. Everything gets your seat as a prefix. You never type it.
2. It **builds** the container image from the Dockerfile.
3. It **pushes** (uploads) the image to your private image registry in ECR, named `<seat>-lab2`.
4. It runs `sam deploy`. AWS creates a stack `<seat>-lab2` with a Lambda function `<seat>-fasta-service` that runs your image, plus a **public URL** for it.
5. It prints the URL and a ready-to-use curl command.

```
 CloudShell               ECR (registry)          AWS Lambda
 ┌────────────┐  push   ┌──────────────┐  run   ┌─────────────────────┐
 │ docker     │ ──────▶ │ s07-lab2     │ ─────▶ │ s07-fasta-service   │
 │ build      │         │ image        │        │ + public URL        │
 └────────────┘         └──────────────┘        └─────────────────────┘
```

The first run takes a few minutes. At the end you see something like this (your URL is different):

```
Deployed. Your service is live at:

  https://abc123xyz.lambda-url.eu-west-1.on.aws/

Try it from anywhere:

  curl -X POST https://abc123xyz.lambda-url.eu-west-1.on.aws/validate \
    -H "Content-Type: application/json" \
    -d '{"sequence": "ACGTACGT"}'
```

Copy the curl command that **your** `deploy.sh` printed and run it.

**Expected response:**
```json
{"nucleotide_counts":{"A":2,"C":2,"G":2,"T":2},"sequence":"ACGTACGT","sequence_length":8}
```

The first call can take a second or two: Lambda has to start your container (a "cold start"). The next calls are faster.

> **Your URL is public.** Anyone who has it can call your service. Do not put secrets in it. All lab services are deleted the same evening.

#### Exercise: change the code, see it live

1. Open `main.py` (for example with `nano main.py`).
2. Change something small. For example, add `'message': 'Hello from s07',` inside the `result` dictionary.
3. Run `./deploy.sh` again. It builds and pushes a new image and updates your function.
4. Run the curl command again. You see your change, live on the internet.

---

## Testing with Different Tools

### Using Postman (Optional, Visual Testing)

**What is Postman?** A visual tool for testing web services. It runs on your own laptop, so it can reach your public URL (not `localhost` inside CloudShell).

1. **Download Postman** from https://postman.com
2. **Create a new request:**
   - Method: POST
   - URL: your public URL followed by `validate` (for example `https://abc123xyz.lambda-url.eu-west-1.on.aws/validate`)
   - Headers: `Content-Type: application/json`
   - Body (raw JSON):
     ```json
     {
       "sequence": "ACGTACGT"
     }
     ```
3. **Click Send**
4. **See the response** in the bottom panel

### Using a Web Browser

Browsers make GET requests, but our service uses POST. If you open the URL in a browser you get a "Not Found" or "Method Not Allowed" page. That is fine: it shows the service is alive.

---

## Comparing Lab 1 vs Lab 2

| Aspect | Lab 1: Function | Lab 2: Containerized web service |
|--------|-----------------|----------------------------------|
| **What you give AWS** | A Python file (zipped) | A container image |
| **Input** | Event object | HTTP request |
| **Output** | Return value | HTTP response |
| **Entry points** | One handler | Many routes possible |
| **How you call it** | `aws lambda invoke` (needs AWS sign-in) | curl or a browser, with the public URL |
| **Runs where** | AWS Lambda | AWS Lambda here; the same image runs anywhere Docker runs |
| **Scaling** | Automatic | Automatic |
| **Cost** | Per request | Per request |

### When to Use Each?

**Use a function (Lab 1) when:**
- Simple, single-purpose tasks
- Triggered by events (file uploads, database changes)
- You only write a few lines of code

**Use a containerized web service (Lab 2) when:**
- Web APIs with several endpoints
- You already have a web application
- You need special libraries or tools inside the container
- You want to move the same app between clouds

### Other ways to run containers

Lambda is one way to run a container. There are others:
- **Google Cloud Run**: the same idea on Google Cloud. You give it a container, it gives you a URL and scales it for you.
- **Amazon ECS**: runs containers on AWS for a long time, for example a service that must always be on or jobs longer than Lambda's 15-minute limit.

---

## Common Issues and Solutions

### Issue 1: "Address already in use" (port 8080)
**Problem:** Another copy of the service (Flask or Docker) is still running.
**Solution:** Go to the tab where it runs and press `Ctrl+C`. If you can't find it, close the extra CloudShell tabs and open a new one.

### Issue 2: "Module not found"
**Problem:** Flask is not installed.
**Solution:**
```bash
pip install -r requirements.txt
```

### Issue 3: curl says "Connection refused"
**Problem:** The local service is not running.
**Solution:** Start it in the first tab (`python main.py`) and run curl in the second tab.

### Issue 4: "You are not signed in as a student seat"
**Problem:** You are not in the course workspace.
**Solution:** Open the course portal, click **Open AWS workspace**, and run `./deploy.sh` there.

### Issue 5: "AccessDenied" or "not authorized"
**Problem:** You can only change things that start with your seat (for example `s07-...`).
**Solution:** Access denied on anything else is expected. If it happens on your own resources, ask the teacher.

### Issue 6: My session expired
**Problem:** For security, sessions last 1 hour. The page then says you are signed out, or commands fail with an "expired token" error.
**Solution:** Click **Open AWS workspace** in the portal again. Your files in CloudShell are kept. If a deploy was running when it expired, run `./deploy.sh` again.

### Issue 7: "Permission denied" when running `./deploy.sh`
**Solution:** Run it with `bash deploy.sh` instead.

### Issue 8: Already signed in to another AWS account
**Solution:** Open the portal in a private (incognito) browser window.

---

## Next Steps

After completing this lab, you understand:
- ✅ Web services vs functions
- ✅ Flask framework basics
- ✅ Docker containers and image registries
- ✅ Running a container on AWS Lambda with a public URL
- ✅ HTTP requests and responses

**Try these experiments:**
1. Add a new endpoint (e.g., `/health` that returns "OK"), deploy, and call it
2. Change the response format
3. Add input validation (only A, C, G, T allowed)
