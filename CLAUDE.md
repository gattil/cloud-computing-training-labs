# FHNW cloud computing labs (public)

Public lab material for the FHNW cloud course. Students read it on GitHub and run it in **AWS CloudShell**, signed in through the course portal as a **seat** (`student-s01..s25`) in a shared AWS demo account. The portal, seat roles and cleanup live in the private repo `../onboarding` (see its `CLAUDE.md`).

## Layout

- `Day 1/seat.sh`: sourced by every deploy script. Works out the seat from `aws sts get-caller-identity` (`assumed-role/student-sNN/...`) and exports `SEAT`, `ACCOUNT`, `LAB_REGION=eu-west-1`, `SAM_BUCKET`. Test: `cd "Day 1" && bash test_seat.sh`.
- `Day 1/Lab 1 - AWS Lambda functions/`: FASTA validator on Lambda, deployed with SAM as stack `$SEAT-lab1` using role `seats/$SEAT-lambda-exec`.
- `Day 1/Lab 2 - Containerized web service/`: Flask app in a container on Lambda (Lambda Web Adapter, public function URL), image pushed to ECR repo `$SEAT-lab2`, stack `$SEAT-lab2`. ECS is an instructor demo only.
- `Day 2/`: Google Colab notebooks; students use their own Google account. No AWS.
- `material/` (ignored): private slides and assets. Never commit it.

## Rules

- **Everything a student creates must be named `$SEAT-...`** (`s07-...`). The seat policy only allows seat-prefixed resources, and the nightly cleanup only deletes those. A new lab resource type needs a matching change in `../onboarding/infrastructure/terraform/seats_policy.tf` (and the cleanup, if it is not in a stack).
- Region `eu-west-1` only; no new VPCs, internet gateways or IAM changes from students (blocked by policy).
- Sessions last 1 hour; READMEs tell students to reopen the workspace from the portal. Keep that wording consistent.
- Write for beginners: plain language, every command copy-pasteable in CloudShell, expected output shown.
- This repo is public: no account secrets, no class codes, no solutions to the open-ended labs.
- Commit or push only when asked. `day1.zip` and `material/` stay out of Git.
