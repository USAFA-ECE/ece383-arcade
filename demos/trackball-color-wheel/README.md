# Trackball Color Wheel

Nexys Video HDL-only demo for the documented three RGB SK6812 pixels and optional
fourth under the arcade trackball. All four transmitted pixels have the same
color; a three-pixel chain ignores the final word. RGBW devices are not supported.

JA4 / AB18 drives the cabinet SN74HCT245 3.3 V-to-5 V buffer and the first DIN.
Use the existing wiring in [the cabinet design](../../design/README.md#led-interface---u1-sn74hct245n).
The 100 MHz oscillator is R4; CPU_RESETN is G4. Reset restarts at red.
No processor, ELF, SD card, controller, or HDMI output is required. Stay on the
Pi menu to watch the LEDs. Loading another bitstream replaces this demo.

The output is registered and sends four 24-bit GRB words, MSB first. At 100 MHz:

- Bit period: 125 cycles / 1.25 us.
- Zero high: 30 cycles / 300 ns; one high: 60 cycles / 600 ns.
- Startup/reset low: at least 300 us; normal inter-frame low: about 16.55 ms.
- Frame period: 1,666,667 cycles, approximately 60 Hz.
- Six 256-step hue segments: red -> yellow -> green -> cyan -> blue -> magenta
  -> red, one step per frame, about 25.6 s per full turn.
- Channel values capped at 63/255, approximately quarter brightness.

Timing and GRB framing follow the manufacturer’s
[SK6812 RGB data sheet, pp. 5–6](https://cdn-shop.adafruit.com/product-files/1138/SK6812%20LED%20datasheet%20.pdf).
The routed Vivado 2024.2 build passes timing (WNS 4.710 ns, WHS 0.140 ns)
and has zero DRC findings. The serial-decoding simulation passes all 1,537
frames and reset recovery. The implemented IO report confirms AB18/LVCMOS33.
Physical color order and cabinet LED operation still require a bench check.

## Build and test

Run Vivado 2024.2 (one build, two threads):

```sh
vivado -mode batch -source build.tcl -tclargs /absolute/output/build
```

The LED output uses a 10 ns datapath-only Q-to-pad limit: the receiver has no
capture clock, and pulse widths carry the data. Internal logic is timed at
100 MHz. Review timing.rpt, drc.rpt and io.rpt. The script refuses negative setup/hold
slack and checks the implemented LED package pin before writing
`Demo_TrackballColorWheel.bit`.

The testbench decodes actual output edges across all 1,536 hue steps plus the
wrap frame, checking pulse widths, GRB color anchors, identical pixels, brightness,
reset intervals and recovery after reset interrupts a transmission. The frame
rate is accelerated in simulation while preserving real serial pulse timing.

```sh
verilator --binary --timing -Wno-fatal -j 1 --top-module tb_color_wheel \
  --Mdir build/test trackball_color_wheel.sv tb_color_wheel.sv
build/test/Vtb_color_wheel
```

Source license: MIT; see LICENSE. No artwork or separate build-note output is required.
