v {xschem version=3.4.4 file_version=1.2}
G {}
K {}
V {}
S {}
E {}
N 200 -200 360 -200 {lab=in}
N 440 -200 520 -200 {lab=out}
C {devices/vsource.sym} 100 -300 0 0 {name=V1 value=1.8}
C {devices/lab_pin.sym} 100 -330 0 0 {name=l1 lab=vdd}
C {devices/gnd.sym} 100 -270 0 0 {name=l2 lab=GND}
C {devices/vsource.sym} 200 -170 0 0 {name=V2 value="pulse(0 1.8 1n 100p 100p 5n 10n)"}
C {devices/gnd.sym} 200 -140 0 0 {name=l3 lab=GND}
C {devices/lab_pin.sym} 200 -200 0 0 {name=l7 lab=in}
C {inv.sym} 400 -200 0 0 {name=x1}
C {devices/lab_pin.sym} 400 -240 0 0 {name=l4 lab=vdd}
C {devices/gnd.sym} 400 -160 0 0 {name=l5 lab=GND}
C {devices/lab_pin.sym} 520 -200 0 1 {name=l6 lab=out}
C {devices/code_shown.sym} 600 -400 0 0 {name=TT_MODELS
only_toplevel=true
format="tcleval( @value )"
value="
.lib $::SKYWATER_MODELS/sky130.lib.spice tt
.tran 10p 20n
* input low at 9n (output must be high), input high at 4n (output must be low)
.meas tran vout_high FIND v(out) AT=9n
.meas tran vout_low FIND v(out) AT=4n
"}
