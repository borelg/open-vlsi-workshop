# Regenerates inv.mag (and the two device subcells) from the Sky130 PDK device
# generators. Run from demo/layout:
#   magic -dnull -noconsole -rcfile $PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc build_inv.tcl
# All coordinates are magic internal units (magscale 1 2: 1 unit = 5 nm).
snap internal
load inv
select top cell
erase *

# Place a generated device so its centre lands on (x, y).
proc place_device {inst gen args} {
  set x [lindex $args 0]
  set y [lindex $args 1]
  box 0 0 0 0
  magic::gencell $gen $inst {*}[lrange $args 2 end]
  select clear
  # Generated cells are symmetric about their origin (both gate contacts on),
  # so centring the bounding box puts the device origin on (x, y).
  select cell $inst
  lassign [box values] llx lly urx ury
  move to [expr {$x - ($urx - $llx) / 2}] [expr {$y - ($ury - $lly) / 2}]
  select clear
}

proc rect {layer llx lly urx ury} {
  box $llx $lly $urx $ury
  paint $layer
}

proc pin {name idx layer llx lly urx ury} {
  box $llx $lly $urx $ury
  label $name c $layer
  port make $idx
}

place_device xn sky130::sky130_fd_pr__nfet_01v8 0 0 w 0.42 l 0.15 nf 1
place_device xp sky130::sky130_fd_pr__pfet_01v8 0 600 w 0.84 l 0.15 nf 1

# Gate: one strip joining the nfet top and pfet bottom gate contacts.
rect metal1 -29 74 29 475
# Drain (right side of each device) to a shared output bus.
rect metal1 21 -42 146 42
rect metal1 21 516 146 684
rect metal1 100 -42 146 684
# Unused gate contacts (nfet bottom, pfet top): pad out to metal1 min area.
rect metal1 -29 -132 29 -74
rect metal1 -29 725 29 783
# Sources (left side), routed out left past the gate pads, to the rails.
rect metal1 -130 -42 -21 42
rect metal1 -130 -330 -84 42
rect metal1 -130 516 -21 684
rect metal1 -130 516 -84 930
rect metal1 -220 -390 220 -330
rect metal1 -220 930 220 990
# Body ties: tap ring (li) to the source contact (li) of each device.
rect locali -150 -17 -55 17
rect locali -150 583 -55 617

pin in 1 metal1 -29 260 29 290
pin out 2 metal1 100 260 146 290
pin vdd 3 metal1 -220 930 220 990
pin gnd 4 metal1 -220 -390 220 -330

select top cell
save inv
writeall force
quit -noprompt
