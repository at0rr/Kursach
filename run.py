"""Terminal demo of the PWM generator and Mastermind SoC firmware."""

import argparse
from collections import deque
from contextlib import contextmanager
import os
import secrets
import subprocess
import sys
from tempfile import TemporaryDirectory
from time import monotonic, sleep
from pathlib import Path

from simulate import ROOT, Simulator, build_interactive

CYCLES = 4096
FRAME = 0.08
MAX_PENDING_KEYS = 64


@contextmanager
def keyboard():
    if not sys.stdin.isatty() or not sys.stdout.isatty():
        raise ValueError("интерактивный режим нужно запускать в терминале")
    if os.name == "nt":
        import msvcrt

        def read_keys(limit):
            keys = []
            while msvcrt.kbhit() and len(keys) < limit:
                char = msvcrt.getwch()
                if char in ("\x00", "\xe0"):
                    msvcrt.getwch()
                else:
                    keys.append(char)
            return "".join(keys)

        yield read_keys
    else:
        import select
        import termios
        import tty

        fd = sys.stdin.fileno()
        saved = termios.tcgetattr(fd)
        try:
            tty.setcbreak(fd)

            def read_keys(limit):
                if limit == 0 or not select.select([fd], [], [], 0)[0]:
                    return ""
                return os.read(fd, limit).decode("ascii", errors="ignore")

            yield read_keys
        finally:
            termios.tcsetattr(fd, termios.TCSADRAIN, saved)


def segments(mask):
    a, b, c, d, e, f, g = (mask & (1 << bit) for bit in range(6, -1, -1))
    return (
        " " + ("___" if a else "   ") + " ",
        ("|" if f else " ") + ("___" if g else "   ") + ("|" if b else " "),
        ("|" if e else " ") + ("___" if d else "   ") + ("|" if c else " "),
    )


def screen(program, state, duty_fraction):
    if program == "pwm":
        percent = duty_fraction * 100
        bars = round(duty_fraction * 28)
        return ("Генератор ШИМ\n\n"
                f"Светодиод  [{'#' * bars}{'.' * (28 - bars)}]  {percent:5.1f}%\n\n"
                "+ или = увеличить яркость    - уменьшить    Q выход")
    glyphs = [segments(mask) for mask in state.segments]
    if state.score_mode:
        display = "\n".join("  ".join(left) + "     " + "  ".join(right)
                            for left, right in zip(zip(*glyphs[:2]), zip(*glyphs[2:])))
        label = "   Быки          Коровы"
    else:
        display = "\n".join("  ".join(row) for row in zip(*glyphs))
        label = "      Твоя попытка"
    victory = "\nКод угадан! Enter начинает новую партию." if state.led else ""
    return (f"Быки и коровы\n\n{display}\n{label}{victory}\n\n"
            "0–9 цифры    Enter проверить    Backspace стереть    R новая игра    Q выход")


def keycode(program, char):
    if program == "pwm":
        return {"+": 10, "=": 10, "-": 11}.get(char)
    if char in "0123456789":
        return int(char)
    return {"\n": 12, "\r": 12, "\x7f": 13, "\b": 13, "r": 14, "R": 14}.get(char)


def play(program, sim):
    pending = deque()
    state = sim.step()
    high, total = state.high_cycles, CYCLES
    next_frame = 0.0
    last_screen = None
    with keyboard() as read_keys:
        try:
            while True:
                for char in read_keys(MAX_PENDING_KEYS - len(pending)):
                    if char in ("q", "Q", "\x03", "\x04"):
                        return
                    code = keycode(program, char)
                    if code is not None:
                        pending.append(code)
                state = sim.step(CYCLES, pending[0] if pending and state.ready else -1)
                if state.accepted:
                    pending.popleft()
                high += state.high_cycles
                total += CYCLES
                now = monotonic()
                if now >= next_frame:
                    current = screen(program, state, high / total)
                    if current != last_screen:
                        print("\x1b[H\x1b[2J" + current, flush=True)
                        last_screen = current
                    high, total = 0, 0
                    next_frame = now + FRAME
                sleep(0.003)
        finally:
            print()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("program", choices=("pwm", "game"))
    parser.add_argument("--seed", type=lambda value: int(value, 0), help="seed for reproducible games")
    args = parser.parse_args()
    if args.seed is not None and not 1 <= args.seed <= 65535:
        parser.error("--seed must be 1..65535")
    seed = args.seed if args.seed is not None else secrets.randbelow(65535) + 1
    try:
        build = ROOT / "build"
        build.mkdir(exist_ok=True)
        with TemporaryDirectory(prefix=args.program + "-", dir=build) as temp:
            directory = Path(temp)
            build_interactive(directory, "mastermind" if args.program == "game" else "pwm")
            with Simulator(directory, seed) as simulation:
                play(args.program, simulation)
    except KeyboardInterrupt:
        return
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        parser.exit(1, f"Ошибка запуска: {error}\n")


if __name__ == "__main__":
    main()
