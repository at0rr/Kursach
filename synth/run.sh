#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "$0")/.."
mkdir -p build/synth
python3 assembler.py firmware/mastermind.asm -o build/synth/rom.hex
yosys -s synth/project.ys > build/synth/yosys.log 2>&1
nextpnr-ice40 --hx8k --package ct256 --freq 12 --seed 8 \
  --json build/synth/netlist.json --asc build/synth/fpga.asc \
  --report build/synth/timing.json --pcf-allow-unconstrained \
  > build/synth/nextpnr.log 2>&1
grep -E 'SB_(LUT4|CARRY|DFF|RAM40_4K)' build/synth/yosys.log | tail -15
grep -E 'Max frequency|ICESTORM_(LC|RAM)' build/synth/nextpnr.log
