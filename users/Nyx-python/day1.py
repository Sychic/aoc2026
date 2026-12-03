from collections import Counter
from heapq import nsmallest
from operator import itemgetter


def p1(text: str) -> int:
    top = Counter(map(int, text.splitlines())).most_common(3)
    return top[0][0] * top[1][0] * top[2][0]


def p2(text: str) -> int:
    bottom = nsmallest(3, Counter(map(int, text.splitlines())).items(), key=itemgetter(1))
    return bottom[0][0] * bottom[1][0] * bottom[2][0]
