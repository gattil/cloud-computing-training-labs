# Pitch: team ______ · scenario ______

One page, about 6 minutes. Fill it in from your decision cards; anyone in the team can present it. Copy this file, or draw it on paper.

## 1. Our pipeline

Start from your scenario's starting diagram (in your scenario README, or page **qc**, **microscopy** or **tracker** of [`architecture.drawio`](architecture.drawio) at [app.diagrams.net](https://app.diagrams.net)). Fill in the yellow cards, draw your failure path in the dashed box, and mark what really runs today and what is only an idea.

![The starting diagram, the same for every scenario](img/architecture-overview.png)

What it does in one sentence: ____________________________________________

## 2. Our four decisions

| # | Question | Our choice | Why |
|---|---|---|---|
| 1 | How do we name samples? | | |
| 2 | How much memory and time for the function? | | |
| 3 | What do we record per sample? | | |
| 4 | What happens when a sample fails? (retry, skip or flag) | | |

## 3. What it costs

| | Value |
|---|---|
| Billed time per sample (from the `REPORT` line, stretch goal 2) | ____ ms at ____ MB |
| Cost per sample (function + workflow + table) | ____ CHF |
| Cost per month at 1,000 samples a day | ____ CHF |
| What we would change to make it cheaper | |

No time for stretch goal 2? Give your best guess and say it is a guess.

## 4. What changes at 100× scale

100,000 samples a day. Answer on the diagram only: draw the new boxes, nothing needs to run.

- **Triggers:** should a new file start the workflow by itself, instead of someone starting it?
- **Queues:** what if 1,000 files arrive in one minute? A queue (for example Amazon SQS) holds the work until there is capacity.
- **ECS:** which step would outgrow Lambda (longer than 15 minutes, more memory, always on) and move to containers on Amazon ECS?
- **Cost:** which line in section 3 grows fastest?

## 5. What we would do next

1. ______________________
2. ______________________
