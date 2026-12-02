# Notulous

A god game for the **BBC Master 128**, written in 65C02 assembly. You
look down on an isometric island in MODE 2 and shape the land so your
blue tribe can settle and grow. A rival red deity does the same, and
only one tribe will be left standing.

Your power comes from **Nana** (the banana on the status line), which
your settlements earn as they grow. Spend it on reshaping the land, on
your banana tree and on banana-themed divine powers.

## Playing

**[▶ Play Notulous in your browser](https://bbc.xania.org/?model=Master&disc1=github:drdpj/notulous/disc/notulous.ssd&autoboot)**
in [jsbeeb](https://github.com/mattgodbolt/jsbeeb), emulating a Master 128.

`disc/notulous.ssd` is a ready-to-run disc image. It needs a Master 128
(or an emulator set to one, such as [jsbeeb](https://bbc.xania.org/) or
b2) with one bank of sideways RAM free (bank 4). Boot it with
SHIFT+BREAK, or type `*RUN NOTUL`.

## Controls

| Key | Action | Nana |
|---|---|---|
| Cursor keys | Move the cursor (the view scrolls to follow) | |
| A | Raise the land at the cursor | 1 |
| Z | Lower the land at the cursor | 1 |
| B | Plant (or move) your banana tree at the cursor | 30 |
| 1 | Quake: shake up the land around the cursor | 50 |
| 2 | Banana Skins: enemy walkers near the cursor slip about for a while | 80 |
| 3 | Termites: enemy buildings near the cursor lose half their people | 150 |
| 4 | Monsoon: the sea rises two levels for a while (it floods everyone) | 250 |
| 5 | Volcano: a mountain bursts up at the cursor | 400 |
| 6 | Harvest Festival: all your settlements fill up at once | 600 |
| 7 | Eclipse: the rival earns no Nana and its people wander aimlessly | 1000 |
| SPACE | Start a new world after VICTORY or DEFEAT | |

The bar across the top shows keys 1–7; a power's icon appears there
only when you can afford it.

## How it plays

- Walkers settle on flat, empty land. Settlements grow to fit the flat
  land around them, from huts through houses to halls, and send out
  new walkers when they are full.
- Each settlement earns its side Nana as it grows.
- Changing the land under a settlement knocks it down.
- Walkers with nowhere to settle head for their side's banana tree.
  Friendly walkers that meet at the tree join into one stronger walker.
- Enemy walkers that meet fight; the stronger survives. A walker next
  to an enemy building attacks it and may capture it.
- The rival levels land for its own settlements, plants its tree on
  your settlements when it outnumbers you, and casts powers at you.
- The status line shows your Nana, your population (blue) and the
  rival's population (red). Wipe out the rival to win.

## Building from source

You need Python 3 and [BeebAsm](https://github.com/stardot/beebasm)
(not included) on your PATH:

```sh
git clone https://github.com/drdpj/notulous.git
cd notulous
make                          # or: make BEEBASM=/path/to/beebasm
```

`make` generates all graphics with `tools/mkgfx.py` and assembles
`src/notulous.asm` into `build/notulous.ssd`.

## Status

Playable, but the balance is rough: Nana comes in too quickly once a
few villages grow. Still to come: an overview minimap and tuning.

## Licence

Copyright (C) 2026 drdpj.

Notulous is free software: you can redistribute it and/or modify it
under the terms of the GNU General Public License as published by the
Free Software Foundation, either version 3 of the License, or (at your
option) any later version. See [LICENSE](LICENSE) for the full text.
