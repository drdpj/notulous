# Notulous

A god game for the **BBC Master 128**, written in 65C02 assembly. You
look down on an isometric island in MODE 2 and shape the land so your
blue tribe can settle and grow. A rival red deity does the same, and
only one tribe will be left standing.

{{screenshot}}

Your power comes from **Nana** {{icon:nana}}, which your settlements
earn as they grow. Spend it on reshaping the land, on your banana tree
and on banana-themed divine powers.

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
| Cursor keys | Move the cursor; hold to keep moving (the view scrolls to follow) | |
| A | Raise the land at the cursor | 1 |
| Z | Lower the land at the cursor | 1 |
| B | {{icon:tree}} **Banana Tree**: plant (or move) your tree at the cursor; B on the tree pulls it up | 30 |
| S | Sound off / on | |
| SPACE | Start a new world after VICTORY or DEFEAT | |

Every key press counts, even a quick tap while the screen is busy, and
held keys repeat at a steady rate.

### Powers

Keys 1–8 cast a power at the cursor. The bar across the top of the
screen shows them in order of cost; a power's icon is faded until you
can afford it.

| Key | Icon | Power | What it does | Nana |
|---|---|---|---|---|
| 1 | {{icon:quake}} | **Quake** | Shakes the land up and down around the cursor, wrecking buildings | 50 |
| 2 | {{icon:skins}} | **Banana Skins** | Peels {{icon:peels}} lie around the cursor for a while; enemy walkers on them slip off in random directions, sometimes into the sea | 80 |
| 3 | {{icon:termites}} | **Termites** | Enemy buildings near the cursor lose half their people; empty ones collapse | 150 |
| 4 | {{icon:monsoon}} | **Monsoon** | The sea rises two levels for a while, flooding low ground on *both* sides | 250 |
| 5 | {{icon:gorilla}} | **Gorilla** | A gorilla {{icon:gorilla_player}} appears at the cursor and hunts the rival's nearest settlements, smashing them and fighting any walkers it meets. Each settlement it smashes costs it one strength per person inside, it gets hungry over time, and it can't swim | 300 |
| 6 | {{icon:volcano}} | **Volcano** | A mountain bursts up at the cursor, flattening everything near it | 400 |
| 7 | {{icon:harvest}} | **Harvest Festival** | All your settlements fill up at once | 600 |
| 8 | {{icon:eclipse}} | **Eclipse** | The rival earns no Nana and its people wander aimlessly for a while; its mark shows beside the rival's population | 1000 |

## How it plays

- Walkers settle on flat, empty land. Settlements slowly grow to fit
  the flat land around them, from huts through houses to halls. When a
  house or hall is full, half its people leave to settle elsewhere;
  huts are too small to send anyone out.
- Settled people earn their side Nana: one for every 32 settled people
  each growth tick (about every 1.3 seconds).
- Changing the land under a settlement knocks it down.
- While your banana tree stands, your walkers rally to it instead of
  settling the first free land: they only settle within two cells of
  it. Plant it in the rival's lands to send your people to war, or pull
  it up (B on the tree) to let them spread out at home again. Walkers
  with nowhere to settle head for the tree too, and friendly walkers
  that meet at the tree join into one stronger walker.
- Enemy walkers that meet or pass next to each other fight; the
  stronger survives, weakened by the fight. A walker on or next to an
  enemy building attacks it and may capture it.
- The rival levels land for its own settlements, plants its tree on
  your settlements when it outnumbers you (and its people march on
  you), and casts powers at you, gorillas included.
- The status line shows your Nana {{icon:nana}}, your population
  {{icon:pop_player}} and the rival's population {{icon:pop_rival}}.
  Wipe out the rival to win.
- The minimap in the top right shows the whole island: low land in
  green, high land in yellow, your settlements in white, the rival's in
  red, and the edges of your view in magenta.

## Building from source

You need Python 3 and [BeebAsm](https://github.com/stardot/beebasm)
(not included) on your PATH:

```sh
git clone https://github.com/drdpj/notulous.git
cd notulous
make                          # or: make BEEBASM=/path/to/beebasm
make disc                     # copy the build to disc/notulous.ssd
```

`make` generates all graphics with `tools/mkgfx.py` and assembles
`src/notulous.asm` into `build/notulous.ssd`.

This README is generated: edit `docs/README.template.md`, then run
`make readme` (or `tools/gen_readme.py`). That renders the icons from
the game's own pixel art into `docs/icons/`, boots `disc/notulous.ssd`
in jsbeeb to take `docs/screenshot.png` (this needs Node.js for `npx`;
add `--no-screenshot` to skip it), and writes `README.md`.

## Status

Playable. Balance is still being tuned.

## Licence

Copyright (C) 2026 drdpj.

Notulous is free software: you can redistribute it and/or modify it
under the terms of the GNU General Public License as published by the
Free Software Foundation, either version 3 of the License, or (at your
option) any later version. See [LICENSE](LICENSE) for the full text.
