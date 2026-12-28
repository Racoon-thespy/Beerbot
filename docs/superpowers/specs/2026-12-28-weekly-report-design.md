# Weekly report: design

Approved by the owner on 28 December 2026.

## Why

Finished tasks leave Today and there is no way to look back. The owner wants to see how the week went, and to paste a clean list into Slack or a standup.

## What it does

- **Thursday, 9 pm:** he comes out for 15 seconds with one line. Clicking him opens the report. If the Mac is asleep, he does it the next time it is awake between 9 am and 10 pm. Once per report, and not at all for a week with nothing in it.
- **Days covered:** last Friday to Thursday. The barrel still runs from Monday to Sunday, so the two do not match, and the report does not show the barrel.
- **On the report:** finished out of total, best day, still open, dropped, beer spilled, tasks that keep getting moved, and his verdict. It uses the paper of the bar tab.
- **Past weeks:** a Report link on the Week tab opens the week so far. Arrows go back and forward.
- **Copy for work:** finished tasks by day, then what is still open. No jokes, no beer and no personal tasks.
- **Personal tasks:** `#me` anywhere in quick add marks a task as personal. The box shows a Personal label and the word is left out of the name. Right-clicking a task switches it on or off. Personal tasks count in the owner's own report.

## What the numbers mean

- **Finished:** every tick made on one of the 7 days. A daily task ticked 5 times counts 5 times.
- **Still open:** what was open in Today at the end of Thursday, plus daily copies missed on the days before.
- **Total:** finished plus still open. Dropped tasks are not in it.
- **Best day:** the day with the most ticks. The earliest one wins a tie. Left out if nothing was finished.
- **Beer spilled:** how many times a task spilled beer.
- **Keeps getting moved:** up to 3 tasks moved at least twice, most moved first.

## Approaches

1. **Save each report when its week is over (chosen).** Old reports never change, even if a task is moved or dropped later. The current week is worked out live, so ticks after 9 pm on Thursday still count.
2. **Work every report out each time.** Slightly simpler, but Beerbot keeps only the latest date of a moved task, so moving one would rewrite old reports.

## Not included

Charts, streaks, monthly reports, sending to Slack, sync.

## Limits

- If Beerbot was not running when a week ended, that report is saved the next time it runs. A task moved in between shows its new date.
- Nothing leaves the Mac until the owner clicks Copy for work and pastes it.
