"""Verify assembly, CPU, all three applications, and the Verilog bridge."""

import argparse
from collections import Counter
from functools import partial
from pathlib import Path
import random
import shutil
import subprocess
import sys

from assembler import AssemblyError, assemble
from simulate import (
    ROOT, Simulator, build_interactive, command, compile_verilog, firmware,
    prepare_images, read_words,
)

BUILD = ROOT / "build" / "validation"
RESULTS = ROOT / "results"
PERIOD = 4096
DIGITS = dict(zip((0x7E, 0x30, 0x6D, 0x79, 0x33, 0x5B, 0x5F, 0x70, 0x7F, 0x7B), "0123456789"))
DIGITS[0] = " "


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def run(directory, args, expected):
    completed = subprocess.run(args, cwd=directory, text=True, capture_output=True, timeout=60)
    output = completed.stdout + completed.stderr
    require(completed.returncode == 0 and expected in output, output or f"failed: {args}")
    return output


def simulate(directory, expected, *args):
    return run(directory, [command("vvp"), "sim.vvp", *args], expected)


def test_assembler():
    # Independent known words including forward labels and a signed offset.
    source = """
        .equ MMIO, 0xf000   ; constant
        LDI r5, MMIO
        BEQ R5, R0, end
        MOV R10, R5
        STORE R10, R5, -2
end:    HALT
    """
    require(assemble(source) == [0x0150F000, 0x21500004, 0x02A50000, 0x11A5FFFE, 0],
            "assembler known encodings")
    for bad in ("ADDI R1,R0,65536", "LDI R16,0", "JUMP nowhere", "JUMP 1024",
                "LOAD R1,R0", "SHR R1,R2,-1", "LOOP: HALT\nLOOP: HALT", "HALT R0"):
        try:
            assemble(bad)
        except AssemblyError as error:
            require("line " in str(error), f"missing line number for {bad!r}")
        else:
            raise RuntimeError(f"assembler accepted invalid source {bad!r}")
    return "PASS assembler: known encodings, labels, MOV, .equ, diagnostics"


def test_cpu():
    directory = BUILD / "cpu"
    program = assemble((ROOT / "tests/isa_smoke.asm").read_text(encoding="utf-8"))
    prepare_images(directory, program)
    compile_verilog(directory, "tb_cpu", "tests/tb_cpu.v")
    passed = simulate(directory, "PASS ISA").strip()
    prepare_images(directory, [0xFF000000])
    invalid = simulate(directory, "PASS invalid opcode", "+illegal").strip()
    return passed + "\n" + invalid


def test_sieve():
    directory = BUILD / "sieve-manual"
    manual = read_words(ROOT / "firmware/sieve_manual.hex", 16, 8)
    assembled = firmware("sieve")
    require(manual == assembled, "assembled sieve disagrees with manually encoded ROM")
    ram = read_words(ROOT / "firmware/sieve_ram.mem", 2, 16)
    require(ram == [30], "incorrect original sieve input")
    prepare_images(directory, manual, ram + [0] * 30 + [0xA55A], binary=True)
    compile_verilog(directory, "tb_sieve", "tests/tb_sieve.v", parameters=(("ROM_BINARY", 1),))
    output = simulate(directory, "PASS sieve N=30 primes=10", "+n=30", "+trace")
    shutil.copyfile(directory / "sieve.vcd", RESULTS / "sieve.vcd")
    # Run the assembler output too, varying the loaded input and overwritable flags.
    directory = BUILD / "sieve-assembler"
    compile_verilog(directory, "tb_sieve", "tests/tb_sieve.v")
    for n in range(1, 31):
        prepare_images(directory, assembled, [n] + [0xFFFF] * n + [0xA55A])
        simulate(directory, f"PASS sieve N={n} primes=", f"+n={n}")
    lines = [line for line in output.splitlines() if not line.startswith("VCD info:")]
    return "PASS manual and assembler sieve ROMs match word for word\n" + "\n".join(lines) + \
        "\nPASS assembled sieve for all N=1..30, input and end marker intact"


def test_accelerator():
    directory = BUILD / "accelerator"
    directory.mkdir(parents=True, exist_ok=True)
    run(directory, [sys.executable, str(ROOT / "tests/reference.py"),
                    "--output", "test_vectors.txt"], "PASS Python: 75592 vectors")
    compile_verilog(directory, "tb_bull_cow_calc", "tests/tb_bull_cow_calc.v", ("bull_cow_calc.v",))
    output = simulate(directory, "PASS RTL: 75592 vectors")
    return next(line for line in output.splitlines() if line.startswith("PASS RTL"))


def test_score_speed():
    directory = BUILD / "score-speed"
    accelerated = assemble("""
        LOAD R1, R0, 0
        LOAD R2, R0, 1
        BULL_COW_CALC R4, R1, R2
        STORE R4, R0, 2
        HALT
    """)
    software = assemble((ROOT / "tests/score_software.asm").read_text(encoding="utf-8"))
    compile_verilog(directory, "tb_score_speed", "tests/tb_score_speed.v")
    measurements = []
    for program in (software, accelerated):
        prepare_images(directory, program, [0x1122, 0x1212])
        output = simulate(directory, "PASS score result=0022 cycles=", "+expected=0022")
        measurements.append(int(output.strip().split("cycles=")[-1]))
    sw, hw = measurements
    require(hw < sw, "accelerator should take fewer CPU cycles than the software baseline")
    return f"PASS score benchmark 1122/1212: software={sw} cycles, accelerator={hw} cycles ({sw / hw:.1f}x)"


def send_key(sim, value, cycles=PERIOD):
    state = sim.step(cycles, value)
    require(state.accepted and state.ready, f"key event did not complete: {value}")
    return state


def test_pwm():
    directory = BUILD / "pwm"
    build_interactive(directory, "pwm")
    with Simulator(directory, seed=1, trace=True) as sim:
        sim.step(PERIOD)
        observed = {}

        def verify_duty(duty):
            sim.step(PERIOD)  # let the firmware latch the new duty at phase zero
            n = sum(sim.step(PERIOD).high_cycles for _ in range(3))
            expected = 3 * duty * 256
            tolerance = 0 if duty in (0, 16) else 32
            require(abs(n - expected) <= tolerance, f"PWM expected {expected}, observed {n} high cycles")
            observed[duty] = n / (3 * PERIOD) * 100

        verify_duty(8)
        send_key(sim, 10)
        verify_duty(9)
        send_key(sim, 11)
        verify_duty(8)
        for _ in range(12):
            send_key(sim, 10)
        verify_duty(16)
        for _ in range(20):
            send_key(sim, 11)
        verify_duty(0)
        send_key(sim, 10)
        verify_duty(1)
        # A non-control key is consumed, but must have no effect on duty.
        send_key(sim, 12)
        verify_duty(1)
    shutil.copyfile(directory / "bridge.vcd", RESULTS / "pwm.vcd")
    return "PASS PWM: " + ", ".join(f"{d}/16={p:.2f}%" for d, p in sorted(observed.items())) + \
        "; one event per key, both limits, 16-bit TICK wrap"


def secret_stream(seed):
    while True:
        digits = []
        while len(digits) < 4:
            seed ^= (seed << 7) & 0xFFFF
            seed ^= seed >> 9
            seed ^= (seed << 8) & 0xFFFF
            digit = seed & 15
            if digit < 10:
                digits.append(str(digit))
        yield "".join(digits)


def guess_score(secret, guess):
    bulls = sum(a == b for a, b in zip(secret, guess))
    cows = sum((Counter(secret) & Counter(guess)).values()) - bulls
    return f"0{bulls}0{cows}", bulls == 4


def display_text(state):
    return "".join(DIGITS[segment] for segment in state.segments)


def test_game(rounds):
    directory = BUILD / "game"
    build_interactive(directory, "mastermind")
    seed = 1
    secrets = secret_stream(seed)
    measured = []
    with Simulator(directory, seed, trace=True) as sim:
        key = partial(send_key, sim, cycles=512)
        blank = sim.step()
        require(display_text(blank) == "    " and not blank.score_mode and not blank.led, "initial game state")
        secret = next(secrets)

        # Queue collision: send a second strobe before ACK and retry later.
        first = sim.step(1, 0)
        require(first.accepted and not first.ready, "first key missing from mailbox")
        held = sim.step(1, 9)
        require(not held.accepted and not held.ready, "unacknowledged key was overwritten")
        first = sim.step(512)
        require(first.ready and display_text(first) == "0   ", "mailbox lost the first digit")
        require(display_text(key(12)) == "0   ", "submit accepted less than four digits")
        require(display_text(key(13)) == "    ", "backspace failed to erase the first digit")

        def submit(guess, solution):
            for char in guess:
                state = key(int(char))
            require(display_text(state) == guess and not state.score_mode, "incorrect echo")
            require(display_text(key(9)) == guess, "a fifth digit must be ignored")
            state = key(12)
            expected, win = guess_score(solution, guess)
            require(state.score_mode and display_text(state) == expected and state.led == win,
                    f"incorrect score for {solution}/{guess}: {display_text(state)}")
            return state

        for guess in ("0000", "1111", "1122"):
            score = submit(guess, secret)
            measured.append(f"{guess} -> {display_text(score)[1]} bulls, {display_text(score)[3]} cows")
        submit(secret, secret)
        require(key(3).led, "victory state was left by an ordinary digit")
        require(not key(12).led, "Enter did not start a new round")
        secret = next(secrets)
        rng = random.Random(2026)
        attempts = 0
        for _ in range(rounds):
            for _ in range(10):
                guess = f"{rng.randrange(10000):04d}"
                if guess == secret:
                    guess = f"{(int(guess) + 1) % 10000:04d}"
                submit(guess, secret)
                attempts += 1
            submit(secret, secret)
            require(display_text(key(14)) == "    ", "new round key did not clear the display")
            secret = next(secrets)
    shutil.copyfile(directory / "bridge.vcd", RESULTS / "mastermind.vcd")
    return (f"PASS Mastermind: keyboard handshake, input editing, correct score, victory and replay.\n"
            f"Seed 1 examples: {'; '.join(measured)}.\n"
            f"PASS bridge stress: {rounds} rounds, {attempts} wrong guesses and {rounds} wins")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--grade", choices=("3", "4", "5", "all"), default="all")
    parser.add_argument("--stress", type=int, default=25, metavar="ROUNDS")
    args = parser.parse_args()
    if not 1 <= args.stress <= 1000:
        parser.error("--stress must be 1..1000")
    RESULTS.mkdir(exist_ok=True)
    log = []

    def record(line):
        print(line, flush=True)
        log.append(line)

    try:
        if args.grade in ("3", "all"):
            record(test_cpu())
            record(test_sieve())
        if args.grade in ("4", "all"):
            record(test_assembler())
            record(test_pwm())
        if args.grade in ("5", "all"):
            record(test_accelerator())
            record(test_score_speed())
            record(test_game(args.stress))
        record(f"PASS requested checks ({args.grade})")
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        record(f"FAIL: {error}")
        return 1
    finally:
        (BUILD / "last_run.log").parent.mkdir(parents=True, exist_ok=True)
        (BUILD / "last_run.log").write_text("\n".join(log) + "\n", encoding="utf-8")
    if args.grade == "all":
        (RESULTS / "full_test.log").write_text("\n".join(log) + "\n", encoding="utf-8")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
