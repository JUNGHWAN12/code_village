"""Trees and small things that stand around the road."""
import math
import random

from .toy import ball, box, cyl, gloss, glow, group, paint, plate, wood


def _cutout(outline, color, dabs):
    """Sawn from a board: painted face, bare edge, a few brush marks (x, y, radius, colour) on the face."""
    thick = 0.13
    plate(outline, thick, (0, 0, 0), wood(scale=1.4), (90, 0, 0), 0.016)
    plate([(x * 0.955, y * 0.955 + 0.006) for x, y in outline], 0.02, (0, -thick / 2 - 0.004, 0), paint(color, 0.6, 0.12, 0.35, 0.05), (90, 0, 0), 0.006)
    for x, y, r, c in dabs:
        mark = [(x + r * 1.7 * math.cos(a * math.pi / 8), y + r * math.sin(a * math.pi / 8)) for a in range(16)]
        o = plate(mark, 0.012, (0, -thick / 2 - 0.014, 0), paint(c, 0.6, 0.05, 0.1, 0.0), (90, 0, 0), 0.003)
        o["no_line"] = True         # an outline has no brush marks


def _crown(r, seed, bumps=8, lump=0.10, tall=1.04):
    start = random.Random(seed).random() * 6
    out = []
    for i in range(72):
        a = 2 * math.pi * i / 72
        k = r * (1 + lump * abs(math.sin((a + start) * bumps / 2)))
        out.append((k * math.cos(a), k * math.sin(a) * tall))
    return out


def tree_leaf(loc, s, seed, fruit=False):
    rnd = random.Random(seed)
    with group(loc, rnd.uniform(-7, 7), s), group(lean=15):
        cyl(0.13, 0.05, (0, 0.02, 0.025), wood(), 0.014)
        cyl(0.052, 0.52, (0, 0.02, 0.26), wood("trunk", "#8A5E3A", "Z"), 0.01)
        with group((0, 0, 0.80)):
            dabs = [] if fruit else [(rnd.uniform(-0.22, 0.20), rnd.uniform(-0.22, 0.24), 0.026, "#8FBE6C") for _ in range(7)]
            _cutout(_crown(0.37, seed), "#6FA653", dabs)
            if fruit:
                for x, y in ((-0.20, 0.13), (0.03, 0.24), (0.20, 0.06), (-0.06, 0.01), (-0.22, -0.15), (0.09, -0.19)):
                    cyl(0.054, 0.05, (x, -0.085, y), gloss("apple", 0.25), 0.016, (90, 0, 0), n=28)


def tree_pine(loc, s, seed):
    rnd = random.Random(seed)
    right = [(0.36, 0.02), (0.185, 0.36), (0.285, 0.36), (0.135, 0.68), (0.215, 0.68), (0.0, 1.06)]
    outline = right + [(-x, y) for x, y in right[-2::-1]]
    marks = ((-0.14, 0.12), (0.08, 0.20), (-0.06, 0.46), (0.07, 0.56), (0.0, 0.80), (0.18, 0.08))
    with group(loc, rnd.uniform(-8, 8), s), group(lean=13):
        cyl(0.12, 0.05, (0, 0.02, 0.025), wood(), 0.014)
        cyl(0.045, 0.30, (0, 0.02, 0.15), wood("trunk", "#8A5E3A", "Z"), 0.01)
        with group((0, 0, 0.24)):
            _cutout(outline, "#4C8A62", [(x, y, 0.02, "#5E9A72") for x, y in marks])


TREES = [(tree_leaf, 1.20, 456), (tree_leaf, 1.10, 724), (tree_leaf, 0.75, 181), (tree_pine, 1.15, 192), (tree_pine, 0.85, 208)]


def tree(i):
    build, s, seed = TREES[i]
    build((0, 0, 0), s, seed)


def lamp():
    ink = paint("ink")
    cyl(0.10, 0.06, (0, 0, 0.03), ink, 0.018)
    cyl(0.026, 1.05, (0, 0, 0.55), ink, 0.004)
    cyl(0.075, 0.16, (0, 0, 1.13), glow("#FFE3A0"), 0.02, r2=0.095)
    cyl(0.125, 0.09, (0, 0, 1.25), ink, 0.018, r2=0.02)


def bench():
    with group(rot=180):        # it looks at the road from the garden side
        for x in (-0.26, 0.26):
            box((0.06, 0.22, 0.16), (x, 0, 0.08), paint("ink"), 0.012)
        box((0.74, 0.24, 0.045), (0, 0, 0.18), wood(), 0.016)
        box((0.74, 0.04, 0.17), (0, 0.12, 0.33), wood(), 0.016, 3, (-10, 0, 0))


def duck():
    with group(rot=62):
        w = paint("white", 0.5, 0.02, 0.05)
        ball(0.12, (0, 0.02, 0.07), w, (0.85, 1.25, 0.72))
        ball(0.075, (0, -0.10, 0.20), w)
        ball(0.05, (0, 0.17, 0.12), w, (0.7, 1, 0.6))
        ball(0.032, (0, -0.18, 0.19), paint("carrot"), (1, 1.1, 0.5))
        for x in (-1, 1):
            ball(0.011, (x * 0.042, -0.158, 0.225), gloss("ink"))


def fence(p, q, n=4, h=0.26, first=0):
    """Posts and two rails between two points. first=1: the corner post is already there."""
    length = math.dist(p, q)
    with group((p[0], p[1], 0), math.degrees(math.atan2(q[1] - p[1], q[0] - p[0]))):
        for i in range(first, n + 1):
            box((0.055, 0.055, h), (length * i / n, 0, h / 2), wood(axis="Z"), 0.014, 3)
        for z in (h * 0.42, h * 0.80):
            box((length + 0.08, 0.03, 0.045), (length / 2, -0.028, z), wood(), 0.012, 3)


def sheep(loc, rot=0, s=1.0):
    wool, dark = paint("white", 0.7, 0.03, 0.2), paint("#4A4340")
    with group(loc, rot, s):
        for x, y, z, r in ((0, 0, 0.21, 0.14), (0, 0.12, 0.22, 0.125), (0, -0.10, 0.23, 0.115), (0.07, 0.04, 0.27, 0.10), (-0.07, 0.04, 0.27, 0.10)):
            ball(r, (x, y, z), wool)
        ball(0.078, (0, -0.215, 0.275), dark, (0.85, 1.1, 1))
        for x in (-1, 1):
            ball(0.034, (x * 0.082, -0.175, 0.305), dark, (1.4, 0.6, 0.6))
            for y in (-0.07, 0.11):
                cyl(0.025, 0.12, (x * 0.065, y, 0.06), dark, 0.006)
