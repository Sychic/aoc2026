# Placeholder solution: replace with your own.
# The input has its trailing newline stripped. Parsing belongs in here; it is timed.


def p1(text: str) -> int:
    return len(text.splitlines())


def p2(text: str) -> int:
    return sum(map(ord, text))
