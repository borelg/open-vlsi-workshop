# Open VLSI Workshop

A complete open-source chip design setup for the SkyWater **Sky130** process.
One `workshop launch` gives you schematic capture, simulation, layout, DRC and LVS, with the tool windows
on your own desktop. Nothing to compile, no environment variables to fix.

![The demo inverter: Xschem schematic and Magic layout](docs/images/schematic-and-layout.png)

## Get started

You need Ubuntu (desktop) with LXD and Workshop:

```bash
sudo snap install --channel=6/stable lxd    # skip if you already have LXD 6.10+
sudo snap install --classic workshop
```

Then:

```bash
git clone https://github.com/borelg/open-vlsi-workshop && cd open-vlsi-workshop
workshop launch
workshop run -- check
```

`workshop launch` takes about 7 minutes the first time: it installs the tools,
builds Magic and GAW, and downloads the PDK (~4 GB). It stays quiet until done.
`check` then simulates, DRC-checks and LVS-checks the included inverter:

![Output of workshop run -- check](docs/images/check.png)

## Open the design tools

Let the workshop open windows on your desktop (once), then start a shell:

```bash
workshop connect open-vlsi-workshop/vlsi:desktop
workshop shell
```

Inside the shell:

```bash
cd demo
xschem -b schematics/inv_tb.sch &
magic -rcfile $PDK_ROOT/sky130A/libs.tech/magic/sky130A.magicrc layout/inv.mag &
gaw &
```

Keep `cd demo` on its own line. Xschem needs `-b` when started with `&`, or it stops
waiting for terminal input. The [demo walkthrough](demo/README.md) explains each step.

## What's inside

| Tool | Job | Version |
|---|---|---|
| Xschem | schematics | 3.4.4 |
| Ngspice | simulation | 42 |
| Magic | layout, DRC, extraction | 8.3.489 |
| Netgen | LVS | 1.5.133 |
| GAW | waveforms | pinned build |
| Sky130A | the process (PDK) | pinned build `0fe599b2` |

Magic, GAW and the PDK are pinned to exact commits; the rest comes from Ubuntu 24.04 LTS.
The setup you launch today is the one you launch next year.

| Command | Does |
|---|---|
| `workshop run -- sim` | simulates the inverter and checks its output levels |
| `workshop run -- drc` | runs the full Sky130 design rule check on the layout |
| `workshop run -- lvs` | proves the layout matches the schematic |
| `workshop run -- check` | all three, one PASS/FAIL |
| `workshop run -- doctor` | shows versions, PDK and display status, with fixes |

## Why Workshop and not Docker

Docker is built to ship services. Chip design is interactive desktop work, and
Docker makes you work around it at each step.

- **GUI windows just work.** With Docker you mount the X11 socket, set `DISPLAY`,
  run `xhost`, and start over on Wayland. Here it is one `workshop connect`, and
  Magic, Xschem and GAW open as normal windows on your desktop.
- **Your files stay yours.** The project folder is mounted automatically and
  anything the tools write is owned by you, not root. No `-v` flags, no `chown`.
- **It is a workstation, not a disposable container.** The environment keeps its
  state between sessions. You shell in, work, leave, and come back to the same place.
- **Updates can be undone.** `workshop refresh` applies changes to the definition;
  `workshop restore` rolls the environment back to the last good state.
- **The commands are part of the project.** `sim`, `drc`, `lvs` and `check` are
  defined in `workshop.yaml`, so nobody has to remember long EDA command lines.

## Good to know

- WSL works for the headless commands. GUI windows may not appear because of
  a known WSL bug ([microsoft/WSL#12436](https://github.com/microsoft/WSL/issues/12436)).
- No windows? Run `workshop run -- doctor`. It tells you what is missing.
- Remove everything with `workshop remove open-vlsi-workshop`.

Based on [borelg/Open-Source-VLSI-Toolchain-Installer](https://github.com/borelg/Open-Source-VLSI-Toolchain-Installer).
The test suite runs inside the workshop with `bash tests/run_all.sh`.

## License

[GPL-3.0](LICENSE), like the installer it grew out of. The demo's device cells come from
the Sky130 PDK generators and its inverter is adapted from the PDK's Xschem examples;
those parts stay under their original Apache-2.0 terms (see [demo/README.md](demo/README.md)).
