# FHNW cloud computing labs (public)

Public lab material for the FHNW cloud course. Students read it on GitHub and run it in **AWS CloudShell**, signed in through the course portal as a **seat** (`student-s01..s25`) in a shared AWS demo account. The portal, seat roles and cleanup live in the private repo `../onboarding` (see its `CLAUDE.md`).

## Layout

- `Day 1/seat.sh`: sourced by every deploy script. Works out the seat from `aws sts get-caller-identity` (`assumed-role/student-sNN/...`) and exports `SEAT`, `SESSION`, `ACCOUNT`, `LAB_REGION=eu-west-1`, `SAM_BUCKET`, `DATA_BUCKET`. Test: `cd "Day 1" && bash test_seat.sh`.
- `Day 1/Lab 1 - AWS Lambda functions/`: FASTA validator on Lambda, deployed with SAM as stack `$SEAT-lab1` using role `seats/$SEAT-lambda-exec`.
- `Day 1/Lab 2 - Containerized web service/`: Flask app in a container on Lambda (Lambda Web Adapter, public function URL), image pushed to ECR repo `$SEAT-lab2`, stack `$SEAT-lab2`. ECS is an instructor demo only.
- `Day 1/Lab 3 - Web function/`: Node.js web page on a Lambda **Web Function** that sends each FASTA sequence to the Lab 1 function; SAM stack `$SEAT-lab3`, function `$SEAT-fasta-check`, role `seats/$SEAT-lambda-exec`, code in `$SAM_BUCKET/$SEAT/lab3/`. Needs Lab 1 deployed. Tests: `npm test` (Node 26).
- `Day 2/`: guided team project (a team shares one seat). `README.md` is the overview; `scenarios/<qc|microscopy|tracker>/` hold a README with milestones, decision cards, chatbot questions and hint ladders, plus the starter code. `./setup.sh <scenario>` runs once per team and creates stack `$SEAT-day2` with an empty zip function (`app/handler.py`), table and workflow; it never updates an existing stack, because students then edit all three **in the AWS console**. `./layer.sh` (microscopy) publishes layer `$SEAT-day2-libs`; `./container.sh <scenario>` (stretch goal) builds `app/` into a second function, stack `$SEAT-day2-container`. `./check.sh <store|process|record|chain|fanout>` checks each milestone by resource name. Scenario READMEs share one block layout (🖱️ Do this, 📋 Paste this, 👀 You should see, 🤔 Decide, 💬 Ask a chatbot, ✅ Check): keep the three in step. Tests: `bash "Day 2/lib/test_guard.sh"`, `bash "Day 2/lib/test_check.sh"`. The old Colab notebooks are in `Day 2/archive/colab/`.
- `material/` (ignored): private slides and assets. Never commit it.

## Rules

- **Everything a student creates must be named `$SEAT-...`** (`s07-...`). The seat policy only allows seat-prefixed resources, and the nightly cleanup only deletes those. A new lab resource type needs a matching change in `../onboarding/infrastructure/terraform/seats_policy.tf` (and the cleanup, if it is not in a stack).
- Region `eu-west-1` only; no new VPCs, internet gateways or IAM changes from students (blocked by policy).
- Sessions last 1 hour; READMEs tell students to reopen the workspace from the portal. Keep that wording consistent.
- Write for beginners: plain language, every command copy-pasteable in CloudShell, expected output shown.
- This repo is public: no account secrets, no class codes, no solutions to the open-ended labs.
- Commit or push only when asked. `day1.zip` and `material/` stay out of Git.
