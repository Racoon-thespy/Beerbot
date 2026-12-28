# Weekly Report Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show a report of the last 7 days every Thursday at 9 pm, keep past ones, and copy a clean list for work.

**Architecture:** The report is worked out by a pure function in `BeerbotCore`. `BeerbotStore` keeps one saved report per finished week. `AppModel` hands out live or saved reports, `Clock` announces them, and the list panel gets a second page.

**Tech Stack:** Swift 6.4, SwiftUI, AppKit, GRDB 7.12, Swift Testing. Nothing new.

**Spec:** `docs/superpowers/specs/2026-12-28-weekly-report-design.md`

## Global Constraints

- macOS 26 or newer. GRDB stays the only outside library. No network call.
- A report covers Friday to Thursday. The visit is on Thursday from 21:00, only between 9:00 and 22:00 (`Nudge.hours`), for 15 seconds, once per report.
- Every visible string goes in `Sources/Beerbot/Copy.swift`. His lines need the owner's yes before the merge.
- The repo is public: no names, email addresses, signing identities or real task data.
- Existing lists must open unchanged after the update. Back up the owner's file before installing.
- Small commits, each with passing tests. Push only when the owner asks.

## Review Focus

- A list made by Version 1: opens, keeps every task, none of them personal (Task 1).
- A task named only `#me`, or with `#me` inside a word such as `#menu`: nothing is saved without a name, and `#menu` stays (Task 1).
- A tick on Thursday at 11 pm: it is in the saved report (Task 3).
- Marking a task personal after its week was saved: it is still left out of the copy (Task 4).
- 9 pm on Thursday with a five-hour question due in the same minute: both come, a minute apart (Task 6).

---

### Task 1: Personal tasks

**Files:** Modify `TaskItem.swift`, `QuickAddParser.swift`, `Store.swift`, `AppModel.swift`, `QuickAddModel.swift`, `TaskRow.swift`, `ListState.swift`, `Copy.swift`. Test `QuickAddParserTests`, `StoreTests`, `HotKeyTests`, `ListTests`.

**Interfaces:**
- Produces: `TaskItem.isPersonal: Bool` (default false), `QuickAdd.isPersonal: Bool`, `AppModel.setPersonal(_ id: UUID, _ on: Bool) throws`.

- [ ] **Step 1: Failing tests**
  - `parse("gym weekly #me")`: title `gym`, repeats `.weekly`, `isPersonal`. `parse("#ME call mum fri")`: title `call mum`, day set, personal.
  - `parse("print #menu")`: title unchanged, not personal. `parse("#me")`: empty title, and `save()` returns false.
  - A store file with only the `v1` tables and one task opens, and the task has `isPersonal == false`. A personal task survives a restart.
  - The chip for `gym #me` contains `Copy.personal`. Removing a date chip keeps the task personal.
  - `setPersonal` on and off changes the task and nothing else.
- [ ] **Step 2:** Run `swift test`. Expected: the new tests fail.
- [ ] **Step 3: Implement.** Take `#me` words out before the parser reads dates. Add migration `v2`: `ALTER TABLE task ADD COLUMN isPersonal INTEGER NOT NULL DEFAULT 0` and `CREATE TABLE report (lastDay TEXT PRIMARY KEY, json TEXT NOT NULL)`. Show `Personal` in the small print and as a switch in the right-click menu, finished tasks included.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit "Mark tasks as personal".

### Task 2: What is in a report

**Files:** Create `Sources/BeerbotCore/WeekReport.swift`, `Tests/BeerbotCoreTests/WeekReportTests.swift`. Modify `BeerLedger.swift`.

**Interfaces:**
- Produces: `Day.reportEnd: Day` (the Thursday on or after), `BeerLedger.spillCount: Int`, and

```swift
public struct WeekReport: Codable, Equatable, Sendable {
    public struct Entry: Codable, Equatable, Sendable { var taskID: UUID; var title: String; var day: Day?; var moves: Int }
    public var lastDay: Day
    public var finished: [Entry]   // by day, then by time ticked
    public var open: [Entry]       // one per task
    public var openCount: Int      // missed daily copies counted one by one
    public var dropped: Int
    public var spills: Int
    public var total: Int { finished.count + openCount }
    public var bestDay: (day: Day, count: Int)?
    public var oftenMoved: [Entry]
    public var isEmpty: Bool
}
public func weekReport(lastDay: Day, asOf day: Day, tasks: [TaskItem], done: [Completion], spills: Int, droppedOn: (TaskItem) -> Day?) -> WeekReport
```

- [ ] **Step 1: Failing tests**, for the week 25 to 31 December 2026
  - `reportEnd`: 25, 28 and 31 December give 31 December. 1 January gives 7 January.
  - Ticks on 24 December and 1 January are left out. Ticks on 25 and 31 December are in.
  - A daily task ticked on 3 of 7 days: 3 finished, `openCount` 4, one entry in `open`. As of Monday the days still to come are not counted.
  - A one-off dated 4 January is not open. One dropped on Tuesday counts as dropped, not open. One dropped on 2 January was still open.
  - Best day is the earliest on a tie and nil without ticks. `oftenMoved` leaves out one move and has at most 3.
- [ ] **Step 2:** Run `swift test --filter WeekReport`. Expected: fail.
- [ ] **Step 3: Implement.** Use `Planner.today` on the last day (or `asOf`, if earlier) for what is open, and add missed daily copies before it.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit "Work out the report of a week".

### Task 3: Live and saved reports

**Files:** Modify `Store.swift`, `AppModel.swift`. Test `StoreTests`, new `Tests/BeerbotTests/ReportTests.swift`.

**Interfaces:**
- Consumes: `weekReport`, table `report`.
- Produces: `Store.report(lastDay:) throws -> WeekReport?`, `Store.save(_: WeekReport) throws`, `Store.reportDays() throws -> [Day]`, `AppModel.report(endingOn: Day) throws -> WeekReport?`, `AppModel.reportDays: [Day]` (oldest first, the current week last).

- [ ] **Step 1: Failing tests**
  - A tick on Thursday at 23:00 is in the report saved on Friday.
  - Moving, unticking or dropping a task in the next week does not change the saved report.
  - After 3 weeks without running, every week with something in it is saved, and empty ones are not.
  - The export has the saved reports.
- [ ] **Step 2:** Run `swift test --filter Report`. Expected: fail.
- [ ] **Step 3: Implement.** `refresh()` saves missing finished weeks, at most once a day, reading tasks and ticks straight from the store because the 45-day lists leave out dropped tasks.
- [ ] **Step 4:** Run `swift test`. Expected: all pass, `PerformanceTests` included.
- [ ] **Step 5:** Commit "Keep the report of every finished week".

### Task 4: Copy for work

**Files:** Create `Sources/Beerbot/Report/WorkCopy.swift`. Test `ReportTests`.

**Interfaces:**
- Produces: `workCopy(_ report: WeekReport, personal: Set<UUID>, locale: Locale) -> String`, `AppModel.personalTasks() throws -> Set<UUID>`.

- [ ] **Step 1: Failing test** with this exact text for `en_GB`, a personal task in both lists that must not appear, and a daily task ticked twice on two days

```
Week of 1–7 Jan

Mon 4 Jan
• Homepage review

Tue 5 Jan
• Release sign-off

Still open
• Expense report
```

  Also: no `Still open` part when nothing is open, a day with only personal tasks has no heading, and a task marked personal after the week was saved is left out.
- [ ] **Step 2:** Run `swift test --filter Report`. Expected: fail.
- [ ] **Step 3: Implement.** Personal is looked up when copying, not read from the saved report.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit "Make a plain list for work".

### Task 5: The report page

**Files:** Create `Sources/Beerbot/Report/ReportView.swift`. Modify `ListState.swift`, `ListView.swift`, `ListPanel.swift`, `Voice.swift`, `Copy.swift`. Test `ReportTests`, `ListTests`.

**Interfaces:**
- Produces: `ListState.reportDay: Day?` (nil shows the list), `ListState.openReport(_ day: Day?)`, `ListState.stepReport(_ step: Int)`, `Moment.report(finished: Int, total: Int)`.

- [ ] **Step 1: Failing tests**
  - `openReport(nil)` shows the current week. `stepReport` stops at both ends. Opening the list again starts on Today.
  - The verdict comes from the right group: everything, at least 70%, less than 70%, nothing finished.
  - Copying puts exactly `workCopy` on a pasteboard the test passes in.
- [ ] **Step 2:** Run `swift test`. Expected: fail.
- [ ] **Step 3: Implement.** Same paper, shelf and type as the bar tab. A `Report` link on the Week tab, a way back, arrows for weeks (left and right keys too), and `Copy for work`, which reads `Copied` for 2 seconds. Rows with nothing to say are left out. Every control has a VoiceOver label.

His lines, for the owner to approve:

| When | Lines |
|---|---|
| Everything done | "Everything. Who did you pay?" / "Clean bill. Suspicious." |
| 70% or more | "Not bad. I’ve seen worse. From you." / "Mostly done. Like most things you start." |
| Less than 70% | "Well, you tried. Some of the time." / "The list won this week." |
| Nothing finished | "Zero. Bold week." / "I stayed sober. Thanks for that." |
| Thursday, 9 pm | "Your week’s bill is ready. Sit down first." / "I wrote down everything you did. It was quick." |

- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit "Show the weekly report".

### Task 6: Thursday at 9 pm

**Files:** Modify `Reminders.swift`, `Clock.swift`, `AppModel.swift`, `BeerbotApp.swift`. Test new `ReportTimeTests` in Core, and `ClockTests`.

**Interfaces:**
- Produces: `reportDue(day: Day, minute: Int, lastShown: Day?) -> Day?` (the last day of the report to announce), `Clock.onReport: ((Day) -> Void)?`.

- [ ] **Step 1: Failing tests**
  - Thursday 20:59 nil, 21:00 that Thursday, 22:00 nil. Friday 8:59 nil, Friday 9:00 and Saturday 10:00 the day before's report if not shown. Nil once shown, after a restart too.
  - An empty week brings nobody out.
  - At 21:00 with a nudge due: `onReport` first, `onNudge` at 21:01.
  - The clock's next check on a Thursday afternoon is 21:00 at the latest.
- [ ] **Step 2:** Run `swift test`. Expected: fail.
- [ ] **Step 3: Implement.** Order in `Clock.check()`: decision, report, nudge, one per check. Remember the report as shown before he comes out. A click during those 15 seconds opens the report instead of Today.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit "Bring the report on Thursday evening".

### Task 7: Documents and a real run

**Files:** Modify `docs/PRD.md`, `README.md`. Create `docs/acceptance-v2.md`.

- [ ] **Step 1:** Move the weekly summary from Later versions into the PRD proper, with the rules in the spec. Add `#me` and the report to the README.
- [ ] **Step 2:** Run a build on a copy of a Version 1 list in a throwaway folder. Expected: every task is there, the Report page opens, and a report due now is announced.
- [ ] **Step 3:** Back up the owner's list, install, and check that every task is still there.
- [ ] **Step 4:** Commit "Describe the weekly report".
