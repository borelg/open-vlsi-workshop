# Open VLSI Workshop Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use the coding-squad skill to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship a Canonical Workshop definition (SDK + hooks + actions + demo) that gives Ubuntu users a ready-to-use Sky130 analog VLSI environment with GUI passthrough via the `desktop` plug.

**Architecture:** Local sketch SDK `.workshop/vlsi/` installs tools in its root `setup-base` hook (apt for Magic/Xschem/Ngspice/Netgen, source build for GAW, volare prebuilt Sky130 with open_pdks source fallback). Workshop actions are thin wrappers over self-contained bash scripts in `demo/scripts/` and `scripts/`, so everything is testable headlessly inside this container without the workshop CLI.

**Tech Stack:** bash, Ubuntu 24.04 apt, Workshop SDK hooks (sdkcraft sketch), volare (pip venv), ngspice/magic/netgen/xschem batch modes, Xvfb for GUI smoke tests. Plain-bash test harness under `tests/`.

**Spec:** `docs/squad/specs/2026-12-16-open-vlsi-workshop-design.md` — read it; the plan argues from it.

## Global Constraints

- Base `ubuntu@24.04`; workshop name `open-vlsi-workshop`; keep existing `opencode` SDK.
- apt packages: `magic xschem ngspice netgen-lvs` (binary names: magic, xschem, ngspice, netgen, gaw).
- GAW source: `StefanSchippers/xschem-gaw`, pinned commit/tag recorded in the hook.
- PDK: volare prebuilt sky130, pinned version; `PDK_ROOT=/usr/local/share/pdk`, `PDK=sky130A`; on fetch failure fall back to open_pdks source build (`--enable-sky130-pdk`), logging which path ran.
- Env via `/etc/profile.d/vlsi.sh`; never set `CAD_ROOT` or `MAGIC_BIN`.
- Every script resolves repo root from its own path (`BASH_SOURCE`), and sources `/etc/profile.d/vlsi.sh` if present — must work under `env -i PATH=/usr/bin:/bin`.
- `setup-base` requires root: if `EUID != 0`, exit 1 with "must run as root (workshop runs this hook automatically)". Idempotent: safe to re-run; skip work already done.
- Disk guard: before PDK fetch, require >= 8 GB free (ruling: root fs here has 12 GB; prebuilt PDK needs ~4 GB) on target filesystem, else exit 1 with a clear message.
- Tests: `bash tests/run_all.sh` runs every `tests/test_*.sh`; each uses `tests/lib.sh`; exit non-zero on any failure. Suite must be cheap on re-run (hooks idempotent).
- No display in this container: never stub/fake GUI success; Xvfb smoke only; live passthrough is a user-side gap.
- WSL is best-effort: README caveat only (microsoft/WSL#12436).
- Commit after each task; stage only that task's files. Reference dirs `vlsi-installer/`, `.research-tmp/` stay gitignored.
- Workshop schema ground truth: `/project/.research-tmp/workshop/docs/` (definition-files, interfaces/desktop-interface, runtime-hooks).

## Review Focus

- Re-run/`workshop refresh`: second `setup-base` run stays green and changes nothing material → Task 1 idempotency test.
- Actions invoked without a login shell (no profile sourced): sim/drc/lvs still work → `env -i` tests in Tasks 3–5.
- Headless host / unconnected desktop plug: `doctor` reports missing display honestly with the exact `workshop connect` hint, exit code reflects tools+PDK only → Task 6 test.
- Prebuilt PDK fetch failure: fallback branch triggers and is logged → Task 2 stub-volare test (full source-build path is critic-inspected; running it in-suite is too slow — recorded gap).
- Non-root manual invocation: clear error, no partial install → Task 1 test.
- Nearly-full disk: clear error before any PDK download → Task 2 guard test (stub `df` or threshold override env `VLSI_MIN_FREE_GB`).

---

### Task 1: SDK skeleton + core tools (apt + GAW)

**Files:**
- Create: `.workshop/vlsi/sdk.yaml`, `.workshop/vlsi/hooks/setup-base`, `.workshop/vlsi/hooks/check-health`, `tests/lib.sh`, `tests/run_all.sh`, `tests/test_tools.sh`, `tests/test_gui_smoke.sh`
- Modify: `workshop.yaml` (add `project-vlsi` SDK entry (docs: project- prefix resolves .workshop/vlsi/) alongside `opencode`)

**Interfaces:**
- Produces: `check-health` (exit 0 iff all five binaries on PATH; prints missing list otherwise); `/etc/profile.d/vlsi.sh` exporting `PDK_ROOT=/usr/local/share/pdk`, `PDK=sky130A`; `tests/lib.sh` providing `check "<desc>" <cmd...>` (runs cmd, records pass/fail, prints one line) and `finish` (prints summary, exits non-zero if any failed).
- Consumes: nothing.

- [ ] **Step 1: Write failing tests.** `tests/test_tools.sh`: source lib; `check "check-health passes" bash .workshop/vlsi/hooks/check-health`; `check "magic" command -v magic`; same for xschem, ngspice, netgen, gaw; `check "profile env" test -f /etc/profile.d/vlsi.sh`; `check "non-root refused" bash -c '! bash .workshop/vlsi/hooks/setup-base'` (run as non-root; expect refusal). `tests/test_gui_smoke.sh`: for each of xschem, magic, gaw: `check "<tool> starts under Xvfb" bash -c 'timeout -s KILL 8 xvfb-run -a <tool> >/dev/null 2>&1; rc=$?; [ $rc -eq 124 ] || [ $rc -eq 137 ]'` (killed-by-timeout = stayed alive = pass). `tests/run_all.sh` loops `tests/test_*.sh`, aggregates exit codes.
- [ ] **Step 2: Run suite, verify it fails.** `bash tests/run_all.sh` → FAIL (tools/hooks absent).
- [ ] **Step 3: Implement.** `sdk.yaml`: `name: vlsi` + desktop plug — copy exact plug syntax from the Workshop docs (sdk-definition / workshop-definition / desktop-interface pages in `.research-tmp/workshop/docs/`). `setup-base`: root guard; `apt-get update`; `apt-get install -y magic xschem ngspice netgen-lvs git build-essential libgtk-3-dev xterm python3-venv xvfb x11-apps`; GAW: clone repo at pinned ref into `/usr/local/src/xschem-gaw` (skip if `command -v gaw` and pin marker file matches), `./configure && make -j$(nproc) && make install`; write `/etc/profile.d/vlsi.sh`. `check-health` per interface. Add `- name: project-vlsi` to `workshop.yaml` sdks (local sketch reference syntax per docs).
- [ ] **Step 4: Run suite, verify pass.** `bash tests/run_all.sh` → PASS. Then `sudo bash .workshop/vlsi/hooks/setup-base` a second time, suite again → PASS (idempotency).
- [ ] **Step 5: Commit.** `git add .workshop workshop.yaml tests && git commit -m "feat: vlsi SDK skeleton, apt tools, GAW build, health check"`

### Task 2: Sky130 PDK via volare (+ source fallback)

**Files:**
- Modify: `.workshop/vlsi/hooks/setup-base`, `.workshop/vlsi/hooks/check-health`
- Create: `tests/test_pdk.sh`

**Interfaces:**
- Consumes: Task 1 hook structure, `PDK_ROOT`/`PDK` env, `tests/lib.sh`.
- Produces: `$PDK_ROOT/sky130A` populated (magic tech, netgen setup, xschem symbols, ngspice models); `check-health` additionally requires `test -d $PDK_ROOT/sky130A`; log line `PDK: prebuilt fetch failed, falling back to source build` on fallback; env override `VLSI_MIN_FREE_GB` for the disk guard (default 8); the guard runs at the start of the PDK stage even when the PDK is already installed. Test seam: setting `VLSI_VOLARE_BIN` forces a prebuilt fetch attempt even when the PDK is present, and on failure logs the fallback line then exits 1 WITHOUT starting the source build (keeps the suite fast); only the production path (no override) proceeds into the source build.

- [ ] **Step 1: Write failing test.** `tests/test_pdk.sh`: `check "PDK dir" test -d /usr/local/share/pdk/sky130A`; `check "magic tech" test -d /usr/local/share/pdk/sky130A/libs.tech/magic`; same for `libs.tech/netgen`, `libs.tech/xschem`; `check "spice models" bash -c 'find /usr/local/share/pdk/sky130A/libs.tech -name "*.lib.spice" | grep -q .'`; `check "check-health passes" bash .workshop/vlsi/hooks/check-health`; disk-guard: `check "low-disk refused" bash -c 'VLSI_MIN_FREE_GB=999999 sudo -E bash .workshop/vlsi/hooks/setup-base 2>&1 | grep -qi "free"'` (expect refusal message; guard must run before any download and after tool install so it is reachable). Fallback branch: `check "fallback logged on volare failure" bash -c 'sudo PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin VLSI_VOLARE_BIN=/bin/false timeout 120 bash .workshop/vlsi/hooks/setup-base 2>&1 | grep -q "falling back to source build"'` — hook honors `VLSI_VOLARE_BIN` override (test seam); timeout-bounded, full source build NOT run in-suite.
- [ ] **Step 2: Run, verify fail.** `bash tests/test_pdk.sh` → FAIL (no PDK).
- [ ] **Step 3: Implement.** Verify volare end-to-end first: PyPI `volare` may still point at defunct efabless; upstream moved to `chipfoundry/volare` — if PyPI release cannot fetch, install from chipfoundry git at a pinned ref into `/opt/volare-venv`. Discover exact flags via `volare --help`; enable pinned sky130 build into `$PDK_ROOT`. Record chosen version + install source in the hook. Disk guard at the start of the PDK stage (runs even if PDK present). On prebuilt failure: log the exact fallback line, clone open_pdks, `./configure --enable-sky130-pdk --prefix=/usr/local && make -j$(nproc) && make install` (upstream recipe, sky130A only). Skip fetch entirely if `$PDK_ROOT/sky130A` already populated (idempotency). Extend `check-health`.
- [ ] **Step 4: Run, verify pass.** `bash tests/run_all.sh` → PASS. Re-run suite → PASS, fast (no re-download).
- [ ] **Step 5: Commit.** `git add .workshop tests && git commit -m "feat: Sky130 PDK via volare with source-build fallback"`

### Task 3: Demo schematic + simulation action

**Files:**
- Create: `demo/schematics/inv.sch`, `demo/schematics/inv_tb.sch`, `demo/scripts/sim.sh`, `tests/test_sim.sh`
- Modify: `workshop.yaml` (action `sim`)

**Interfaces:**
- Consumes: PDK paths/env from Task 2; xschem sky130 symbols (`sky130_fd_pr`), ngspice.
- Produces: `demo/scripts/sim.sh` — exit 0 iff transient sim of `inv_tb.sch` passes `.meas` assertions; prints `SIM PASS`/`SIM FAIL`; pin names `in out vdd gnd`; device sizes nfet W=0.42u L=0.15u, pfet W=0.84u L=0.15u (later tasks must match). Action `sim: bash demo/scripts/sim.sh "$@"`.

- [ ] **Step 1: Write failing test.** `tests/test_sim.sh`: `check "sim passes" bash demo/scripts/sim.sh`; `check "sim prints verdict" bash -c 'bash demo/scripts/sim.sh | grep -q "SIM PASS"'`; `check "sim under env -i" env -i PATH=/usr/bin:/bin bash demo/scripts/sim.sh`.
- [ ] **Step 2: Run, verify fail.** `bash tests/test_sim.sh` → FAIL (script absent).
- [ ] **Step 3: Implement.** Build inv.sch (sky130_fd_pr nfet/pfet, pins above) and inv_tb.sch (vdd=1.8V source, pulse input, transient). Discover xschem batch netlist flags from `xschem --help` (netlist-only mode); sim.sh: netlist via xschem batch → `ngspice -b` with `.meas tran` checks: v(out) > 1.6V when in=0 and v(out) < 0.2V when in=1 (sample times chosen from the pulse); exit 0 only if all measures succeed. Netlist/model include paths from `$PDK_ROOT` (discover exact model path from installed PDK; pin it in the script).
- [ ] **Step 4: Run, verify pass.** `bash tests/run_all.sh` → PASS.
- [ ] **Step 5: Commit.** `git add demo workshop.yaml tests && git commit -m "feat: sky130 inverter demo schematic and sim action"`

### Task 4: Demo layout + DRC action

**Files:**
- Create: `demo/layout/inv.mag`, `demo/scripts/drc.sh`, `tests/test_drc.sh`
- Modify: `workshop.yaml` (action `drc`)

**Interfaces:**
- Consumes: Task 3 pin names/sizes; magic sky130A tech from `$PDK_ROOT/sky130A/libs.tech/magic`.
- Produces: `demo/scripts/drc.sh` — exit 0 iff zero DRC violations on `demo/layout/inv.mag`; prints `DRC PASS`/`DRC FAIL` + violation count. Action `drc: bash demo/scripts/drc.sh "$@"`. Layout labels/pins: `in out vdd gnd` (for Task 5 extraction).

- [ ] **Step 1: Write failing test.** `tests/test_drc.sh`: `check "drc clean" bash demo/scripts/drc.sh`; `check "drc verdict" bash -c 'bash demo/scripts/drc.sh | grep -q "DRC PASS"'`; `check "drc under env -i" env -i PATH=/usr/bin:/bin bash demo/scripts/drc.sh`.
- [ ] **Step 2: Run, verify fail.** → FAIL.
- [ ] **Step 3: Implement.** drc.sh: `magic -dnull -noconsole` batch with PDK tech file (discover exact `.tech`/`.magicrc` path under libs.tech/magic), load inv.mag, `drc check`, `drc count` (or `drc why` on failure); exit per count. Author inv.mag: sky130 inverter, same devices/sizes/pins as schematic, DRC-clean (iterate with magic batch until zero violations; use `drc why` to fix).
- [ ] **Step 4: Run, verify pass.** `bash tests/run_all.sh` → PASS.
- [ ] **Step 5: Commit.** `git add demo workshop.yaml tests && git commit -m "feat: sky130 inverter layout and drc action"`

### Task 5: LVS + combined check action

**Files:**
- Create: `demo/scripts/lvs.sh`, `tests/test_lvs.sh`
- Modify: `workshop.yaml` (actions `lvs`, `check`)

**Interfaces:**
- Consumes: Tasks 3–4 artifacts (matching pins/sizes); netgen sky130A setup under `$PDK_ROOT/sky130A/libs.tech/netgen`.
- Produces: `demo/scripts/lvs.sh` — exit 0 iff netgen reports circuits match; prints `LVS PASS`/`LVS FAIL`. Action `lvs: bash demo/scripts/lvs.sh "$@"`; `check: bash demo/scripts/drc.sh && bash demo/scripts/lvs.sh && bash demo/scripts/sim.sh` with a final `CHECK PASS` echo.

- [ ] **Step 1: Write failing test.** `tests/test_lvs.sh`: `check "lvs matches" bash demo/scripts/lvs.sh`; `check "lvs verdict" bash -c 'bash demo/scripts/lvs.sh | grep -q "LVS PASS"'`; `check "lvs under env -i" env -i PATH=/usr/bin:/bin bash demo/scripts/lvs.sh`; `check "check action chain" bash -c 'bash demo/scripts/drc.sh && bash demo/scripts/lvs.sh && bash demo/scripts/sim.sh'`.
- [ ] **Step 2: Run, verify fail.** → FAIL.
- [ ] **Step 3: Implement.** lvs.sh: magic batch `extract all` + `ext2spice` (LVS mode — discover exact flags from magic docs/help) on inv.mag; xschem LVS netlist of inv.sch (no sources); `netgen -batch lvs` with the PDK setup tcl; exit 0 only on "Circuits match uniquely" (or netgen's equivalent success line — pin the exact string after first run). Fix layout/schematic mismatches until clean; if a mismatch is irreducible with apt versions, apply the spec's last-resort ruling and document it.
- [ ] **Step 4: Run, verify pass.** `bash tests/run_all.sh` → PASS.
- [ ] **Step 5: Commit.** `git add demo workshop.yaml tests && git commit -m "feat: lvs and combined check actions"`

### Task 6: Doctor action + user docs

**Files:**
- Create: `scripts/doctor.sh`, `tests/test_doctor.sh`, `README.md`, `demo/README.md`
- Modify: `workshop.yaml` (action `doctor`)

**Interfaces:**
- Consumes: all prior artifacts; exact connect command `workshop connect open-vlsi-workshop/project-vlsi:desktop`.
- Produces: `scripts/doctor.sh` — prints tool versions, PDK status, display status; exit 0 iff tools+PDK healthy (display is informational: `WARN` + connect hint when `$DISPLAY` and `$WAYLAND_DISPLAY` unset); action `doctor: bash scripts/doctor.sh "$@"`.

- [ ] **Step 1: Write failing test.** `tests/test_doctor.sh`: `check "doctor healthy headless" env -u DISPLAY -u WAYLAND_DISPLAY bash scripts/doctor.sh`; `check "doctor warns + hint" bash -c 'env -u DISPLAY -u WAYLAND_DISPLAY bash scripts/doctor.sh | grep -q "workshop connect open-vlsi-workshop/project-vlsi:desktop"'`; `check "README journey" bash -c 'grep -q "workshop launch" README.md && grep -q "workshop connect" README.md && grep -q "workshop run -- check" README.md'`; `check "WSL caveat" grep -qi wsl README.md`.
- [ ] **Step 2: Run, verify fail.** → FAIL.
- [ ] **Step 3: Implement.** doctor.sh per interface. Root README: what this is, the user journey from the spec (clone → launch → connect → shell → xschem/magic → run -- check/doctor), WSL best-effort caveat citing microsoft/WSL#12436, note that GUI passthrough needs a host display. demo/README: walkthrough sim → DRC → LVS with the exact commands and what each verifies.
- [ ] **Step 4: Run, verify pass.** `bash tests/run_all.sh` → PASS.
- [ ] **Step 5: Commit.** `git add scripts workshop.yaml tests README.md demo/README.md && git commit -m "feat: doctor action and user documentation"`

---

## Verification gaps (recorded, not silently skipped)

- Live `workshop launch` / `workshop connect` / host windows: impossible in this container (no workshop CLI, no display). User-side verification; schema reviewed against Workshop docs by critic.
- Full open_pdks source fallback: branch trigger tested via stub; the complete build is critic-inspected only (too slow for the suite).
