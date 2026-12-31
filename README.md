# Beerbot

A small, smug, deadpan character who hides in the top-right corner of your Mac and keeps track of your daily, weekly and monthly tasks. Push your cursor into the corner and he comes out. His mug starts full each morning. Finish a task and he drinks some of it, and that beer runs into a barrel for the week. Ignore old tasks and beer spills.

![Early drafts of Beerbot's faces](docs/images/faces.png)

## Status

Nearly finished. Everything in version 1 is built, and the last checks on a real Mac are in progress.

- [x] Product rules approved
- [x] Character approved
- [x] List design and drinking animation approved
- [x] Tech stack finalised
- [x] Build plan written
- [x] Main features built
- [x] Final animations
- [x] In-app wording
- [ ] Version 1 tested and finished

Version 1 is a native Mac app in Swift. Windows may follow later as a separate app.

What it does is in the [product requirements](docs/PRD.md). How it gets built is in the [build plan](docs/superpowers/plans/2026-12-25-beerbot-v1.md). The weekly report has a [design](docs/superpowers/specs/2026-12-28-weekly-report-design.md) and a [plan](docs/superpowers/plans/2026-12-28-weekly-report.md) of its own.

## Build and install

You need macOS 26 or later and Xcode. It was last built with Xcode 27.1.

1. Get the code and build it:

   ```bash
   git clone https://github.com/Racoon-thespy/Beerbot.git
   cd Beerbot
   scripts/build-app.sh
   ```

2. Drag `build/Beerbot.app` into Applications and open it from there.
3. Push your cursor into the top-right corner of the screen. He comes out. Click him to open the list.

**Option+B** adds a task from any app. Try `send report fri 5pm`. You can change the shortcut in Beerbot's settings.

If a task for today is still open five hours after you added it, he comes out and asks about it, between 9 am and 10 pm.

On Thursday at 9 pm he brings a report of your last 7 days. You can open it any time with the **Report** link on the **Week** tab, look at earlier weeks, and copy a plain list for work. Tasks with `#me` in them are personal and stay out of that copy: `gym fri #me`.

To add something for this week or this month, open the **Week** or **Month** tab first and click **New task**. To make it repeat, end it with `daily`, `weekly` or `monthly`.

Good to know:

- To open the list without a mouse, press **Option+B** and then the down arrow.
- The copy in Applications opens at login by itself. You can turn that off in settings.
- To see calendar events, click **Connect** next to the calendar in settings and allow full access. Beerbot only reads events and never changes them.
- Open the app from Finder, not by running the file inside it from a terminal. Otherwise macOS checks the terminal's calendar permission instead of Beerbot's.
- To keep the calendar permission between builds, set `BEERBOT_SIGN_ID` to one of your signing identities before building.
- Beerbot and his list stay out of screenshots and shared screens. The settings window, the right-click menu and the date picker can still show. This was tested in Google Meet. Try it yourself before you rely on it in another app.
- Your tasks stay on your Mac, in `~/Library/Application Support/Beerbot`.

Run the tests with `swift test`.

## Later: redraw him in Blender

Version 1 uses a simpler look for the character, because drawing realistic glass and beer took far too long on an 8 GB M1 Mac.

- [ ] Try [Blender](https://www.blender.org/), a free 3D program, for a more realistic version.

Start with one pose and time one picture. One full set of animations needs about 300 different pictures, and the versions without the barrel need about 250 more. On that Mac it is only worth it at about 2 minutes a picture or less. Use the processor, not the graphics chip: an earlier drawing method made the Mac's graphics lock up.
