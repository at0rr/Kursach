"""Build ROM/RAM images and run the actual Verilog simulation."""

from dataclasses import dataclass
from pathlib import Path
import os
import re
import shlex
import subprocess
import sys

from assembler import assemble, write_rom

ROOT = Path(__file__).resolve().parent
RTL = (
    "alu.v", "register_file.v", "program_counter.v", "control_unit.v",
    "cpu_core.v", "memory_top.v", "mmio.v", "bull_cow_calc.v", "soc_top.v",
)


def command(name):
    # Optional wrapper path, for example IVERILOG=/path/to/iverilog.
    return os.environ.get(name.upper(), name)


def read_words(path, base, digits):
    words = []
    with path.open(encoding="ascii") as stream:
        for number, line in enumerate(stream, 1):
            literal = line.split("//", 1)[0].strip()
            if not literal:
                continue
            alphabet = "01" if base == 2 else "0-9a-fA-F"
            if not re.fullmatch(rf"[{alphabet}]{{{digits}}}", literal):
                raise ValueError(f"{path}:{number}: expected {digits} digits")
            words.append(int(literal, base))
    return words


def prepare_images(directory, program, ram=(), binary=False):
    write_rom(directory / ("rom.bin" if binary else "rom.hex"), program, binary=binary)
    data = list(ram)
    if len(data) > 256 or any(not 0 <= word <= 0xFFFF for word in data):
        raise ValueError("RAM image must contain at most 256 unsigned 16-bit words")
    data.extend([0] * (256 - len(data)))
    with (directory / "ram.mem").open("w", encoding="ascii", newline="\n") as stream:
        stream.writelines(f"{word:016b}\n" for word in data)


def firmware(name):
    return assemble((ROOT / "firmware" / f"{name}.asm").read_text(encoding="utf-8-sig"))


def compile_verilog(directory, top, bench, sources=RTL, parameters=()):
    directory.mkdir(parents=True, exist_ok=True)
    # Relative source paths also keep Icarus compatible with Windows toolchains.
    flags = shlex.split(os.environ.get("IVERILOG_FLAGS", ""), posix=True)
    args = [command("iverilog"), *flags, "-g2005", "-I", "rtl",
            "-s", top, "-o", (directory / "sim.vvp").relative_to(ROOT).as_posix()]
    for name, value in parameters:
        args += ["-P", f"{top}.{name}={value}"]
    args += [f"rtl/{name}" for name in sources]
    args.append(bench)
    result = subprocess.run(args, cwd=ROOT, input="", capture_output=True, text=True, timeout=90)
    if result.returncode:
        details = (result.stdout + result.stderr).strip()
        raise RuntimeError(f"Icarus Verilog exited with {result.returncode}\n{details}")
    if result.stderr:
        print(result.stderr, end="", file=sys.stderr)


@dataclass(frozen=True)
class State:
    accepted: bool
    ready: bool
    high_cycles: int
    led: bool
    score_mode: bool
    segments: tuple


class Simulator:
    def __init__(self, directory, seed, trace=False):
        args = [command("vvp"), "sim.vvp", f"+seed={seed:04x}"]
        if trace:
            args.append("+trace")
        self.process = subprocess.Popen(
            args, cwd=directory,
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, encoding="ascii",
        )
        try:
            for line in self.process.stdout:
                if line.strip() == "READY":
                    break
                if not line.startswith("VCD info:"):
                    raise RuntimeError(f"could not start the Verilog bridge: {line.strip()}")
            else:
                raise RuntimeError("the Verilog bridge exited before reset completed")
        except BaseException:
            self.close()
            raise

    def step(self, cycles=4096, key=-1):
        self.process.stdin.write(f"{cycles} {key}\n")
        self.process.stdin.flush()
        response = self.process.stdout.readline().strip()
        fields = response.split()
        if len(fields) != 10 or fields[0] != "STATE":
            raise RuntimeError(f"unexpected simulation response: {response or 'process ended'}")
        accepted, ready, high_cycles, led, mode = map(int, fields[1:6])
        return State(bool(accepted), bool(ready), high_cycles, bool(led), bool(mode),
                     tuple(int(segment, 16) for segment in fields[6:]))

    def close(self):
        try:
            self.process.stdin.close()
        except BrokenPipeError:
            pass
        try:
            self.process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()
        self.process.stdout.close()

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()


def build_interactive(directory, program):
    prepare_images(directory, firmware(program))
    compile_verilog(directory, "bridge_tb", "sim/bridge_tb.v")
