"""Two-pass assembler for the Kursach 16-bit core."""

import argparse
from pathlib import Path
import re

ROM_WORDS = 1024
SYMBOL = r"[A-Za-z_][A-Za-z0-9_]*"
INSTRUCTIONS = {
    "HALT": (0x00, ""),
    "LDI": (0x01, "RI"),
    "ADD": (0x02, "RRR"),
    "SUB": (0x03, "RRR"),
    "AND": (0x04, "RRR"),
    "OR": (0x05, "RRR"),
    "XOR": (0x06, "RRR"),
    "NOT": (0x07, "RR"),
    "ADDI": (0x08, "RRI"),
    "SHL": (0x09, "RRS"),
    "SHR": (0x0A, "RRS"),
    "LOAD": (0x10, "RRI"),
    "STORE": (0x11, "RRI"),
    "JUMP": (0x20, "A"),
    "BEQ": (0x21, "RRA"),
    "BNE": (0x22, "RRA"),
    "BLTU": (0x23, "RRA"),
    "BULL_COW_CALC": (0x30, "RRR"),
}


class AssemblyError(ValueError):
    pass


def integer(token):
    # Decimal spelling is accepted even with leading zeroes.
    if re.fullmatch(r"[+-]?[0-9]+", token):
        return int(token, 10)
    if re.fullmatch(r"[+-]?0(?:[xX][0-9a-fA-F]+|[bB][01]+)", token):
        return int(token, 0)
    raise AssemblyError(f"invalid integer '{token}'")


def register(token):
    if not re.fullmatch(r"R(?:[0-9]|1[0-5])", token.upper()):
        raise AssemblyError(f"invalid register '{token}', expected R0..R15")
    return int(token[1:])


def define(symbols, name, value):
    if not re.fullmatch(SYMBOL, name) or re.fullmatch(r"R[0-9]+", name.upper()):
        raise AssemblyError(f"invalid symbol '{name}'")
    if name in symbols:
        raise AssemblyError(f"duplicate symbol '{name}'")
    symbols[name] = value


def encode(text, symbols):
    name, *tail = text.split(maxsplit=1)
    operands = [item.strip() for item in tail[0].split(",")] if tail else []
    name = name.upper()
    if name == "MOV":
        name, operands = "ADD", operands + ["R0"]
    if name == ".WORD":
        if len(operands) != 1:
            raise AssemblyError(".word expects one 32-bit value")
        return resolve(operands[0], symbols, 0, 0xFFFFFFFF)
    if name not in INSTRUCTIONS:
        raise AssemblyError(f"unknown instruction '{name}'")
    opcode, signature = INSTRUCTIONS[name]
    if len(operands) != len(signature) or not all(operands):
        raise AssemblyError(f"{name} expects {len(signature)} comma-separated operands")

    word = opcode << 24
    register_shift = 20
    for kind, token in zip(signature, operands):
        if kind == "R":
            word |= register(token) << register_shift
            register_shift -= 4
        elif kind == "I":
            word |= resolve(token, symbols, -32768, 65535) & 0xFFFF
        elif kind == "S":
            word |= resolve(token, symbols, 0, 15)
        elif kind == "A":
            word |= resolve(token, symbols, 0, ROM_WORDS - 1)
    return word


def resolve(token, symbols, minimum, maximum):
    if token in symbols:
        value = symbols[token]
    elif re.fullmatch(SYMBOL, token):
        raise AssemblyError(f"unknown symbol '{token}'")
    else:
        value = integer(token)
    if not minimum <= value <= maximum:
        raise AssemblyError(f"'{token}' is outside {minimum}..{maximum}")
    return value


def assemble(source):
    symbols = {}
    statements = []
    for number, line in enumerate(source.splitlines(), 1):
        line = re.split(r";|#|//", line, maxsplit=1)[0].strip()
        if not line:
            continue
        try:
            if ":" in line:
                label, line = (part.strip() for part in line.split(":", 1))
                define(symbols, label, len(statements))
            if not line:
                continue
            fields = line.split(maxsplit=1)
            if fields[0].lower() == ".equ":
                pair = re.fullmatch(rf"({SYMBOL})\s*,\s*(\S+)", fields[1] if len(fields) == 2 else "")
                if not pair:
                    raise AssemblyError("expected .equ NAME, NUMBER")
                define(symbols, pair[1], integer(pair[2]))
            else:
                if len(statements) == ROM_WORDS:
                    raise AssemblyError(f"program exceeds {ROM_WORDS} words")
                statements.append((number, line))
        except AssemblyError as error:
            raise AssemblyError(f"line {number}: {error}") from None

    result = []
    for number, statement in statements:
        try:
            result.append(encode(statement, symbols))
        except AssemblyError as error:
            raise AssemblyError(f"line {number}: {error}") from None
    if not result:
        raise AssemblyError("empty program")
    return result


def write_rom(path, words, binary=False):
    words = list(words)
    if len(words) > ROM_WORDS:
        raise AssemblyError(f"ROM image exceeds {ROM_WORDS} words")
    words.extend([0] * (ROM_WORDS - len(words)))
    fmt = "032b" if binary else "08x"
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="ascii", newline="\n") as stream:
        for word in words:
            stream.write(f"{word:{fmt}}\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("-o", "--output", type=Path, required=True)
    parser.add_argument("--format", choices=("hex", "bin"), default="hex")
    args = parser.parse_args()
    try:
        program = assemble(args.source.read_text(encoding="utf-8-sig"))
        write_rom(args.output, program, binary=args.format == "bin")
    except (OSError, ValueError) as error:
        parser.exit(1, f"{args.source}: {error}\n")
    print(f"{args.output}: {len(program)} instructions")


if __name__ == "__main__":
    main()
