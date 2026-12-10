# CrownFall

A Suicide Kings loot addon for World of Warcraft: Forever.

CrownFall keeps your guild's Suicide Kings lists, moves the winner to the bottom among the players who are present,
and never loses or scrambles a position. Only the loot master and officers need it installed. Raiders bid the way
your guild already does, and those who install it can answer Need or Pass when loot is called, read the lists, see who
won and look back at every raid night.

This repository is CrownFall's source and its tests. `main` holds the release that's out now and `dev` the next one
in progress. Finished versions go under this repository's Releases and on CurseForge.

## Features

- Weapon, Armor and Tier lists, or any lists you name, grouped into a List Set for each raid. Anyone can look through
  every List Set. Officers start a new one from pasted names, the guild's ranks or a copy, and an old one can be
  archived and brought back.
- Players with linked mains and alts, so any of their characters uses the same position.
- Raids with an Attendance page everyone can read and a count of missed weeks in a row. Two groups can raid on one
  List Set at the same time and share one order. Works for raids of 10, 20 and 40, Waitlist included.
- New members and Guests (pugs and anyone else from outside the guild) rolled into a random spot below the top 5.
- Loot handed out in the order it dropped, one item at a time.
- A call for bids: raiders with CrownFall answer Need or Pass in a small window, and everyone sees the answers. Anyone
  who can't use the item passes by themselves, unless nobody in the group can use it. For anyone without CrownFall,
  the loot master presses Need beside their name.
- Undo that puts every position back exactly.
- A Log of every change, one raid night at a time, with a summary to copy into Discord. Each Award shows who said
  Need and where they stood. Anything that left the usual path is marked Worth a look.
- Officers' copies share everything over the guild channel, and raiders get a read-only view.
- What can't be undone waits for the guild's officers to sign off.
- A small crown button with a mini panel for the item up for bids, which you can lock in place and make bigger or
  smaller.
- Export to rows for a spreadsheet and a CrownFall string for backups.

## Installing

Download a release here, or get it from CurseForge, and put the `CrownFall` folder in your game's
`Interface/AddOns` folder. Then `/cf` opens the window.

WoW: Forever, interface 16001.

## Running the tests

CrownFall's tests run outside the game against a mock WoW client. You need Python 3 and the `lupa` package:

    pip install "lupa>=2.8,<3"
    python3 tools/run_tests.py                     # everything
    python3 tools/run_tests.py some_set_tests.lua  # one or more sets, by file name or path

Run them from the repository root (the folder holding `CrownFall/`). Mock results show the code's behaviour, not the
real game client's.

## Contributing

Pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first: ask before changing how CrownFall
behaves for everyone, keep each pull request to one change, and run the tests.

## Support and feedback

Bugs and requests: open an issue here.

## License

CrownFall is copyright (c) 2026 Shweep, all rights reserved. The bundled libraries and fonts keep their own licenses.
See [LICENSE](LICENSE).
