from collections import Counter
from itertools import product
from pathlib import Path
import argparse
import random


def digits(word):
    """Разобрать 16-разрядное слово на четыре цифры."""
    if not 0 <= word <= 0xFFFF:
        raise ValueError("16-bit operand required")

    return tuple(
        (word >> shift) & 15
        for shift in (12, 8, 4, 0)
    )


def pack(values):
    """Упаковать четыре цифры в одно слово."""
    result = 0

    for digit in values:
        result = (result << 4) | digit

    return result


def oracle(secret, guess):
    """Независимый эталон по частотам цифр."""
    a = digits(secret)
    b = digits(guess)

    if max(a + b) > 9:
        return 0, 0, 0

    bulls = sum(x == y for x, y in zip(a, b))

    total_matches = sum(
        (Counter(a) & Counter(b)).values()
    )

    cows = total_matches - bulls

    return bulls, cows, 1


def greedy(secret, guess):
    """Проверочная модель алгоритма с занятыми позициями."""
    a = digits(secret)
    b = digits(guess)

    if max(a + b) > 9:
        return 0, 0, 0

    exact = [
        x == y
        for x, y in zip(a, b)
    ]

    used = list(exact)
    cows = 0

    for i, value in enumerate(a):
        if not exact[i]:
            for j, candidate in enumerate(b):
                if not used[j] and value == candidate:
                    used[j] = True
                    cows += 1
                    break

    return sum(exact), cows, 1


def main():
    root = Path(__file__).resolve().parents[1]

    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--output",
        type=Path,
        default=root / "build/test_vectors.txt",
    )

    args = parser.parse_args()
    vector_path = args.output

    vector_path.parent.mkdir(
        parents=True,
        exist_ok=True,
    )

    directed = [
        (0x1234, 0x1234, (4, 0, 1)),
        (0x1234, 0x4321, (0, 4, 1)),
        (0x1122, 0x1212, (2, 2, 1)),
        (0x1122, 0x1111, (2, 0, 1)),
        (0x0001, 0x1000, (2, 2, 1)),
        (0x1111, 0x2222, (0, 0, 1)),
        (0x123A, 0x1234, (0, 0, 0)),
        (0x1234, 0xFFFF, (0, 0, 0)),
    ]

    count = 0

    with vector_path.open(
        "w",
        encoding="ascii",
        newline="\n",
    ) as stream:

        def check(a, b, expected=None):
            nonlocal count

            result = oracle(a, b)

            assert greedy(a, b) == result, (
                a, b, result
            )

            if expected is not None:
                assert result == expected, (
                    a, b, result, expected
                )

            bulls, cows, valid = result

            assert 0 <= bulls <= 4
            assert 0 <= cows <= 4
            assert bulls + cows <= 4
            assert oracle(b, a) == result

            stream.write(
                f"{a:04x} {b:04x} "
                f"{bulls} {cows} {valid}\n"
            )

            count += 1

        # Восемь специально подобранных случаев.
        for a, b, expected in directed:
            check(a, b, expected)

        # Все пары кодов на алфавите 0, 1, 2, 3.
        words = [
            pack(values)
            for values in product(range(4), repeat=4)
        ]

        for a in words:
            for b in words:
                check(a, b)

        # Десять тысяч случайных десятичных пар.
        rng = random.Random(2026)

        for _ in range(10000):
            a = pack(rng.choices(range(10), k=4))
            b = pack(rng.choices(range(10), k=4))
            check(a, b)

        # Недопустимые цифры A–F в каждой позиции.
        for invalid in range(10, 16):
            for position in range(4):
                shift = position * 4

                bad = (
                    (0x1234 & ~(15 << shift))
                    | (invalid << shift)
                )

                check(bad, 0x1234, (0, 0, 0))
                check(0x1234, bad, (0, 0, 0))

    print(f"PASS Python: {count} vectors")
    print(f"Created: {vector_path}")


if __name__ == "__main__":
    main()
