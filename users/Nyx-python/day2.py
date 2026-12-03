def p1(text: str) -> int:
    colors = text.encode().translate(bytes.maketrans(b"roygbv", bytes(range(6))))
    value = int.from_bytes(colors, "little")
    high = int.from_bytes(b"\x80" * len(colors), "little")
    return colors[-1] + 6 * ((value * 255 + high) & high).bit_count()


def p2(text: str) -> int:
    colors = text.encode()
    base = 6 * (len(colors) - 1)
    if b"o" in colors:
        return base + 1
    if b"y" in colors:
        return base + 2
    if b"g" in colors:
        return base + 3
    if b"b" in colors:
        return base + 4
    if b"v" in colors:
        return base + 5
    return base + 6
