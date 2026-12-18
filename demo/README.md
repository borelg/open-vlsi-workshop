# Sky130 inverter demo

A CMOS inverter taken through the analog flow: schematic, simulation, layout,
DRC and LVS.

| Device | Model | W / L |
|---|---|---|
| M1 (pull-down) | `sky130_fd_pr__nfet_01v8` | 0.42 µm / 0.15 µm |
| M2 (pull-up) | `sky130_fd_pr__pfet_01v8` | 0.84 µm / 0.15 µm |

Pins: `in`, `out`, `vdd`, `gnd`.

```
demo/
  xschemrc                 # Sky130 xschem setup + this directory's symbols
  schematics/inv.sch       # the inverter
  schematics/inv.sym       # its symbol
  schematics/inv_tb.sch    # transient testbench
  layout/inv.mag           # the layout (top cell)
  layout/sky130_fd_pr__*.mag   # device cells from the PDK generators
  layout/build_inv.tcl     # regenerates the layout
  scripts/sim.sh drc.sh lvs.sh
```

## 1. Simulate

```bash
workshop run -- sim
```

Xschem netlists `inv_tb.sch` (1.8 V supply, a 0 → 1.8 V pulse on `in`, Sky130
TT corner models), ngspice runs a 20 ns transient, and two `.meas` points are
checked: `out` ≥ 1.6 V while `in` is low (9 ns) and `out` ≤ 0.2 V while `in`
is high (4 ns). Prints `SIM PASS`.

## 2. DRC

```bash
workshop run -- drc
```

Magic loads `layout/inv.mag` with the Sky130A tech file and runs the full rule
deck (`drc(full)`, the same sequence as the PDK's `run_standard_drc.py`).
Prints each violation with its rule name, then `DRC PASS` when there are none.

## 3. LVS

```bash
workshop run -- lvs
```

Magic extracts a netlist from the layout, Xschem writes an LVS netlist of
`inv.sch`, and Netgen compares the two with the PDK's `sky130A_setup.tcl`.
This checks that the layout has the same devices, sizes and connections as the
schematic, including the body ties. Prints `LVS PASS` on `Circuits match uniquely.`

## All at once

```bash
workshop run -- check
```

## Explore in the GUI

After `workshop connect open-vlsi-workshop/vlsi:desktop` (once), in `workshop shell`:

```bash
cd demo                             # on its own line (see the main README)
xschem -b schematics/inv_tb.sch &   # select x1 and press e to descend, Ctrl+e to go back
magic -rcfile $PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc layout/inv.mag &
```

In Magic, press `x` over a transistor to expand its cell.

The supported way to simulate is `workshop run -- sim`. Xschem's own Simulate
button has not been verified with this setup.

## How the layout was made

`layout/build_inv.tcl` draws the layout with the PDK's own device generators
(`magic::gencell`) and adds metal1 routing, rails, ports and li body ties.
To regenerate it after editing:

```bash
cd demo/layout
magic -dnull -noconsole -rcfile $PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc build_inv.tcl
```

Then run `workshop run -- check` again.
