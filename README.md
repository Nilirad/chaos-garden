# Chaos Garden

> [!NOTE]
> **AI authorship:** An AI coding agent wrote this repository. Human authorship is
> limited to instructing and steering the agent.

Chaos Garden is a Blood program that draws fractals from a chaotic point walk. It
repeatedly pushes a point through a weighted set of affine maps and plots where
it lands. Enough points reveal the attractor.

The project has two front ends:

- A native desktop window, built with Blood's `ui` library.
- A terminal renderer, built with the Blood standard library.

Both render a Barnsley fern and a Sierpinski triangle.

![Animated Chaos Garden desktop window showing pause, scan, step, settings, and apply interactions](docs/chaos-garden-ui.webp)

## Native window

From the repository root:

```sh
blood run
```

The project flake takes the Blood flake as input and adds the UI
toolchain. Direnv loads it through `.envrc`; it can also be entered with
`nix develop`. The environment supplies Blood, the native UI libraries, the
compiler wrapper needed for the C host, and Vulkan drivers for headless or
software use. The window needs a graphical session with a working Vulkan driver.

The root package is the desktop window, so `blood run` starts it when the
devshell is active. Other Blood commands also run from the repository root:

```sh
blood check
blood test
blood lint
blood build desktop.main -o /tmp/chaos-garden-ui
```

### Controls

The sidebar holds the simulation settings. Changes stay pending until Apply:

| Input | Effect |
|---|---|
| `Fern` / `Sierpinski` or `1` / `2` | Choose the draft attractor |
| Seed field | Type a whole number for the draft walk and palette |
| `New seed` or `R` | Advance the draft seed by one |
| Detail slider | Set draft points from 40,000 to 400,000 in steps of 20,000 |
| `Apply` | Build the new walk from the pending settings, start it from the beginning, and set direction to Forward; disabled until valid settings differ from the applied walk |

The bottom bar holds the playback controls:

| Input | Effect |
|---|---|
| `Play` / `Pause` | Start or stop the point walk; flashes keep cooling while paused |
| `Reset` | Clear the canvas and pause the applied walk; pending settings and animation settings stay |
| `Step` | Move the playhead by the point count in its field, in the selected direction |
| Step field | Whole number of points; default 1,000 |
| `Forward` / `Reverse` | Choose the direction of the walk and Step; Apply resets it to Forward |
| Speed slider | Set playback speed from 5,000 to 100,000 points per second in steps of 5,000 |
| Scan bar | Drag or use the keyboard to move the playhead through the applied walk |

The window starts on the fern with seed 7 and 200,000 points, then plays that walk
from an empty canvas. Each new point makes its cell flash near white, then the
flash cools to the cell's final color. Pause stops the walk, not the cooling.

Invalid seed text shows "Enter a whole number" and keeps the previous walk.
Changing shape, seed, or detail only edits the draft; the applied walk and its
playback keep running. Palette swatches preview the draft palette when the seed
is valid. Apply becomes available only when the valid draft differs from the
applied walk, and it is disabled again when the values return to the applied
ones. Applying builds the new walk, replaces the canvas with a blank one, sets
direction to Forward, and starts playing from the beginning. Speed and Step keep
their current values.

Step and the scan bar are clean seeks. Moving either one pauses the walk, adjusts
the cell counts to the new point count, and clears active flashes. Step clamps at
both ends and does not wrap. The scan bar seeks to an absolute point count. The
Step button is disabled while its field is invalid.
Pressing Play at the end of the current direction restarts from the other end.
On a blank canvas, Play in Reverse first loads the completed walk and rewinds it.
Reset clears the canvas without rebuilding the applied walk and also leaves it
paused. The Step field and the existing `1`, `2`, and `R` shortcuts remain in the
window; the shortcut hint rows were removed from the sidebar.

The window has no pan or zoom, save, or export.

### Build notes

The repository root is the desktop package. It depends on the `ui` package and
its C host. The terminal renderer is a separate package under `terminal/` with
no native dependencies. Both packages contain the attractor definitions, so
keep `src/ifs.blood` and `terminal/src/garden_ifs.blood` in sync.

Blood's native-link check permits dependency headers only under the package root,
the compiler prefix, or selected system directories. Nix Clang resolves its own
headers outside that prefix. `tools/ui.nix` builds a `BLOOD_CC` wrapper that
copies the required headers into one prefix and links the UI libraries. The
project flake imports that file and keeps the rest of the Blood devshell.

The flake targets x86_64 Linux and takes its Blood input from
`github:Nilirad/blood-flake`. Nix flakes read tracked files, so keep
`flake.nix`, `flake.lock`, and `tools/ui.nix` committed. The environment uses
the host Vulkan drivers in
`/run/opengl-driver/share/vulkan/icd.d` when no `VK_ICD_FILENAMES` or
`VK_DRIVER_FILES` is set, and falls back to Mesa's drivers otherwise. Set either
variable before `blood run` to choose a driver.

## Terminal renderer

From the terminal package:

```sh
cd terminal
blood run
blood run -- --shape sierpinski
blood run garden.main -- --shape fern --seed 42 --width 80 --height 50
blood run garden.main -- --help
```

On a terminal, each cell is colored by how often the walk visited it. The seed
selects the palette as well as the walk. When stdout is redirected, or when
`--mono` is given, the image is plain braille.

### Options

| Option | Default | Meaning |
|---|---|---|
| `--shape` | `fern` | `fern` or `sierpinski` |
| `--seed` | `7` | Seed for the point walk and color palette |
| `--points` | `200000` | Number of points to plot |
| `--width` | `0` | Width in terminal cells; `0` uses the shape default |
| `--height` | `0` | Height in terminal cells; `0` uses the shape default |
| `--mono` | off | Disable ANSI color |

The fern defaults to 48 by 34 cells and the triangle to 56 by 24. Width and
height are clamped to 16–160 columns and 8–80 rows. The point count is clamped
to 1–2,000,000.

Each shape has four palettes. Seed 7 keeps the original terminal colors; other
seeds select the other palettes.

## How it works

Each shape has a list of affine maps and an integer weight for each map. For
every step, the program draws a number below the total weight and applies the
map that covers that number. The first 24 points settle the walk; later points
are plotted. Both renderers map points into an aspect-preserving view and color a
cell by the square root of its heat, relative to the busiest cell, between the
palette's dark and light colors.

The terminal renderer maps each character cell to a 2 by 4 grid of braille dots.
Plotting a point sets one dot and increments the cell's heat value. A cell with
no points stays blank. The whole image is assembled into one string and written
once. The renderer has no access to the terminal, which keeps the drawing logic
easy to test.

The desktop window samples a 144 by 288 grid for the fern or a 256 by 226 grid
for the triangle. It records the cell visited by each plotted point and draws two
triangles for every occupied cell, leaving empty cells transparent. Each cell's
target color is its final color in the completed walk. The sidebar edits a draft;
Apply builds a new simulation from it. The stage and playback use the applied
simulation. Playback adds or removes points on a 33 ms frame timer. A hit sets
that cell's glow, which blends its target color toward white until the flash
fades. Pausing stops only the point walk, so flashes continue to cool. Reset and
Apply replace the canvas state; Reset keeps the applied walk and pauses it, while
Apply builds a new walk and plays it from the beginning in the Forward direction.
Step and the scan bar seek by adjusting the point prefix and clearing flashes.
Playback speed, direction, and the Step field live in separate settings. The
frame timer stops once the walk is paused and every flash has faded.

## Project layout

| Path | Role |
|---|---|
| `package.blood` | Desktop package manifest |
| `package.lock` | Desktop package dependency lock |
| `src/desktop.blood` | Native window, state, mesh, and event handling |
| `src/ifs.blood` | Attractor definitions and sampling for the desktop package |
| `src/desktop_tests.blood` | Desktop tests |
| `terminal/package.blood` | Terminal package manifest |
| `terminal/src/garden.blood` | Terminal entry, CLI, and braille renderer |
| `terminal/src/garden_ifs.blood` | Attractor definitions and sampling for the terminal package |
| `terminal/src/garden_tests.blood` | Terminal tests |
| `flake.nix` | Local devshell: the Blood devshell plus the UI toolchain |
| `flake.lock` | Pinned Blood flake input and its nixpkgs pin |
| `tools/ui.nix` | UI toolchain and `BLOOD_CC` wrapper imported by the flake |
| `docs/chaos-garden-ui.webp` | Desktop interaction recording |

## Plain output

The fern with `--seed 7 --mono`:

```text
                                    ⣀⣠⣤⣤
                                ⢀⣠⣴⣿⣿⣿⠋
                              ⣠⣸⣿⣿⣿⣿⣿⠃
                           ⢀⣀⣿⣿⣿⣿⣿⣿⣿⠇
                          ⡤⣼⣿⣿⣿⣿⣿⣿⣿⡿
                        ⣀⢸⣿⣿⣿⣿⣿⣿⣿⣿⣿⠇
                       ⢰⣿⣼⣿⣿⣿⢿⣿⣿⣿⣿⡿⠃
                     ⢠⣿⣸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣯⡿
                   ⢀⡄⢸⣿⣷⣿⣿⣿⣿⣽⣾⣿⣿⣿⣟⣵
                   ⢸⣿⡘⣿⣿⣿⣿⣟⢿⣻⣿⣿⣿⣿⡿⣃
                 ⣤ ⢸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣾⡟
                ⢠⣿⣧⠸⣿⣿⣿⣿⣿⡝⣿⣩⣼⣿⣿⣿⣿⠟⣠
              ⢀⡀⠈⣿⣿⣷⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣟⣯⣾⡟
              ⣿⣧ ⢿⣿⣿⣿⣿⣿⣿⠻⣿⢋⣽⣿⣿⣿⣿⣿⡟⢠⡄
              ⣿⣿⣷⣬⣿⣿⣿⣿⣿⣿⣆⣧⣿⣿⣿⣿⣿⡿⣋⣴⣿⠃
           ⢠⡄ ⢻⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡿⠿⣿⣿⣿⣿⣿⣿⣿⠏⢀
           ⣿⣷⡀⠘⣿⣿⣿⣿⣿⣿⣏⣅⠙⡟⣠⣶⣿⣿⣿⣿⣿⣿⠃⣠⣿
           ⣿⣿⣿⣦⣹⣿⣿⣿⣿⣿⣿⣿⣆⣷⣿⣿⣿⣿⣿⣿⣟⣥⣾⣿⡏
        ⢀  ⢹⣿⣿⣿⣿⣾⣿⣿⣿⣿⣿⣿⣿⣿⠟⣻⣿⣿⣿⣿⣿⣿⣿⡟ ⣠
        ⣿⣆ ⠈⣿⣿⣿⣿⣿⣿⣿⣿⣛⠈⠻⣿ ⣰⣾⣿⣿⣿⣿⣿⣿⡟⢀⣴⣿
        ⣿⣿⣧⡀⠸⢿⣿⣿⣿⣿⣿⣿⣯⣷⡀⣇⣾⣿⣿⣿⣿⣿⣿⣿⢛⣴⣿⣿⡟
        ⣿⣿⣿⣿⣦⣻⢿⣿⣿⣿⢯⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣻⣿⣿⣿⣿⡿⠁⢀⡀
        ⠸⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⡿⢿⣿⣿⠟⠋⢀⣿⣿⣿⣿⣿⣿⣿⣿⡿⠁ ⣼⡇
         ⢹⣿⣿⣿⣿⣿⣿⣿⣿⣿⢁⡀⠙⢿ ⣠⣿⣿⣿⣿⣿⣿⣿⣿⡟⠁⣠⣾⣿⡇
          ⢯⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣄⢸⣸⣿⣿⣿⣿⣿⣿⣿⣟⡏⣡⣾⣿⣿⡿⠁
           ⢯⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⣼⣿⣿⣿⣿⣿⣿⣿⣻⣭⣿⣿⣿⣿⣿⠇
            ⣯⣿⣿⣿⣷⣾⣿⣟⣿⣿⣿⠟⠋⠐⠿⢿⣿⣿⣿⣿⣿⣿⣿⣿⠟
             ⠙⠛⠿⢿⡿⠏⠈⠻⢿⡏ ⢀⣼⣳⣿⣿⣿⣿⣿⣿⣿⣿⠛
                      ⡇⣠⣿⣿⣿⣿⣿⣿⣿⣿⣿⣿⠋
                      ⣧⣿⣿⡿⣿⣯⣿⣿⣿⣿⠿⠛
                      ⣿⣿⣿⡵⢿⣿⣿⣿⣿⡷⠃
                      ⣧⠟⠁ ⠙⠿⠛⠛⠉
                      ⡇
                      ⠁
```

The triangle with `--shape sierpinski --seed 7 --mono`:

```text
                                                        
                           ⢠⡄
                          ⣰⣿⣿⣆
                         ⣰⣿⣆⣰⣿⣆
                        ⣼⣟⠛⠛⠛⠛⣻⣧
                      ⢀⣾⠷⠿⣧  ⣼⠿⠾⣷⡀
                     ⢀⣾⣿⣧⣾⣿⣧⣼⣿⣷⣼⣿⣷⡀
                    ⢠⡿⣧⡀        ⢀⣼⢿⡄
                   ⣠⣿⡛⢻⣷⡀      ⢀⣾⡟⢛⣿⣄
                  ⣰⡿⠾⠷⠿⠾⣷⡄    ⢠⡾⠷⠿⠾⠷⢿⣆
                 ⣴⣿⣷⡄  ⣰⣿⣿⡄  ⢠⣿⣿⣆  ⢠⣾⣿⣦
               ⢀⣼⢷⡄⣼⢿⡄⣴⢿⣄⣰⣿⣆⣰⣿⣆⣠⣿⣦⢠⡿⣧⢠⡾⣧⡀
              ⢀⣾⡟⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⠛⢻⣷⡀
             ⢠⡾⠷⢿⣄                    ⣰⡿⠾⢷⡄
            ⢠⣿⣿⣦⣿⣿⣆                  ⣰⣿⣿⣴⣿⣿⡄
           ⣰⣿⣆   ⢠⡿⣧                ⣼⢿⡄   ⣰⣿⣆
          ⣰⣟⠛⣻⣧ ⣰⣿⠛⣻⣧⡀            ⢀⣼⣟⠛⣿⣆ ⣴⣟⠛⣻⣦
         ⣼⠷⠿⠷⠿⠾⠷⠿⠾⠷⠿⠾⣷⡀          ⢀⣾⠷⠿⠾⠷⠿⠾⠷⠿⠾⠿⠿⣧
       ⢀⣾⣿⣧         ⣰⣿⣷⡄        ⢠⣾⣿⣆         ⣼⣿⣷⡀
      ⢀⣾⣧⣀⣾⣷⡀      ⣼⢿⡄⣰⢿⣄      ⣠⡿⣆⢠⡿⣧      ⢀⣾⣷⣀⣼⢷⡀
     ⢠⣿⡛⠛⠛⠛⢛⣷⡄   ⢀⣼⡟⠛⠛⠛⠛⣿⣆    ⣰⣿⠛⠛⠛⠛⢻⣧⡀   ⢀⣾⡛⠛⠛⠛⢛⣿⡄
    ⣠⡿⠿⢷⡀ ⢠⡿⠿⢿⡄ ⢀⣾⠿⢿⣆  ⣼⠿⠿⣦  ⣴⠿⠿⣧⡀ ⣰⡿⠿⣷⡀ ⢠⡿⠿⢷⡄ ⢀⡾⠿⢿⣄
   ⣰⣟⣷⣴⣿⣿⣤⣿⣿⣤⣿⣿⣦⣾⣿⣆⣾⣻⣦⣾⣿⣧⣼⣿⣧⣼⣿⣧⣼⣿⣷⣴⣟⣷⣰⣿⣷⣴⣿⣿⣤⣿⣿⣤⣿⣿⣦⣾⣻⣆
   ⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉⠉
```

## Checks

Desktop package (the repository root):

```sh
blood check
blood test
blood lint
blood build desktop.main -o /tmp/chaos-garden-ui
```

Terminal package:

```sh
cd terminal
blood check
blood test
blood lint
blood build garden.main -o /tmp/chaos-garden
```

The desktop tests exercise point ordering, target colors, draft and Apply state,
Step and scan seeks, playback timing, cooling while paused, clean resets, the
stage fit, the triangle mesh, and the headless UI controls. The desktop
interaction recording was captured under X11 with a software Vulkan driver.

The terminal program lives in [terminal/src/garden.blood](terminal/src/garden.blood)
and [terminal/src/garden_ifs.blood](terminal/src/garden_ifs.blood). The native
window lives in [src/desktop.blood](src/desktop.blood) and
[src/ifs.blood](src/ifs.blood). The terminal manifest grants only environment and
standard-output access; the root desktop manifest adds the `ui` dependency and
the native callback allowance.

## License

Licensed under either of:

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE))
- MIT license ([LICENSE-MIT](LICENSE-MIT))

at your option.

`SPDX-License-Identifier: MIT OR Apache-2.0`
