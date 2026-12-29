# Chaos Garden

Chaos Garden is a Blood program that draws fractals from a chaotic point walk. It
repeatedly pushes a point through a weighted set of affine maps and plots where
it lands. Enough points reveal the attractor.

The project has two front ends:

- A native desktop window, built with Blood's `ui` library.
- A terminal renderer, built with the Blood standard library.

Both render a Barnsley fern and a Sierpinski triangle.

![Chaos Garden desktop window](docs/chaos-garden-ui.png)

## Native window

From the repository root:

```sh
./garden-ui
```

The project's local flake takes the Blood flake as input and adds the UI
toolchain. Direnv loads it through `.envrc`; it can also be entered with
`nix develop`. The environment supplies Blood, the native UI libraries, the
compiler wrapper needed for the C host, and Vulkan drivers for headless or
software use. The window needs a graphical session with a working Vulkan driver.

The launcher enters the local flake if the devshell is not active. In an active
devshell, `cd desktop && blood run` opens the same window.

The launcher forwards other Blood commands to the same shell:

```sh
./garden-ui check
./garden-ui test
./garden-ui lint
./garden-ui build desktop.main -o /tmp/chaos-garden-ui
```

### Controls

| Input | Effect |
|---|---|
| `Fern` / `Sierpinski` or `1` / `2` | Choose the attractor |
| Seed field | Type a whole number for the point walk and palette |
| `New seed` or `R` | Advance the seed by one |
| Detail slider | Set points from 40,000 to 400,000 in steps of 20,000 |

The window starts on the fern with seed 7 and 200,000 points. Invalid seed text
shows "Enter a whole number" and keeps the previous walk. Changing the shape,
seed, or detail resamples the grid and recolors the mesh from the seed's palette.
The window draws a still image; this pass has no animation, pan or zoom, save, or
export.

### Build notes

The terminal package has no native dependencies. The desktop package depends on
the `ui` package and its C host, so it lives in `desktop/` as a separate package.
Blood dependencies apply to a whole package; keeping the window separate keeps
the terminal package free of native dependencies. Both packages contain the
attractor definitions, so keep `src/garden_ifs.blood` and
`desktop/src/ifs.blood` in sync.

Blood's native-link check permits dependency headers only under the package root,
the compiler prefix, or selected system directories. Nix Clang resolves its own
headers outside that prefix. `tools/ui.nix` builds a `BLOOD_CC` wrapper that
copies the required headers into one prefix and links the UI libraries. The local
flake imports that file and keeps the rest of the Blood devshell.

The flake targets x86_64 Linux and points its Blood input at
`/home/nilirad/dev/flakes/blood`; update that path if the checkout moves. Nix
flakes read tracked files, so keep `flake.nix`, `flake.lock`, and `tools/ui.nix`
committed. The environment uses the host Vulkan drivers in
`/run/opengl-driver/share/vulkan/icd.d` when no `VK_ICD_FILENAMES` or
`VK_DRIVER_FILES` is set, and falls back to Mesa's drivers otherwise. Set either
variable before `./garden-ui` to choose a driver.

## Terminal renderer

From the repository root:

```sh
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
for the triangle. It draws two triangles for every occupied cell and leaves empty
cells transparent. It rebuilds the mesh when the shape, seed, or point count
changes.

## Project layout

| Path | Role |
|---|---|
| `src/garden.blood` | Terminal entry, CLI, and braille renderer |
| `src/garden_ifs.blood` | Attractor definitions and sampling for the terminal package |
| `src/garden_tests.blood` | Terminal tests |
| `desktop/src/desktop.blood` | Native window, state, mesh, and event handling |
| `desktop/src/ifs.blood` | Attractor definitions and sampling for the desktop package |
| `desktop/src/desktop_tests.blood` | Headless UI and mesh tests |
| `flake.nix` | Local devshell: the Blood devshell plus the UI toolchain |
| `flake.lock` | Pinned Blood flake input and its nixpkgs pin |
| `tools/ui.nix` | UI toolchain and `BLOOD_CC` wrapper imported by the flake |
| `garden-ui` | UI launcher; uses the active devshell or enters the local flake |
| `docs/chaos-garden-ui.png` | Window screenshot |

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

Terminal package:

```sh
blood check
blood test
blood lint
blood build garden.main -o /tmp/chaos-garden
```

Desktop package, through the launcher:

```sh
./garden-ui check
./garden-ui test
./garden-ui lint
./garden-ui build desktop.main -o /tmp/chaos-garden-ui
```

The desktop tests exercise the state transitions, the stage fit, the triangle
mesh, and a headless UI scene. The window screenshot was captured under X11 with
a software Vulkan driver.

The terminal program lives in [src/garden.blood](src/garden.blood) and
[src/garden_ifs.blood](src/garden_ifs.blood). The native window lives in
[desktop/src/desktop.blood](desktop/src/desktop.blood) and
[desktop/src/ifs.blood](desktop/src/ifs.blood). The terminal manifest grants only
environment and standard-output access; the desktop manifest adds the `ui`
dependency and the native callback allowance.
