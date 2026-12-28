# Version 1 checks

Every row of "Version 1 requirements" in the [PRD](PRD.md), checked on the owner's Mac. Started 2026-12-26.

- **Pass**: seen working on the real Mac, or measured there.
- **Tests pass**: the rule is covered by automated tests, but nobody has confirmed it by hand yet.
- **To check**: needs a person, a restart or a certain time of day.

| Area | Check | Result | Evidence |
| --- | --- | --- | --- |
| Window | Comes out in the corner on every desktop and over a full-screen app | To check | Corner and position rules have tests |
| Window | Typing in another app loses no letters | To check | His window can never take the keyboard |
| Window | Opens at login | To check | Needs the copy in Applications and a restart |
| Reminders | Stays hidden when nothing is waiting | Tests pass | `nothingWaitingNothingFires`, `quietOnSaturday`, `eachSlotFiresOnceAndOnlyTheLastSpills` |
| Reminders | Comes out five hours after a task for today was added | Tests pass | `NudgeTests`, `aTaskStillOpenAfterFiveHoursBringsHimOutOnce`, `aNudgeMissedDuringSleepComesOnWakingButNotAtNight` |
| Reminders | Comes out at 11 am, 2 pm or 5 pm with a bubble | To check | First chance is Monday 28 December, 11 am |
| List | Click opens it; Esc or a click outside closes it | To check | |
| List | Order of tasks | Tests pass | `decisionsThenPinnedThenOldThenNewThenDone` |
| Quick add | "send report fri 5pm" saves the right day and time | To check | Reading dates has tests; the shortcut needs a person |
| Quick add | Removing the date keeps the words | Tests pass | `removingTheChipKeepsTheWords` |
| Repeats | The 31st runs on the last day of shorter months | Tests pass | `day31RunsOnLastDayOfShorterMonths` |
| Decisions | Undo Drop brings the task back with its age | Tests pass | `undoDropKeepsAge`, `dropThenUndo` |
| List | He does not jump when the barrel appears or goes | To check | |
| List | Opens and changes tabs with Reduce Motion on | To check | |
| Beer | Unticking returns the level | Tests pass | `untickRestoresBoth`, `untickReturnsToBefore` |
| Beer | Moved tasks pour less into the barrel | Tests pass | `movedTasksPourLess`, `movedRepeatPaysOnce` |
| Calendar | Asks first, and reads events once allowed | To check | macOS granted access on 2026-12-26; events not yet seen in the list |
| Calendar | Everything else works without permission | Tests pass | `noPermissionStillWorks` |
| New day | Sleeping overnight or changing time zone | Tests pass | `overnightSleep`, `travelWestDoesNotRefill` |
| Data | Nothing saved is lost on quitting; export works | Tests pass | `everythingIsStillThereAfterARestart`, `failedCompleteChangesNothing`, `exportHasEveryTask` |
| Battery | Under 1% CPU at rest | To check | 2026-12-26, 5 minutes: 0 to 0.5% for the first 4 min 40 s, then 8 to 17% for 20 s, most likely while he was in use. Memory 43 MB. Still to measure: out in the corner, not moving |
| Access | Add, tick and drop with the keyboard and VoiceOver | To check | |
| Avatar | Clear on light, dark and busy wallpapers | To check | Final films approved in the app on 2026-12-26 |
| Privacy | How he looks while the screen is shared | To check | |
