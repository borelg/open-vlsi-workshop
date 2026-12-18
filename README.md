# Open VLSI Workshop

A ready-to-use open-source analog/custom-IC design environment on the
SkyWater **Sky130** PDK, packaged as a [Canonical Workshop](https://github.com/canonical/workshop).
One `workshop launch` gives you schematic capture, simulation, layout, DRC and
LVS, with GUI windows on your desktop. There is nothing to build or configure
by hand.

| Tool | Role | Source |
|---|---|---|
| Xschem 3.4.4 | schematic capture | Ubuntu 24.04 apt |
| Ngspice 42 | simulation | Ubuntu 24.04 apt |
| Magic 8.3.489 | layout, DRC, extraction | built from source, pinned (apt's 8.3.105 is too old for the PDK) |
| Netgen 1.5.133 | LVS | Ubuntu 24.04 apt |
| GAW | waveform viewer | built from source, pinned |
| Sky130A PDK | process data | volare prebuilt `0fe599b2` (falls back to an `open_pdks` source build) |

Based on [borelg/Open-Source-VLSI-Toolchain-Installer](https://github.com/borelg/Open-Source-VLSI-Toolchain-Installer);
this workshop replaces its click-through, build-everything installer.

## Requirements

- Ubuntu desktop host with the `workshop` CLI (`sudo snap install workshop --classic`)
- ~8 GB free disk (the PDK alone is ~4 GB), network access during launch
- A graphical session (X11 or Wayland) for the GUI tools; the headless actions
  work without one

## Quick start

```bash
git clone <this-repo> open-vlsi-workshop && cd open-vlsi-workshop
workshop launch                                     # ~5 min: tools, Magic + GAW builds, PDK
workshop connect open-vlsi-workshop/vlsi:desktop    # one-time: allow GUI windows
workshop run -- check                               # sim + DRC + LVS of the demo inverter
```

`workshop launch` prints nothing until it finishes. To watch progress from
another terminal, run `workshop changes` and then `workshop tasks <id>`.

Then work inside the workshop:

```bash
workshop shell
cd demo                                                                     # run the GUIs from here
xschem -b schematics/inv_tb.sch &                                           # schematic
magic -rcfile $PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc layout/inv.mag &   # layout
gaw &                                                                       # waveforms
```

- Run `cd demo` on its own line, not as `cd demo && xschem ... &`: the `&`
  backgrounds the whole line, so your shell would stay in `/project`, Magic
  would not find `layout/inv.mag` and would open an empty cell.
- Xschem reads `./xschemrc`, so start it from `demo/`. `demo/xschemrc` loads
  the Sky130 symbols and the demo's own symbols.
- `-b` detaches Xschem from the terminal. Without it, a backgrounded Xschem
  is suspended (`Stopped`) because it tries to read console input.

## Actions

| Command | What it does |
|---|---|
| `workshop run -- sim` | Netlists the inverter testbench, runs ngspice, checks the output levels |
| `workshop run -- drc` | Full Sky130 DRC of `demo/layout/inv.mag` with Magic |
| `workshop run -- lvs` | Extracts the layout and compares it with the schematic using Netgen |
| `workshop run -- check` | All three, with one `CHECK PASS` / `CHECK FAIL` summary |
| `workshop run -- doctor` | Tool versions, PDK and display status, with fix hints |

Each action prints a `PASS`/`FAIL` verdict and exits non-zero on failure, so
they can be used in scripts and CI. See [demo/README.md](demo/README.md) for
what each step verifies.

## How it is built

- `workshop.yaml`: the workshop (Ubuntu 24.04 base, the `vlsi` SDK, actions).
- `.workshop/vlsi/sdk.yaml`: a local sketch SDK with a `desktop` plug.
- `.workshop/vlsi/hooks/setup-base`: runs as root on launch and refresh.
  It installs the apt packages, builds Magic and GAW at pinned commits,
  fetches the pinned PDK, and writes `/etc/profile.d/vlsi.sh`
  (`PDK_ROOT=/usr/local/share/pdk`, `PDK=sky130A`). It is safe to re-run:
  pinned builds and the PDK are skipped when already present.
- `.workshop/vlsi/hooks/check-health`: reports the workshop unhealthy if a
  tool or the PDK is missing.
- `tests/`: plain-bash test suite (`bash tests/run_all.sh` inside the workshop).

## Troubleshooting

- **GUI windows don't appear**: run `workshop run -- doctor`. If it warns
  about the display, run `workshop connect open-vlsi-workshop/vlsi:desktop` on
  the host, then open a new `workshop shell`.
- **A tool or the PDK is missing**: run `workshop refresh` to re-run setup.
- **Low disk**: setup stops before the PDK download if less than 8 GB is free.

## WSL

WSL is best-effort. The headless actions work, but desktop passthrough is
affected by a known upstream bug ([microsoft/WSL#12436](https://github.com/microsoft/WSL/issues/12436)),
so GUI windows may not appear.

## Removing

```bash
workshop remove open-vlsi-workshop
```
