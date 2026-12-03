from collections import Counter
from heapq import nsmallest
from operator import itemgetter


def parse(text: str) -> list[int]:
    return list(map(int, text.splitlines()))


def p1(input: list[int]) -> int:
    top = Counter(input).most_common(3)
    return top[0][0] * top[1][0] * top[2][0]


def p2(input: list[int]) -> int:
    bottom = nsmallest(3, Counter(input).items(), key=itemgetter(1))
    return bottom[0][0] * bottom[1][0] * bottom[2][0]
