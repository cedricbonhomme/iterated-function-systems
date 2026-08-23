# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

An OCaml project that draws fractals using Iterated Function Systems (IFS), rendered with the OCaml `graphics` library. It is packaged with dune as the `ifs-fractals` opam package: a library (`lib/`, module `Ifs_fractals`), a command-line executable (`bin/`), a test suite (`test/`) and a documentation page (`doc/`). There is no lint setup.

## Building and running

Dependencies (one-time setup): `opam install dune graphics ocamlfind`, then `eval $(opam env)`.

- `dune build` — builds the library, the executable, and regenerates `ifs-fractals.opam` from `dune-project`.
- `dune exec -- ifs-fractals lace` — draws a fractal (requires a graphical display). Also `--list`, `-n N` to override the iteration count, and `-o FILE` (plus optional `-s WxH`) to render a PNG headlessly instead — use that to test rendering without a display.
- `dune build @doc` — builds the API documentation with odoc (`opam install odoc` first), into `_build/default/_doc/_html/index.html`. This is what ocaml.org publishes at <https://ocaml.org/p/ifs-fractals> for each release; the page there is rebuilt from the released tarball, so improvements only show up once a version reaches opam.
- `dune test` — runs the test suite (493 checks). It needs no display and runs in a twentieth of a second.
- Historical toplevel workflow, from the repo root: `ocaml`, then `#use "ifs_fractals.ml";;` and `draw barnsley 200000;;`. The root `ifs_fractals.ml` is only a loader: it `#mod_use`s `lib/fractals.ml` (so the module `Fractals` exists) then `#use`s `lib/ifs_fractals.ml`, and opens the Graphics window. Loading `lib/ifs_fractals.ml` on its own fails — it starts with `include Fractals`.

## Code structure

The library is two files, both kept directive-free so they work compiled and in a toplevel alike:

`lib/fractals.ml` (module `Fractals`) holds only data — the core types and the predefined fractals. `lib/ifs_fractals.ml` (module `Ifs_fractals`, the library's entry point) starts with `include Fractals`, re-exporting all of it, and adds every algorithm. Because dune wraps the library, `Fractals` is reachable from outside only through that `include`; keep it.

- `point`, `transfo`, `ifs` — core types, defined in `fractals.ml`. A `transfo` is one affine map: `pb` is the *cumulative* probability threshold (the last transform in a list must have `pb = 1.0`) and `kf` is a 6-element array `[|a; b; c; d; e; f|]` encoding `x' = a*x + b*y + c`, `y' = d*x + e*y + f`. An `ifs` bundles the viewport origin `po`, viewport size `sz`, and the transform list `lt`.
- `iterate fs n plot` — the chaos game: iterates from `{x=1.0; y=1.0}`, picking a transform per step via `Random.float` against the cumulative `pb` thresholds, and hands every point to `plot`.
- `draw fs n` — runs the chaos game into the 400x640 Graphics window (opened lazily on first draw, or explicitly with `init ()`), and returns with the window still open. `show fs n` draws, waits for a keypress, then closes: the graphics library only handles events (including the window manager's close button) while inside an event call, so a bare `draw` leaves an unclosable window. `window_open ()` probes the library instead of caching a flag, so `draw` reopens a window that was closed behind its back.
- `render ?width ?height fs n` — runs it into an off-screen array of per-pixel hit counts; `save_png ?width ?height ?color fs n file` writes it as an 8-bit PNG (self-contained writer using stored deflate blocks — needs no display and no image library). Default is black-on-white; `~color:true` maps hit counts through `density_ramp` on a log scale.
- 3D: `point3`, `transfo3` (12-element `kf3`, the file's own order: 3x3 matrix then translation), `ifs3` (`lt3` only — no viewport, since it depends on the view). `iterate3` plays the chaos game in space and `project ?yaw ?pitch` flattens each point; the maps themselves must never be flattened, as each mixes all three coordinates. `source`/`source3` turn either kind into a stream of plane points, which `accumulate`, `viewport` and `encode` then share. `fit3` gives a per-view viewport. `system = Flat of ifs | Solid of ifs3`, handled by `draw_system`, `show_system` and `save_png_system` (all `?yaw ?pitch`).
- `load_fractint ?samples ?margin ?aspect file` / `parse_fractint` — read Fractint `.ifs` files, returning `(name, system)` pairs. Note the coefficient order differs from `kf`: a file's `a b c d e f` maps to `[|a; b; e; c; d; f|]`. Plain weights become cumulative `pb` thresholds (weighted by `|det|` when the file gives none), and `fit ?samples ?margin ?aspect fs` derives the viewport by sampling the attractor, since the format has none. Errors raise `Ifs_error`. Entries whose rows are 12+ numbers become `Solid`, the `(3D)` marker being stripped from the name; mixing arities in one entry is an error. `example/classics.ifs` is a sample file, including a 3D one.
- Predefined `ifs` values (all in `fractals.ml`): `barnsley`, `sierpinski`, `dragon`, `coral`, `tree`, `star`, `zigzag`, `crystal`, `binary`, `galaxy`, `koch`, `maple`, `fiddlehead`, `sunflower`, `lace`, `vegvisir` — all listed in `all` (name, ifs, recommended iterations). To add a fractal, define a new `ifs` record in `fractals.ml` following the same pattern (cumulative probabilities ending at 1.0, viewport chosen to frame the attractor), add it to `all`, and mention it in the README's "Available fractals" list. Beware the coefficient order when copying numbers from a Fractint table: `sierpinski` and `koch` were pasted without reordering and drew, respectively, nothing at all and a speck, from the 2010 import until 2026-08-15.

`test/test_ifs_fractals.ml` is the whole suite, in the style of the rest: no test framework and no new dependency, just a `check name bool` counter that prints its failures and exits non-zero. It covers the affine maps, the projection, the chaos game, the framing, the Fractint parser and its errors, and the PNG writer — whose output it decodes (chunks, CRCs, stored deflate blocks, scanlines) rather than trusting. Nothing in it opens a window. The seed is fixed so failures reproduce; the few statistical bounds (how many pixels a fractal lights up) are deliberately loose, and the suite is checked against several seeds when they change. Two properties are stated geometrically rather than by golden image: the Sierpinski attractor fills its triangle and avoids the central hole, and the Koch curve stays inside the triangle over its endpoints — this is what catches a fractal defined with the coefficients in the wrong order. `.github/workflows/tests.yml` runs the same suite on OCaml 4.14 and 5.3, then repeats the build the way opam does it (`dune build -p ifs-fractals @install @runtest`).

`lib/ifs_fractals.mli` is the public API and where the documentation
lives: the implementation files keep their `(* ... *)` notes, the
interface carries the `(** ... *)` comments odoc reads. It hides the
internals of the PNG writer and of the Fractint reader, so a new value
in `ifs_fractals.ml` is invisible until it is declared there — including
to `test/`, which does reach into `image`, `image3`, `project`, `area`,
`volume`, `crc32` and `adler32`, all exported for that reason. The
toplevel workflow ignores the `.mli` (`#use` does not apply it), so the
root loader still sees everything.

`doc/index.mld` is the package's landing page, in odoc markup, built by
the `(documentation)` stanza in `doc/dune`. Mind that a `{[ ... ]}` code
block ends at the first `]}`, which an OCaml record full of arrays will
otherwise produce (`|]}`); the example there is spaced out to avoid it.

`ifs-fractals.opam` is generated — edit `dune-project`, not the opam file.
