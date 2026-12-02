# Notulous: notes for working on the code

Notulous is an original god game for the BBC Master 128, in 65C02
assembly (BeebAsm). Read `README.md` for how it plays.

## Ground rules

- **Keep it original.** Write all code, art, sound and design from
  scratch. Do not copy or convert anything from other games, and do not
  recreate another game's specific features under new names. The power
  resource is **Nana** (shown as a banana), never "mana".
- **Target:** a stock Master 128 with **one** bank of sideways RAM
  (bank 4). Do not depend on a second bank, a co-processor or extra
  hardware.
- **Licence:** GPL-3.0-or-later. New source files get the same short
  header as `src/notulous.asm`.

## Layout

| Path | What it is |
|---|---|
| `src/notulous.asm` | The whole game, plus its loader |
| `tools/mkgfx.py` | Generates every graphic as raw MODE 2 bytes into `build/`. All art is ASCII pixel art in this file |
| `tools/gen_readme.py` | Builds `README.md` from `docs/README.template.md`, with icons and a jsbeeb screenshot |
| `disc/notulous.ssd` | The released disc image (copied from `build/` by `make disc`) |
| `docs/` | README template, rendered icons, screenshot |

## Build and release

```sh
make            # graphics + assemble -> build/notulous.ssd, build/notulous.lst
make disc       # copy it to disc/notulous.ssd (the file the README links to)
make readme     # also regenerate README.md, icons and screenshot (needs npx)
```

- BeebAsm is not in the repo. The Makefile uses `tools/beebasm/build/beebasm`
  if it exists (that folder is git-ignored), else `beebasm` on the PATH,
  or `make BEEBASM=...`.
- Build with all cores (`make -j$(nproc)`).
- `README.md` is generated: edit `docs/README.template.md` instead.
  Templates use `{{icon:NAME}}` (see `icon_art()` in `gen_readme.py`) and
  `{{screenshot}}`.
- After changing the game, run `make disc`, so that the play-in-browser
  link (which loads `disc/notulous.ssd` from `main`) gets the new version.
- The build prints the free space left in the sideways RAM bank. An
  `ALIGN &100` before the tables means this only moves in 256-byte steps.

## Testing

Test in jsbeeb (the `jsbeeb` MCP server, or https://bbc.xania.org/).
Use `create_machine` with `model: "Master"` and `boot_disc` with the disc.

- Find routine and variable addresses in `build/notulous.lst`. Use
  `run_until_address` to stop in a routine, and `read_memory` or
  `write_memory` on zero-page variables. For example, give yourself
  Nana by writing `nana_lo`/`nana_hi`.
- Digit keys are named `K0`–`K9` in the MCP key tools.
- All game input goes through the MOS keyboard buffer, so even a
  one-frame `key_down`/`key_up` registers.
- `start_coverage` and `stop_coverage` give a cheap profiler. The MOS
  vsync wait shows up at about `&F0F5`; time spent there is idle.
- Release held keys before `boot_disc`. A held key at reset can change
  the boot filing system.

## Architecture in brief

- **Memory.** Zero page up to `&8F` (there's an `ASSERT`; it's nearly
  full). Other variables and the walker/building tables go at
  `&0400–&07FF`. Things in the `&0E00` area:
  - the view buffers;
  - the per-buffer sprite erase lists.

  The rest of main RAM:
  - map heights: 64×64 corners at `&1000`;
  - cell contents at `&2000` (bit 7 building, bit 6 owner, bits 0–3
    population);
  - `OCC` at `&3000`.

  The screen sits at `&4180–&7FFF` in both main and shadow RAM.
  Everything else (code and graphics) lives in sideways RAM bank 4 at
  `&8000`, with the minimap's terrain picture (`MINIBUF`, 512 bytes) at
  `&BC00` in the same bank; code must end below it (there's an `ASSERT`).
- **Main loop.** Read keys, step the simulation, render, wait for
  vsync, flip.
  - The loop skips the simulation on a loop where the cursor moved, but
    never two loops running.
  - It never runs more than one simulation step per loop. When the loop
    falls behind, the world slows down rather than the controls.
- **Input.** `read_keys` drains the MOS key buffer with `INKEY(0)`.
  `*FX4,1` makes the cursor keys give codes 136–139, and `*FX11`/`*FX12`
  set the auto-repeat rate.
  - Do not flush the buffer.
  - Do not go back to polling keys with `INKEY(-n)`: it misses taps
    while the screen is busy.
- **Rendering.** The screen is double-buffered (ACCCON D/X bits) and
  only redrawn when something changed.
  - Tiles have no mask. They are drawn as unrolled column runs.
  - Sprites are masked through `masktab`.
  - Sprites on the back two rows can poke out of the terrain diamond.
    `plot_sprite` records them (when `recon` is set) in the erase list
    for the buffer being drawn, and `erase_old` blanks just those
    patches next time.
  - Setting `vdirty` (2 = both buffers) forces a full view clear. Do
    that for terrain or scroll changes; `force` does it for one-off
    effects.
- **Simulation.** Every step (8 cs) moves all walkers and grows 1/16 of
  the buildings (`phase`). When a round finishes:
  - population totals are copied to `pop_lo`/`pop_hi`;
  - the effect timers tick;
  - the rival AI acts.

  Nana income is 1 per `NANA_DIV` settled people, added up per building.
- **Powers.** `cast` dispatches through `pjump`. Costs are in
  `pcost_lo`/`pcost_hi`, and icons come from `POWER_ICONS` in
  `mkgfx.py`. Timed effects run down in `tick_effects`. Powers are kept
  in order of cost: keep `pjump`, the cost tables, `psnd2`, the power
  sounds in `sfxtab`, `POWER_ICONS`, `POWER_NAMES` in `gen_readme.py`
  and the README table in the same order.
- **Walkers.** `wstate` is 0 (free), 1 (walker) or 2 (gorilla).
  `decide` runs at each cell centre: `skirmish` fights an enemy walker
  next door; with the side's tree up, `march` keeps walkers heading to
  it until they are within `RALLY` cells. Gorillas use `gorilla_decide`
  and don't count towards the population.
- **Minimap.** `mini_update` works out two lines of `MINIBUF` per
  simulation step. Once the whole picture is fresh, or after a scroll or
  a view clear, `mneed` marks each buffer, and `mini_blit` copies the
  picture in and dots settlements and the view outline on top.
- **Growth.** A settlement gains a follower on 1 growth tick in
  `GROW_MASK+1`. Only settlements with room for `SPLIT_MIN` or more send
  walkers out when full.
- **Sound.** `sfx` plays entry A of `sfxtab` (8-byte SOUND blocks, the
  `SND` macro) through OSWORD 7, keeping X and Y. Sounds flush their
  channel (`&1n`) so the game never waits on a full sound queue; only
  `jingle` queues notes. Envelopes 1–4 are set at start from `envtab`.
  S toggles `*FX210`.
- **Sea level.** Monsoon sets `sea` above 0. Everything treats a cell as
  water through `cell_flat` (0 = water), and the renderer clamps
  heights to `sea`. Use `cell_flat` rather than testing heights for 0.

## BeebAsm gotchas

- **Branch range.** "Branch out of range" errors are common. Invert the
  branch and `jmp`, or add a nearby `jmp` trampoline.
- **Local labels.** Labels inside `{ }` are local and can't be reached
  from outside the block.
- **Forward references.** A constant (`X = label + n`) can't refer to a
  label defined later in the file; write the expression inline instead.
- **Custom font.** The font's character mapping comes from
  `build/font.inc` (`MAPCHAR`) and only applies around the message
  strings near the end. `build/font_reset.inc` restores plain ASCII.
  Character literals such as `'A'` elsewhere must stay plain ASCII, and
  so must the loader's `LOAD CODE` string.
