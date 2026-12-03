def parse(text: str) -> bytes:
    return text.encode()


def p1(input: bytes) -> int:
    input = input.translate(bytes.maketrans(b"roygbv", bytes(range(6))))
    value = int.from_bytes(input, "little")
    high = int.from_bytes(b"\x80" * len(input), "little")
    return input[-1] + 6 * ((value * 255 + high) & high).bit_count()


def p2(input: bytes) -> int:
    base = 6 * (len(input) - 1)
    if b"o" in input:
        return base + 1
    if b"y" in input:
        return base + 2
    if b"g" in input:
        return base + 3
    if b"b" in input:
        return base + 4
    if b"v" in input:
        return base + 5
    return base + 6
