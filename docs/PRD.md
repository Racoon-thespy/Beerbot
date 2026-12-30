# Beerbot PRD

Last updated: 26 December 2026

## Summary

Beerbot is a small, smug, deadpan character who hides in the top-right corner of a Mac. Pushing the cursor into that corner brings him out, and clicking him opens a list of daily, weekly and monthly tasks. His mug starts full each morning. Each finished task is a drink, and that beer runs into a barrel for the week. It is a personal tool for one person, with no account and no server.

Version 1 is a native Mac app. Windows is decided after that, and would be a separate app.

The owner approved this document on 25 December 2026, then changed the mug rules, the list design and the drinking animation while it was being built. Those changes are included here. The wording was written with the owner on 26 December 2026.

## Problem and goals

Tasks slip in four ways, and each one has a matching answer in the product.

| What goes wrong | What Beerbot does |
| --- | --- |
| Tasks never get written down | One shortcut opens a one-line box from any app |
| The list never gets looked at | He comes out by himself when a decision is due |
| Tasks get seen and put off | After 3 days a task must be done, moved or dropped |
| New tasks bury old ones | Old tasks climb, and new ones start below them |

**Version 1 works if**, after two weeks of use:

- it is still running every working day
- no task is older than 3 days without a decision
- adding a task takes under 5 seconds

**Not in version 1:** shared lists, a phone app, sync, Jira, streaks, a focus timer.

**It has failed if** it becomes one more thing to swipe away, or if adding tasks feels like a penalty.

## How it works

The beer left in his mug shows what is left of today, and old tasks force a decision before they can pile up.

### When he appears

- He is hidden by default. Pushing the cursor into the top-right corner of the screen brings him out, just him and his mug. Clicking him opens the list, and the barrel and pipe appear beside him.
- He also comes out by himself for a few seconds, with a speech bubble, when a decision is due or beer has just spilled. That is at most three times on a workday, and never when nothing is waiting.
- Five hours after a task for today is added, he comes out once to ask about it if it is still open, for 15 seconds, and names it. This happens at weekends too, but only between 9 am and 10 pm: later ones wait until 9 am. Daily tasks are asked about at the same time every day, 9 pm at the latest. No beer is spilled. It waits while the screen is locked or off. Tasks for a later day, this week or this month, and tasks made from calendar events, are not asked about.
- While the screen is shared or recorded, he never comes out by himself. Everything waits until the sharing stops: questions, the report, and the 5 pm spill, which only happens if the decision is still not made. Of the reminders that waited, only the newest comes, and not on the next day. The corner still works, because then he was called.
- He, his bubble, the list and the box for a new task are left out of shared screens, recordings and screenshots, so only the owner sees them. This worked in Google Meet on macOS 27.0.1. Other apps can ignore it, and each one needs a test.
- If he is not clicked, he hides again about 3 seconds after the cursor leaves him.

### Old tasks

```mermaid
flowchart LR
    A["New task<br/>Fizzy, below old ones"] --> B["Going flat<br/>Climbs each day"]
    B --> C["Day 3: decide<br/>Avatar asks"]
    C --> D["Do today<br/>Pinned to the top"]
    C --> E["Move<br/>Pick a new date"]
    C --> F["Drop<br/>Gone, with undo"]
    C -->|ignored| G["Beer spills<br/>Asked again tomorrow"]
```

- He asks for the decision at 11 am and 2 pm. If it is still ignored at 5 pm, he comes out once more and beer spills, once per task per day.
- Weekends do not count towards the 3 days, and nothing spills on a Saturday or Sunday. A task added on Friday goes flat on Wednesday.
- Each move makes a task send 25% less beer to the barrel when it is finally done: 75% after one move, 50% after two, 25% after three and nothing after four. The task shows how often it has moved.

### Weekly report (version 2)

- On Thursday at 9 pm he comes out for 15 seconds with one line. Clicking him then opens the report. If the screen is locked or off, he comes the next time he can be seen between 9 am and 10 pm, but not once the next Thursday has started. He comes once per report, and not at all for a week with nothing in it.
- A report covers Friday to Thursday. The barrel still runs from Monday to Sunday, so the report does not show it.
- It has finished out of total, the best day, what is still open, dropped tasks, spilled beer, up to 3 tasks that keep getting moved, and his verdict.
- Finished counts every tick, so a daily task can count 7 times. Still open is what was open on Thursday evening, plus daily tasks missed on the days before. Total is these two together.
- The **Report** link on the Week tab opens the week so far, and the arrows go to earlier weeks. A week is saved when it is over and does not change after that.
- **Copy for work** copies a plain list: finished tasks by day, then what is still open. It has no jokes and no personal tasks.
- Typing `#me` anywhere in the box makes a task personal. Right-clicking a task switches it on or off. Personal tasks do count in the report itself.

### Mug and barrel

- The mug is today and starts full each morning. The barrel is the whole week, daily tasks included, and starts empty on Monday.
- Ticking a task makes him drink its share, and that beer runs through a glass pipe into the barrel. An empty mug means the day is done.
- Adding a task never changes the beer in the mug. Each task still to do becomes a slightly smaller drink instead.
- One spill takes 15% of what is left in the mug, and two take 30%. Tomorrow starts with a full mug again.
- Spills never lower the barrel. A moved task is still a full drink from the mug, but less of it reaches the barrel.
- Proud of you shows when every task for today is done, even if there were moves or spills.

### Daily, weekly and monthly tasks

- The list has Today, Week and Month tabs. While the list is open, the barrel stands beside him on all three, and the Week tab includes the daily tasks. Repeating tasks reset at the start of each period, and weeks start on Monday.
- A missed daily task does not pile up. The next day brings one fresh copy, and three misses in a row trigger a decision.
- Weekly tasks also appear in Today from Thursday until they are done or the week ends. Monthly ones appear for the last 5 days of the month. With a date, such as “pay rent 5 jan monthly”, they repeat on that day and appear from 4 days before it.
- A task added while the Week or Month tab is open is for this week or this month, once. The box says so, and that can be removed. It reaches Today on Thursday, or for the last 5 days of the month. Typed words such as “weekly” or “fri” win over the tab.
- Do today brings any task into Today at once. A weekly or monthly task that is moved comes back on the day chosen.

### The list

- The list looks like a bar tab: he and the barrel stand on a wooden shelf, and a paper bill hangs below it. Old tasks are in red.
- Without a mouse, the down arrow in quick add opens it, and so does opening Beerbot again from Spotlight.
- It grows out of him when he is clicked, and shrinks back into him when it closes. He is a little larger while it is open.
- The tabs can be tapped, or changed by gliding across them.
- Ticking a task fills its bottle cap with beer.

### Calendar events

- Today’s Google Calendar events appear greyed out under the tasks. Ticking one turns it into a task; it does not mark it done.
- Each time he comes out, Beerbot asks the Mac to fetch calendar changes, so an event moved to another day leaves Today. This can take a few seconds.
- When the meeting behind an open task moves within the next 60 days, the task gets the new day and time. This does not count as moving it, so it is still a full drink. A task moved by hand stays there unless the meeting itself changes. A deleted meeting keeps its task.
- Ticking a repeating event is remembered, so it becomes a task every time.
- Unticked events disappear when they end and never affect the beer.

## What he says

He talks like a sarcastic friend. Buttons and labels stay plain. Each group takes turns, so a line only comes back after the others.

| Moment | Lines |
|---|---|
| A task needs a decision | “Three days. Sure, tomorrow then.” (only on the third day), “This one’s paying rent now.”, “Still here. Unlike your motivation.” |
| Task ticked | “One down. Don’t get cocky.” (only the first of the day), “Look at you, doing things.”, “Finally. I was getting thirsty.”, “Wow. An adult.” |
| Beer spilled | “I’m fine. It was only your beer.”, “Pour one out for your deadlines.” |
| Day done | “Mug’s empty. Go home.”, “All done? Who are you?”, “Nothing left. I’m as shocked as you.”, “Fine. I’m a little proud.” |
| Empty list | “No tasks. Suspicious.”, “Nothing here. Bold strategy.”, “Add something. I can’t drink alone.” |

He makes no sound. When he comes out by himself, the line is in a speech bubble on his left. When he is called from the corner, he says nothing. When the list is open, it is printed at the top of the tab.

## Avatar and moods

Beerbot is a glossy 3D character with a rounded, beer-coloured body, white gloves and a metal bottle cap for a hat. He holds a glass mug by its handle, and the beer left in it shows what is left of the day.

The humour is ironic: he takes himself completely seriously, and his eyes, smile and gesture never quite match. The owner has approved the character. Ticking a task always shows the drink, and he rests in one of five faces the rest of the time.

The picture below is an early draft, made before the barrel and the new grip. Trust me bro has since been replaced by the drink.

![Early drafts of Beerbot’s faces: Slow sip, Trust me bro (since removed), Proud of you, Sure you will, Dead inside and I’m fine](images/faces.png)

| Face | When it shows | What he does |
| --- | --- | --- |
| Slow sip | Normal state | Sips his beer and gives heavy side-eye over the glass |
| The drink | A task is ticked | Lifts the mug to his mouth, takes two gulps and side-eyes the barrel |
| Proud of you | Every task for today is done | Closes his eyes with a hand on his chest, as if accepting an award |
| Sure you will | A task is going flat | Raises one eyebrow, holds his chin and judges |
| Dead inside | A decision or a timed task needs attention | Holds a perfect grin, empty eyes and a stiff thumbs-up |
| I’m fine | Beer has spilled, until the next task is ticked | Forces a grin with one drooping eye and a single tear |

The drink goes like this:

1. He sets the mug on the bar, then lifts it until the rim is at his mouth.
2. He tips it for two gulps. Each one sends beer through a curly glass pipe into the barrel.
3. As each gulp arrives, the barrel wobbles, bubbles and rises a step.
4. He settles back and side-eyes the barrel.

It lasts just under 5 seconds and only plays with the list open, because that is where tasks are ticked. Beer only ever leaves through the mug, never from his body. The other faces follow the same slow, deadpan style. A brass tap sits on the other side of the barrel.

Movement is silent. When the Mac’s Reduce Motion setting is on, the face changes but nothing wobbles or sloshes.

## Patterns from Mobbin

Finch is the best match for the whole product: a character paired with a short goal list. The nearest thing to a character living in a desktop corner is [Fabric](https://mobbin.com/screens/fefb76c6-f890-4088-8ebd-e2570f24aa5e), whose assistant has a small face in the toolbar and a larger one in a side panel. No result showed one floating over other apps.

| Part of Beerbot | Seen in | What to use |
| --- | --- | --- |
| Avatar above the list | [Finch home](https://mobbin.com/screens/b5d29fad-9c88-43e0-9aa0-05b7602ab48d) | Character, one progress figure, then the list. Large tick targets on the right |
| Level as progress | [Me+ water](https://mobbin.com/screens/4f159dcb-8bec-47de-9a06-d45e1a57bfe6) | The rising liquid is the chart, with the exact figure beside it. Beerbot shows “3 of 5” |
| Tone after a spill | [Finch missed day](https://mobbin.com/screens/d6e7a7b1-4b61-40b1-8ff7-1c602badec85) | Kind words after a miss. Skip the paid streak repair |
| Quick add | [Todoist add task](https://mobbin.com/screens/5f547870-4be5-4053-a5b7-d87ed2ceea45) | Highlight the date as it is typed and show it as a removable chip |
| Old tasks | [Todoist Today](https://mobbin.com/screens/858c686b-66b3-4283-8f26-4a6f82b45b7b) | Overdue sits above today, with Reschedule beside it. Beerbot adds Do today and Drop per task |
| Age of a task | [Attio tasks](https://mobbin.com/screens/16b2e7b2-da40-4dc2-a63b-139c3078c1d9) | “Due 4 days ago” in red reads faster than a date |
| Repeat settings | [Finch repeat](https://mobbin.com/screens/594579b9-51bf-4298-8b3d-dee17cda9b80) | Plain choices: every day, every weekday, every week on Sat, every month on the 23rd |
| Calendar beside tasks | [Evernote day view](https://mobbin.com/screens/ad6b83b8-577d-44dd-9402-d26f432e3f65) | Events and tasks look clearly different |
| Finishing | [Asana celebration](https://mobbin.com/screens/5ece1e61-e9f8-4d2a-8181-77124be56450) | A brief surprise over the list. Keep it for a finished day, not every tick |

### Avatar direction

The direction comes from pictures the owner supplied: glossy 3D smileys with white gloves, one of them holding a beer. They match [EmotiGuy](https://knowyourmeme.com/memes/joe-emoji-emotiguy), a 3D character from 2005 that became the thumbs-up meme called [Picardía](https://knowyourmeme.com/memes/picardia-thumbs-up-emoji-man).

| From the pictures | How Beerbot uses it |
| --- | --- |
| Total confidence for no reason | The attitude behind every face |
| Glossy 3D and white gloves | The same finish, on his own body shape |
| A mug held in the hand | The mug is the progress meter |
| A plain round yellow head | Replaced by a pebble shape, a bottle cap and shaped brown eyebrows |

The pictures set the attitude only. EmotiGuy belongs to someone else, so Beerbot must not be mistaken for him. Dead inside comes closest because of its thumbs-up; changing that gesture would add the most distance.

### Material and reactions

| Part of Beerbot | Seen in | What to use |
| --- | --- | --- |
| Liquid Glass panel (the list became a bar tab instead) | [Apple TV player](https://mobbin.com/screens/3a7f3095-dba3-45a8-ae7f-e83dbe2e082b), [Weather](https://mobbin.com/screens/890bece5-a923-4a91-a371-41e37dc91d4a) | A soft tint, a thin bright edge and the background showing through |
| Mood in very few lines | [Tiimo mood](https://mobbin.com/screens/99515af0-2583-4884-9ff1-26468280600f) | A face reads best when small if its eyes and mouth are few and large |
| Ticking a task | [Finch goal flow](https://mobbin.com/flows/2d8a4c8a-20d1-4239-b528-c4fbd26742a7) | The character reacts and the bar fills together. Skip the extra reward screens |
| Everything done | [BitePal](https://mobbin.com/screens/b72074d3-9a06-4b05-91ed-0c8d5b354b46) | One big pose for the whole day’s work. Beerbot’s is Proud of you |
| Clearing old tasks | [Tiimo remaining tasks](https://mobbin.com/screens/f7678d38-0b0e-4451-a6fa-9b1952438e77) | A short list with one main button. Beerbot asks per task, so nothing is moved in bulk without a look |
| Avatar and list together, small | [Me+ widgets](https://mobbin.com/screens/64d3a0fd-6639-4638-a576-ebb7cf2c3d93) | The mascot and the tasks sit side by side and stay readable |
| Making it personal (later) | [Tolan colours](https://mobbin.com/screens/0348dcff-34ce-468d-8781-595a41d22844) | A few colour choices with a live preview. For Beerbot these could be beer types |

Two things to avoid: long task forms such as [Evernote’s](https://mobbin.com/screens/78c71a8d-1499-4286-a499-07f0d02d7e2b), and full scenery behind the character, which was already rejected as too much.

These screens are references only. The artwork belongs to those apps, so Beerbot’s avatar, icons and animations are made from scratch.

## Version 1 requirements

Version 1 is done when every check below passes on the owner’s Mac.

| Area | Requirement | Check |
| --- | --- | --- |
| Window | Hidden until the cursor is pushed into the top-right corner, then shown above other windows without the barrel, about 128 px wide | Try every desktop and a full-screen app: he appears each time, and hides again |
| Window | Never takes keyboard focus unless clicked | Keep typing in another app while it wobbles: no letters are lost |
| Window | Opens at login and waits out of sight | Restart the Mac: the corner works without opening anything |
| Reminders | Comes out five hours after a task for today was added, if it is still open | Add a task at 1 pm: he asks about it at 6 pm, once |
| Reminders | Comes out at 11 am, 2 pm and 5 pm on workdays, only if a decision is waiting | With nothing waiting, he stays hidden at these times |
| List | Click the avatar to open the list, Esc or a click outside to close | Both ways close it |
| List | Order: decisions needed, pinned, oldest first, then new. Done tasks sink | Add a new task: it lands below the old ones |
| Quick add | A shortcut (Option+B, changeable) opens a one-line box from any app | “send report fri 5pm” saves with the right day and time |
| Quick add | The date found is shown before saving and can be removed | Remove it: the words stay in the task name |
| Repeats | Daily, weekdays, weekly, monthly | A task for the 31st runs on the last day of shorter months |
| Decisions | Do today, Move or Drop after 3 days, with undo for Drop | Undo brings the task back with its age |
| List | The barrel and pipe show only while the list is open | Open and close the list: he does not jump when they appear or go |
| List | Opens out of the avatar, and the tabs work by tap and by gliding | With Reduce Motion on, it still opens and changes tabs |
| Beer | Tick, untick, spill and new-day changes follow the rules above | Untick a task: the level returns to what it was |
| Beer | The barrel fills with every finished task of the week, daily ones included | Move a task twice, then finish it: half the normal amount reaches the barrel |
| Calendar | Reads today’s events only after permission is given. Never changes the calendar | Refuse permission: everything else still works |
| New day | Resets correctly if the Mac was asleep at midnight or changed time zone | Sleep overnight: morning shows a full mug and no surprise spills |
| Data | Saved on the Mac only, with an export to a file | Quit mid-edit: nothing saved is lost |
| Battery | Nothing animates while he is hidden, and he uses under 1% CPU at rest | Watch Activity Monitor for 5 minutes |
| Access | Works by keyboard and VoiceOver, and respects Reduce Motion | Add, tick and drop a task without a mouse |
| Avatar | His face and beer level are readable at normal size, with no see-through dots or blur | Try light, dark and busy wallpapers: both are clear at a glance |

If the Mac is asleep or off at the 5 pm deadline, nothing spills that day.

## How to build it

**Decided: a native Mac app in Swift.** Windows is left for later, so version 1 can use what macOS already offers: glass effects, global shortcuts and opening at login.

The rest of the stack is **decided** too. It needs macOS 26 or newer:

| Part | Built with | Why |
| --- | --- | --- |
| Floating window | AppKit | Stays above other apps without taking keyboard focus |
| List and quick add | SwiftUI | Apple’s own toolkit, and good support for keyboard and VoiceOver |
| Tasks | SQLite through the GRDB library, one file on the Mac | Reliable, and easy to export |
| Google Calendar | Apple’s EventKit | Uses the Google account already added to the Mac, so Beerbot needs no sign-in of its own |
| Shortcut and opening at login | Built into macOS | No extra apps needed |
| Typed dates such as “fri 5pm” | Apple’s date detection, plus Beerbot’s own short forms | Works offline. The short forms need their own tests |
| Avatar | Animations made in advance, with a still picture at rest | Drawing him live would use too much power. Version 1 uses a simpler look, because realistic glass and beer took too long to draw on the owner’s Mac. He cannot be turned round by dragging |
| Beer level | Each animation made twice, with the mug and barrel empty and full, and blended by the app at the right heights | Any level can be shown |
| Corner trigger | AppKit cursor tracking | No extra apps needed. It must not clash with macOS Hot Corners, so it is part of the first test |

Tauri and Electron were considered because one codebase could cover Mac and Windows. They were set aside once Windows became a separate, later decision.

**Calendar:** the owner has added the Google account to the Mac in System Settings, and Beerbot has been given permission to read its events. Whether they all show up correctly is still to be confirmed. If that fails, the fallback is connecting to Google directly, which needs a sign-in and more building.

**First step:** a throwaway test of the four riskiest parts, before the real build:

1. The avatar comes out when the cursor is pushed into the corner, floats with a see-through background and never steals focus.
2. It animates smoothly and drops to near-zero CPU at rest.
3. Google Calendar events can be read after permission is given.
4. The beer in the mug can show any level while an animation plays.

If the animations use too much power, play them less often or at fewer frames per second.

## Risks

- **He gets forgotten.** He is hidden most of the day, and forgetting to look is one of the problems he is meant to solve. If the list goes unopened for days within the first two weeks, have him come out once every morning too.
- **Move becomes the new way to put things off.** Each move costs beer, and the moved count makes it visible. A limit on moves is the next step if that is not enough.
- **He shows up in a shared screen.** He is hidden by default, but a reminder could bring him out during a call. The list itself never opens without a click. So he waits while macOS says the screen is being watched. Apple does not document that check, and a macOS update could break it. He would then come out during calls again.

## Later versions

1. Windows, as a separate app, if still wanted
2. Turning selected text from Slack or mail into a task
3. A more realistic version of him, rebuilt in Blender
4. Streaks and a focus timer
5. Jira tasks and sync between computers
