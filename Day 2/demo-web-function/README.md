# Demo: a web app for the Lab 1 validator (Lambda Web Functions)

**Instructor demo, about 15 minutes, built live.** Students watch; they do not deploy it. Their seats cannot create Web Functions, and that is intended.

On Day 1 you built a function that counts the letters in one DNA sequence. Here we put a web page in front of it: you drop one or more FASTA files, the page shows each file's content and, next to it, whether every sequence passed.

```
 Browser                       Web Function (new)               Event Function (Lab 1)
 ┌──────────────────┐  HTTPS   ┌───────────────────────┐ invoke ┌────────────────────┐
 │ upload, decode,  │ ───────▶ │ fasta-check-demo      │ ─────▶ │ sNN-fasta-validator│
 │ show the content │ ◀─────── │ Node.js 26 + Express  │ ◀───── │ Lab 1, unchanged   │
 └──────────────────┘   JSON   │ GET /  POST /api/...  │ counts └────────────────────┘
                               └───────────────────────┘
```

## Two kinds of Lambda

| | Event Function (Lab 1) | Web Function (this demo) |
|---|---|---|
| You write | a `lambda_handler(event, context)` | an ordinary web server (`app.listen(...)`) |
| It is called by | AWS: an invoke, an S3 event, a workflow | a browser, over HTTPS, at its own URL |
| One environment handles | one request at a time | many requests at once |
| You pay for | the time it runs | the CPU it actually uses (waiting is free) |
| Good for | steps in a pipeline (your Day 2 project) | pages and APIs that someone is waiting for |

Lab 2 got a web service onto Lambda with an *adapter* (the Lambda Web Adapter). A Web Function needs no adapter: running a web server is what it is for.

## What is in this folder

| File | What it does |
|---|---|
| `index.js` | Start-up. Listens on the address Lambda gives it (`AWS_LAMBDA_HTTP_ENDPOINT`) and calls the Lab 1 function. Without `VALIDATOR_FUNCTION` set, it counts locally instead, so you can run it on a laptop. |
| `app.js` | The route `POST /api/validate`: splits the FASTA into sequences, calls Lab 1 once per sequence, decides pass/fail. |
| `public/` | The page. `main.js` reads each file **in the browser**, works out its text encoding (UTF-8, UTF-16, Windows-1252), shows it, and highlights letters that are not A, C, G or T. |
| `samples/` | Files for the demo: one clean, one with an `N`/`R`/`Y`/`-` read, one with a Latin-1 header, one that is not FASTA at all. |
| `test/` | `npm test`, no AWS needed. |

**Pass or fail?** Lab 1 never says "invalid". It only counts A, C, G and T. The web function compares those counts with the sequence length: if they do not add up, the sequence contains other letters. Lab 1 stays exactly as students wrote it.

## Before class (on class day)

1. **Deploy a Lab 1 function on class day.** Claim a seat in the portal like a student, open its workspace and run Lab 1's `./deploy.sh`. Note the name, for example `s25-fasta-validator`. Do this on class day: the nightly cleanup deletes every `sNN-*` resource, so a validator deployed on an earlier day will be gone.
2. Open a second CloudShell with your **instructor** credentials (admin on the course account). Seats cannot create Web Functions. Run everything below there, and set the validator name once:
   ```bash
   VALIDATOR=s25-fasta-validator     # the name from step 1
   aws lambda get-function --function-name "$VALIDATOR" --region eu-west-1 --query Configuration.State
   ```
   Expected: `"Active"`.
3. Check that the CLI knows Web Functions:
   ```bash
   aws lambda-web help
   ```
   If you see `invalid choice: 'lambda-web'`, the CLI is too old. Update it ([install guide](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)).
4. Do a full dry run of steps 3-5 below an hour before class, and leave it deployed as a fallback in case the live deploy is slow. To deploy live after that, use another `--name`.

## Live

### 1. Run it on your laptop (2 min)

```bash
cd "Day 2/demo-web-function"
npm ci
npm test
npm start          # Listening on http://127.0.0.1:3000, validator: local stand-in
```

Open <http://127.0.0.1:3000> and drop the four files from `samples/`. Point out:
- `latin1.fasta` shows `Zürich` correctly. The page detected **Windows-1252**, not UTF-8.
- `mixed.fasta`: the bad letters are highlighted in the content, and the panel on the side says which sequence failed and why.
- `notes.txt` is not DNA. It fails, and the other files are not affected.

### 2. Show the code (3 min)

- `index.js`: `listen(port, host)` on `AWS_LAMBDA_HTTP_ENDPOINT`. That is all Lambda needs. There is no handler.
- `app.js`, `invoke(...)`: one Lab 1 call per sequence, 10 at a time.
- `public/main.js`, `decode()`: the encoding is read from the bytes, never guessed from the file name.

### 3. Deploy (3 min)

In CloudShell, from this folder:

```bash
npm ci --omit=dev
aws lambda-web deploy --name fasta-check-demo --code . --create \
  --auth-type ApplicationManaged \
  --env VALIDATOR_FUNCTION="$VALIDATOR" --env VALIDATOR_REGION=eu-west-1 --env NODE_ENV=production \
  --max-environments 2 --rate-limit 100 \
  --region eu-west-1 --output json | tee deploy.json
```

Expected: JSON with `endpointUrl` (a hostname), `roleArn`, `bucketName` and `objectKey`. Check which Node.js version it runs:

```bash
aws lambda-web list-web-function-revisions --function-name fasta-check-demo --region eu-west-1 | grep runtime
```

Expected: `"runtime": "nodejs26.x"`. If it shows another version, `deploy` chose its default. Create a new revision on Node 26 from the same uploaded code:

```bash
aws lambda-web create-web-function-revision --function-name fasta-check-demo --region eu-west-1 \
  --build-config "{\"codeConfig\":{\"s3Object\":{\"bucket\":\"$(jq -r .bucketName deploy.json)\",\"key\":\"$(jq -r .objectKey deploy.json)\"}},\"runtimeConfig\":{\"runtime\":\"nodejs26.x\"}}" \
  --service-config "{\"executionRoleArn\":\"$(jq -r .roleArn deploy.json)\",\"environmentVariables\":{\"VALIDATOR_FUNCTION\":\"$VALIDATOR\",\"VALIDATOR_REGION\":\"eu-west-1\",\"NODE_ENV\":\"production\"}}"
```

The endpoint serves the newest revision automatically: `deploy` sets the endpoint to `LatestRevision`.

### 4. Allow it to call Lab 1 (1 min)

`deploy` created a role for the web function, `awscli-lambdaweb-fasta-check-demo`. That role may only write logs. Allow it to invoke exactly one function:

```bash
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
aws iam put-role-policy --role-name awscli-lambdaweb-fasta-check-demo \
  --policy-name invoke-lab1-validator \
  --policy-document "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"lambda:InvokeFunction\",\"Resource\":\"arn:aws:lambda:eu-west-1:$ACCOUNT:function:$VALIDATOR\"}]}"
```

Teaching point: before this step, the page loads but every file shows **"The validator function did not answer"**. That is least privilege in action. It is worth showing once.

### 5. Use it (3 min)

Open `https://<endpointUrl>` on the projector and drop the sample files again. Then show the Lab 1 function's logs: one invocation per sequence.

```bash
aws logs tail "/aws/lambda/$VALIDATOR" --since 5m --region eu-west-1
```

### 6. Clean up (right after class)

The nightly seat cleanup only removes `sNN-*` resources, so this one is yours to delete:

```bash
aws lambda-web delete-web-function --function-name fasta-check-demo --region eu-west-1
aws iam delete-role-policy --role-name awscli-lambdaweb-fasta-check-demo --policy-name invoke-lab1-validator
aws iam list-attached-role-policies --role-name awscli-lambdaweb-fasta-check-demo   # detach each one, then:
aws iam delete-role --role-name awscli-lambdaweb-fasta-check-demo
aws s3 rm "s3://$(jq -r .bucketName deploy.json)/$(jq -r .objectKey deploy.json)"
```

`deploy` also created a code bucket (`awscli-lambdaweb-<account>-eu-west-1-an`). It is shared by every future `deploy` in this account and costs almost nothing once empty. Delete it with `aws s3 rb` only if nothing else uses it.

## Who can open the page?

`--auth-type` has two values:

- **`IamAuth`**: every request must be signed with AWS credentials (SigV4). A browser opening the URL cannot do that, so the page would not load for anyone. This option is for service-to-service calls, or for a CloudFront distribution in front (Origin Access Control). In that set-up the CloudFront URL is public again.
- **`ApplicationManaged`** (used here): anyone with the URL can open it. The app protects itself instead: files over 1 MB and files with more than 100 sequences are refused, the endpoint is capped at 100 requests per second (`--rate-limit 100`) and 2 environments (`--max-environments 2`), and the content is shown with `textContent`, never as HTML. Security headers come from `helmet`. And you delete it after class.

For a real lab tool you would add a sign-in (for example Cognito) in front of `POST /api/validate`.
