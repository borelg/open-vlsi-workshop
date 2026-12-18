# Open VLSI Workshop — Design

Date: 2026-12-16
Status: draft for approval
Upstream reference: https://github.com/borelg/Open-Source-VLSI-Toolchain-Installer
(clone at `/project/vlsi-installer`, reference only, not part of the deliverable)

## Intent and why

Convert the upstream click-through, build-from-source VLSI installer into a
ready-to-use Canonical Workshop: one declarative definition that gives a user a
complete open-source analog/custom-IC design environment (schematic capture,
simulation, layout, DRC, LVS) on the Sky130 PDK, with GUI windows appearing on
the host desktop. The "install the toolchain" step disappears entirely.

User decisions (from brainstorming):
- **Path A — apt-first hybrid** for tool installation (not a faithful
  source-build port).
- **`desktop` interface plug** for GUI passthrough (native host display; no
  noVNC/browser fallback in this iteration).

## Goals

1. `workshop launch` on a fresh Ubuntu/WSL host produces a working toolchain
   with no manual build steps.
2. GUI tools (Xschem, Magic, GAW) display on the host desktop after a one-time
   `workshop connect`.
3. A bundled Sky130 inverter demo exercises the full flow: simulate, DRC, LVS.
4. Named workshop actions make the flow runnable without memorizing EDA
   command lines.
5. Environment updates stay transactional (Workshop SDK hooks + rollback).

## Non-goals

- Digital flow (Yosys/OpenLane/place-and-route) — analog/custom-IC only, as upstream.
- noVNC/browser desktop fallback — deferred; may be added later via `tunnel`.
- GPU acceleration (`gpu` interface) — these tools are 2D X11; not needed.
- Tracking upstream git HEAD versions — distro-stable versions accepted.
- Keeping the tkinter installer GUI — the workshop definition replaces it.

## Constraints

- Base: `ubuntu@24.04` (matches upstream target; apt packages verified present
  in noble/universe: `magic` 8.3.105, `xschem` 3.4.4, `ngspice` 42,
  `netgen-lvs` 1.5.133).
- GAW is not packaged → compiled from source (small, per upstream recipe).
- Sky130 PDK not packaged → prebuilt via `volare` (efabless PDK version
  manager, pip) instead of building `open_pdks` from source. Pin a known-good
  version; builder verifies availability and exact CLI flags.
- Workshop runs on the **host**; the CLI is not available inside this
  container. Hooks are plain bash and can be executed/verified directly here
  (this container is Ubuntu 24.04 with passwordless sudo, 12 cores, 61 GB RAM,
  ~66 GB free disk).
- **No display resources in this container** (detected: `$DISPLAY` empty, no
  `/tmp/.X11-unix`, no `/dev/dri`). The `desktop` plug wiring is verified
  against Workshop's documented schema only; live passthrough must be verified
  by the user on a host with a display. Headless GUI smoke tests use Xvfb.
  This gap is reported, never silently papered over.
- Workshop facts (researched, sources in canonical/workshop docs):
  - Sketch SDKs live at `.workshop/<name>/sdk.yaml` + `hooks/`; only `name`
    required; `plugs` supported; no `parts`/`platforms`.
  - `setup-base` hook runs as root at install/revision change; apt installs
    belong there. `check-health` hook exists for health checks.
  - `desktop` interface proxies host X11/Wayland sockets and sets
    `$DISPLAY`/`$WAYLAND_DISPLAY`; connected manually:
    `workshop connect <workshop>/<sdk>:desktop`.
  - Actions: top-level `actions:` map of bash scripts, run via
    `workshop run -- <action>`; they wait for completion (not for services).

## Approaches considered

**Tools.**
- A (picked): apt for Magic/Xschem/Ngspice/Netgen, source-build GAW, prebuilt
  Sky130 via volare. Minutes to launch, reproducible, small disk footprint,
  transactional updates. Trade-off: distro versions lag upstream HEAD.
- B (rejected): faithful port of upstream source builds. Newest versions but
  30–60+ min fragile builds; fights the ready-to-use promise.

**GUI.**
- 1 (picked): `desktop` plug. Native windows, best performance, zero extra
  software; requires a host display (user accepted).
- 2 (deferred): Xvfb + noVNC via `tunnel` for headless/WSL hosts. Not built
  now; noted as future work.

## The design

### Repository layout (deliverable = `/project` root)

```
workshop.yaml                  # workshop definition: sdks + actions
.workshop/vlsi/
  sdk.yaml                     # name: vlsi; plugs: desktop
  hooks/
    setup-base                 # root: apt, GAW build, volare PDK, profile env
    check-health               # verify tools + PDK present
demo/                          # Sky130 inverter example project
  README.md                    # walkthrough: sim -> DRC -> LVS
  schematics/                  # xschem: inverter + testbench
  layout/                      # magic: inverter .mag
  scripts/                     # sim.sh, drc.sh, lvs.sh (batch, non-interactive)
docs/squad/specs/              # this design + implementation plan
README.md                      # user journey (launch, connect, shell, actions)
```

`vlsi-installer/` (upstream clone) and `.research-tmp/` are gitignored
reference material, not shipped.

### workshop.yaml

- `name: open-vlsi-workshop`, `base: ubuntu@24.04`
- `sdks:` `opencode` (existing) + local sketch `vlsi`
- `actions:`
  - `sim` — run the demo testbench in ngspice batch mode, print measurements
  - `drc` — magic batch DRC on the demo layout, report violations
  - `lvs` — netgen LVS: layout-extracted netlist vs schematic netlist
  - `check` — drc + lvs + sim in sequence, single pass/fail summary
  - `doctor` — tool versions + PDK presence + display status (`$DISPLAY` set?
    desktop plug connected?) with actionable hints

### SDK: `.workshop/vlsi/`

`sdk.yaml`: `name: vlsi`, `plugs: {desktop: {interface: desktop}}` (exact
schema per Workshop docs; builder confirms against
`docs/reference/definition-files/sdk-definition/` in canonical/workshop).

`hooks/setup-base` (root, idempotent):
1. `apt-get update && apt-get install -y magic xschem ngspice netgen-lvs`
   plus GAW build deps (`git build-essential libgtk-3-dev xterm`), `python3-venv`
   for volare, and `xvfb x11-apps` for headless smoke tests.
2. Build GAW from `StefanSchippers/xschem-gaw` (upstream recipe:
   `./configure && make && make install`), pinned to a commit/tag.
3. Install volare in a venv (e.g. `/opt/volare-venv`), fetch a pinned prebuilt
   Sky130 into a system-wide PDK root (e.g. `/usr/local/share/pdk`, matching
   upstream convention so `sky130A` lands there).
4. Write `/etc/profile.d/vlsi.sh`: `PDK_ROOT`, `PDK=sky130A`, venv bin on PATH
   if needed. No `CAD_ROOT`/`MAGIC_BIN` pollution (upstream's known failure mode).

`hooks/check-health`: `command -v` for magic/xschem/ngspice/netgen/gaw,
`test -d $PDK_ROOT/sky130A`, exit non-zero with a clear message otherwise.

### Demo project

Sky130 inverter: xschem schematic + transient testbench (ngspice, PDK device
models), magic layout, batch scripts for DRC (magic) and LVS (netgen, using
PDK-provided setup). Goal: `workshop run -- check` passes clean on first
launch. Builder may base the demo on known-good references (xschem examples,
open_pdks/volare test material) rather than inventing from scratch. If a
fully LVS-clean hand layout proves disproportionate, fall back to: sim + DRC
clean on the provided layout, LVS script wired and demonstrated on the
schematic netlist against itself — and record the gap honestly.

### User journey (README)

```
git clone <repo> && cd open-vlsi-workshop
workshop launch
workshop connect open-vlsi-workshop/vlsi:desktop   # one-time GUI grant
workshop shell
  xschem demo/schematics/inv_tb.sch &              # window on host desktop
  magic demo/layout/inv.mag &
workshop run -- check                              # sim + DRC + LVS, headless
workshop run -- doctor                             # environment health
```

## Verification plan

Inside this container (no workshop CLI, no display):
1. Execute `setup-base` directly; assert all five tools + PDK present
   (`check-health` passes).
2. `workshop run` actions are plain bash: run `sim`, `drc`, `lvs`, `check`
   scripts directly; require clean results (or the documented fallback).
3. Headless GUI smoke: launch xschem/magic/gaw under `xvfb-run`, confirm they
   start and stay alive, capture a screenshot as evidence.
4. `doctor` reports the missing display honestly in this container.
5. Schema-level review of `workshop.yaml`/`sdk.yaml`/plugs against Workshop
   docs (critic). Live `workshop launch` + `connect` + host windows: user-side
   verification, listed as a known gap.

## Left to the builder

- Exact pinned versions: volare sky130 build, GAW commit.
- Exact volare CLI flags/venv layout, PDK root path details.
- Demo circuit specifics and script implementation.
- Whether `check-health` needs a `setup-project` companion (only if hooks
  require project-side state; default: no).

## Calls made by squad-lead (not user decisions)

- Git-init `/project` as the deliverable repo; gitignore the upstream clone
  and research temp dir.
- Keep `opencode` SDK alongside `vlsi`. *(Reversed 2026-12-18 by the user: removed for the public release; the definition ships only `project-vlsi`.)*
- System-wide PDK root under `/usr/local/share/pdk` (upstream convention).
- Xvfb installed for headless verification only, not as a user-facing fallback.

## Rulings after builder check (squad-lead calls)

1. **PDK fetch failure policy:** primary path stays volare prebuilt (pinned).
   If the prebuilt fetch fails, `setup-base` automatically falls back to the
   upstream `open_pdks` source build (sky130A only) and logs which path ran.
   Path A's minutes-to-launch promise holds for the normal case; the fallback
   trades time for robustness. Note: efabless is defunct; volare upstream moved
   to chipfoundry/volare — implementer must verify the download path
   end-to-end and pin/install accordingly.
2. **Distro versions vs clean demo:** Path A holds. If an apt version blocks a
   clean `check`, prefer fixing demo/PDK setup files; exception-building a
   single tool from source is the last resort and must be documented in the
   README with the reason. No silent relaxation of the clean-check goal.

## User decisions after builder check

- **WSL: best-effort.** Primary target is Ubuntu desktop users. WSL gets a
  README caveat (known upstream desktop-passthrough bug, microsoft/WSL#12436);
  no workarounds or noVNC fallback pulled into scope. Approved 2026-12-16.

## Errata (post-approval, schema-verified)

- Local SDK must be referenced as `project-vlsi` in workshop.yaml (Workshop docs: `project-<NAME>` resolves `.workshop/<NAME>/`; bare names resolve to the Store). Correction (live, 2026-12-18): the SDK still registers as `vlsi`, so the connect target is `open-vlsi-workshop/vlsi:desktop`.
- Disk guard default lowered 15→8 GB: this container's root fs has 12 GB free; prebuilt Sky130 needs ~4 GB.
- apt `netgen-lvs` ships `/usr/bin/netgen-lvs`; hook symlinks `/usr/local/bin/netgen`.

## Live verification on a real host (2026-12-18)

Run against Workshop 0.9.11 on an Ubuntu 26.04 host with a Wayland session,
using a fresh workshop launched from a clean clone of `main`:

- `workshop launch` from scratch: OK (5m23s); setup-base + check-health pass,
  volare prebuilt sky130 path taken.
- Desktop plug: the connect target is `open-vlsi-workshop/vlsi:desktop` (the
  SDK registers as `vlsi`, not `project-vlsi`; the old command fails with
  "SDK has no plug named desktop"). After connecting, `$DISPLAY`,
  `$WAYLAND_DISPLAY` and both sockets appear inside the workshop.
- Xschem and Magic windows mapped on the host display; GAW process started
  (GTK, likely a native Wayland window, not visible in the X11 tree).
- `workshop run -- sim` (Task 3): SIM PASS.
- `tests/test_edge_yaml.sh` needs the gitignored `.research-tmp/` schema files,
  so it fails in a clean clone; passes when they are present.

### Tasks 4–6 (2026-12-18)

- **Deviation from Path A — Magic is built from source.** Noble's apt
  `magic` 8.3.105 cannot load the pinned sky130A techfile ("Magic version
  8.3.411 is required"), so DRC/LVS were impossible with it. `setup-base` now
  removes the apt package and builds Magic 8.3.489 (`50f44d50`, Aug 2024, the
  PDK build's era) from source, pinned with a marker like GAW (~2 min).
  Netgen 1.5.133 from apt works with the PDK setup and stays on apt.
- `workshop refresh` with the new hook: OK (5m29s); apt magic removed,
  8.3.489 built, re-run over existing state clean; desktop connection kept.
- `workshop run -- check`: DRC PASS (0 violations, `drc(full)`; flattened
  cross-check also 0), LVS PASS (`Circuits match uniquely.`), SIM PASS.
  Negative controls in the suite: a planted metal1 sliver fails DRC, a
  planted in/out short fails LVS.
- `workshop run -- doctor`: DOCTOR OK with display detected.
- Full suite inside the workshop: 92 tests, 0 failed.
- GAW window confirmed by the user on the host; Magic 8.3.489 opens
  `inv.mag` as a host window.
- Still unverified: Xschem's GUI Simulate button (README points users to
  `workshop run -- sim`); WSL.

## Release decisions (2026-12-18, user)

- `opencode` SDK removed from `workshop.yaml`: public users get only the VLSI SDK
  and no host mount of an opencode config.
- License: GPL-3.0, matching the upstream installer. Apache-2.0 PDK-derived demo
  parts (inverter schematic adapted from `not.sch`, generated device cells) keep
  their attribution in `demo/README.md`.
