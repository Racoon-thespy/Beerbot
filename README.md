# Beerbot

A small, smug, deadpan character who hides in the top-right corner of your Mac and keeps track of your daily, weekly and monthly tasks. Push your cursor into the corner and he comes out. His mug starts full each morning. Finish a task and he drinks some of it, and that beer runs into a barrel for the week. Ignore old tasks and beer spills.

![Early drafts of Beerbot's faces](docs/images/faces.png)

## Status

In progress. The app runs on the author's Mac with draft animations. They are not in this repository yet, so a fresh copy will not run properly.

- [x] Product rules approved
- [x] Character approved
- [x] List design and drinking animation approved
- [x] Tech stack finalised
- [x] Build plan written
- [x] Main features built
- [ ] Final animations
- [ ] In-app wording
- [ ] Version 1 tested and finished

Version 1 will be a native Mac app in Swift. Windows may follow later as a separate app.

What it does is in the [product requirements](docs/PRD.md). How it gets built is in the [build plan](docs/superpowers/plans/2026-12-25-beerbot-v1.md).

## Later: redraw him in Blender

Version 1 uses a simpler look for the character, because drawing realistic glass and beer took far too long on an 8 GB M1 Mac.

- [ ] Try [Blender](https://www.blender.org/), a free 3D program, for a more realistic version.

Start with one pose and time one picture. One full set of animations needs about 300 different pictures, and the versions without the barrel need about 250 more. On that Mac it is only worth it at about 2 minutes a picture or less. Use the processor, not the graphics chip: an earlier drawing method made the Mac's graphics lock up.
