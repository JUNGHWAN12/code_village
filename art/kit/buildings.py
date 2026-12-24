"""Houses of the village and the buildings of the chapters."""
import math

from .scenery import fence, sheep, tree_leaf
from .toy import ball, box, cyl, gloss, glow, group, lathe, metal, paint, plate, smooth_profile, tube, wood


def _roof(w, d, h, loc, color, ridge, rows, over=0.10, thick=0.05):
    """Gable roof of overlapping boards. ridge "Y": the triangle faces the camera."""
    half = (w if ridge == "Y" else d) / 2
    length = (d if ridge == "Y" else w) + over * 2
    run = half + over
    rise = h * run / half
    slope = math.hypot(run, rise)
    angle = math.degrees(math.atan2(rise, run))
    m = paint(color, 0.42, 0.10, 0.2, axis="Y" if ridge == "Y" else "X")
    step = slope / rows * 1.28
    with group(loc):
        for s in (-1, 1):
            for i in range(rows):
                u = (i + 0.5) / rows
                off = 0.028 + 0.012 * (i % 2)
                out = s * run * u + s * math.sin(math.radians(angle)) * off
                up = h - rise * u + math.cos(math.radians(angle)) * off
                if ridge == "Y":
                    box((step, length, thick), (out, 0, up), m, 0.02, 4, (0, s * (angle - 4), 0))
                else:
                    box((length, step, thick), (0, out, up), m, 0.02, 4, (-s * (angle - 4), 0, 0))
        cyl(0.045, length + 0.03, (0, 0, h + 0.05), m, 0.014, (90, 0, 0) if ridge == "Y" else (0, 90, 0))


def _gable_wall(w, d, h, loc, mat, ridge):
    if ridge == "Y":
        plate([(-w / 2, 0), (w / 2, 0), (0, h)], d, loc, mat, (90, 0, 0), 0.015)
    else:
        plate([(-d / 2, 0), (d / 2, 0), (0, h)], w, loc, mat, (90, 0, 90), 0.015)


def _pane(lit):
    return glow("#FFD98A") if lit else gloss("glass", 0.2)


def _window(loc, w, h, lit, flowers):
    x, y, z = loc
    frame = paint("white")
    box((w + 0.08, 0.05, h + 0.08), (x, y, z), frame, 0.014, 3)
    box((w, 0.03, h), (x, y - 0.022, z), _pane(lit), 0.006, 2)
    box((0.022, 0.03, h), (x, y - 0.032, z), frame, 0.004, 2)
    box((w, 0.03, 0.022), (x, y - 0.032, z), frame, 0.004, 2)
    if flowers:
        box((w + 0.10, 0.10, 0.075), (x, y - 0.06, z - h / 2 - 0.055), wood(), 0.018, 3)
        for i in range(4):
            ball(0.037, (x - w / 2 + 0.03 + i * w / 3.6, y - 0.07, z - h / 2 - 0.005), paint(flowers if i % 2 else "leaf", 0.5, 0, 0))


def _door(loc, color, w=0.32, h=0.52):
    x, y, z = loc
    n = 14
    arch = [(w / 2 * math.cos(math.pi * i / n), h - w / 2 + w / 2 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    pts = [(-w / 2, 0), (w / 2, 0)] + arch
    plate([(px * 1.26, py * 1.07) for px, py in pts], 0.05, (x, y, z), paint("white"), (90, 0, 0), 0.014)
    plate(pts, 0.05, (x, y - 0.022, z), paint(color, axis="Y"), (90, 0, 0), 0.014)
    ball(0.024, (x + w * 0.28, y - 0.058, z + h * 0.42), metal())
    box((w + 0.22, 0.16, 0.06), (x, y - 0.07, z + 0.01), paint("stone"), 0.02, 3)


def house(w, d, h, roof_h, wall="wall", roof="coral", door="slate", ridge="Y", lit=True, chimney=True, flowers="rose", rows=5):
    stone, side = paint("stone"), paint(wall, 0.5, 0.04, 0.12)
    top = 0.06 + h
    front = -d / 2 - 0.012
    box((w + 0.07, d + 0.07, 0.12), (0, 0, 0.06), stone, 0.03, 4)
    box((w, d, h), (0, 0, 0.06 + h / 2), side, 0.04, 5)
    _gable_wall(w - 0.03, d - 0.02, roof_h - 0.02, (0, 0, top - 0.03), side, ridge)
    _roof(w, d, roof_h, (0, 0, top - 0.01), roof, ridge, rows)
    if ridge == "Y":
        _door((0, front, 0.06), door)
        for s in (-1, 1):
            _window((s * w * 0.32, front, 0.52), 0.22, 0.26, lit, flowers)
        cyl(0.095, 0.05, (0, front, top + roof_h * 0.36), paint("white"), 0.012, (90, 0, 0))
        cyl(0.068, 0.06, (0, front - 0.008, top + roof_h * 0.36), _pane(lit), 0.008, (90, 0, 0))
    else:
        _door((-w * 0.24, front, 0.06), door)
        for x in (0.10, 0.34):
            _window((w * x, front, 0.52), 0.22, 0.26, lit, flowers)
    if chimney:
        x, y = (w * 0.27, 0.0) if ridge == "Y" else (w * 0.30, d * 0.10)
        z = top + roof_h * 0.62
        box((0.20, 0.20, 0.62), (x, y, z), stone, 0.025, 4)
        box((0.265, 0.265, 0.075), (x, y, z + 0.32), paint("#C9BBA4"), 0.022, 4)
        box((0.13, 0.13, 0.03), (x, y, z + 0.352), paint("#6B5B4E"), 0.01, 3)


# ---------------------------------------------------------------- the market stall
def _cabbage(loc):
    with group(loc):
        ball(0.105, (0, 0, 0.095), paint("#B9D98B", 0.5, 0.08, 0.15))
        for i in range(5):
            a = 2 * math.pi * i / 5 + 0.3
            ball(0.095, (0.055 * math.cos(a), 0.055 * math.sin(a), 0.075), paint("leaf2" if i % 2 else "#A7CF78", 0.5, 0.08, 0.15), (1, 1, 0.9))


def _jar(loc, color):
    with group(loc):
        lathe(smooth_profile([(0.0, 0.0), (0.07, 0.005), (0.083, 0.05), (0.083, 0.14), (0.058, 0.185), (0.058, 0.2), (0.0, 0.2)], 6), (0, 0, 0), gloss(color))
        cyl(0.07, 0.045, (0, 0, 0.215), paint("cream"), 0.012)


def _scales(loc):
    k = metal()
    with group(loc):
        cyl(0.10, 0.035, (0, 0, 0.018), k, 0.01)
        cyl(0.015, 0.34, (0, 0, 0.19), k, 0.003)
        ball(0.03, (0, 0, 0.37), k)
        tube([(-0.2, 0, 0.32), (0, 0, 0.352), (0.2, 0, 0.32)], 0.012, k)
        for x in (-0.2, 0.2):
            for dx in (-0.06, 0.06):
                tube([(x, 0, 0.32), (x + dx, 0, 0.17)], 0.004, k)
            lathe([(0.0, 0.0), (0.05, 0.006), (0.085, 0.032), (0.09, 0.036), (0.05, 0.018), (0.0, 0.012)], (x, 0, 0.145), k)


def stall(w=2.5):
    post, plank = wood(axis="Z"), wood()
    for x in (-1, 1):
        cyl(0.045, 1.46, (x * (w / 2 - 0.07), 0.62, 0.73), post, 0.008)
        cyl(0.045, 1.14, (x * (w / 2 - 0.07), -0.10, 0.57), post, 0.008)
    n = 9
    pw = (w - 0.12) / n
    for i in range(n):
        box((pw * 0.965, 0.07, 0.50), (-w / 2 + 0.06 + pw * (i + 0.5), -0.40, 0.27), post, 0.014, 3)
    box((w - 0.14, 0.60, 0.44), (0, -0.10, 0.24), plank, 0.02, 3)
    box((w + 0.10, 0.78, 0.065), (0, -0.14, 0.545), plank, 0.022, 4)
    sw = (w + 0.22) / n         # awning: striped boards sloping to the front, scalloped lip
    for i in range(n):
        c = paint("cream" if i % 2 else "coral", 0.5, 0.05, 0.12, axis="Y")
        x = -(w + 0.22) / 2 + sw * (i + 0.5)
        box((sw * 0.99, 0.98, 0.045), (x, 0.28, 1.33), c, 0.012, 3, (22, 0, 0))
        half = sw * 0.495
        lip = [(-half * math.cos(math.pi * j / 12), -0.055 - 0.10 * math.sin(math.pi * j / 12)) for j in range(13)]
        plate([(-half, 0.02)] + lip + [(half, 0.02)], 0.04, (x, -0.185, 1.145), c, (90, 0, 0), 0.010)
    z = 0.578
    for x, y in ((-1.0, -0.22), (-0.80, -0.36), (-0.74, -0.12)):
        _cabbage((x, y, z))
    for i, c in enumerate(("mustard", "plum", "mustard")):
        _jar((0.62 + i * 0.20, -0.30 + 0.05 * (i % 2), z), c)
    _scales((0.0, -0.26, z))


# ---------------------------------------------------------------- one building per chapter, by its number on the screen
def ch01():
    """First steps: Marta's orchard cottage."""
    with group(scale=1.25):
        with group((-0.32, 0.12, 0)):
            house(1.25, 1.0, 0.66, 0.52, door="sage")
        tree_leaf((0.86, 0.05, 0), 1.0, 3, fruit=True)


def ch02():
    """Loops: three times the same apple tree in Marta's orchard."""
    with group(scale=1.25):
        for x in (-0.80, 0.0, 0.80):
            tree_leaf((x, 0, 0), 0.98, 3, fruit=True)


def ch03():
    """Conditions: Ivan's sheep farm."""
    with group(scale=1.25):
        with group((-0.42, 0.28, 0)):
            house(1.15, 0.95, 0.72, 0.50, wall="#C9604F", roof="#6E5548", door="white", lit=False, chimney=False, flowers=None)
        sheep((0.52, -0.02, 0), 40)
        sheep((0.90, 0.38, 0), -30, 0.92)
        fence((0.22, -0.48), (1.18, -0.48), 4)
        fence((1.18, -0.48), (1.18, 0.62), 4, first=1)


def ch10():
    """Dictionaries: Olga's market."""
    with group(rot=-2):
        stall()


HOUSES = [
    dict(rot=6, w=1.65, d=1.2, h=0.86, roof_h=0.64, roof="coral", door="slate"),
    dict(rot=-5, w=1.55, d=1.1, h=0.84, roof_h=0.52, wall="#FBE7CB", roof="slate", door="mustard", ridge="X", flowers="white", rows=6),
    dict(rot=-7, w=1.25, d=1.0, h=0.80, roof_h=0.55, wall="#F6E3D8", roof="mustard", door="plum", chimney=False),
    dict(rot=4, w=1.35, d=1.0, h=0.82, roof_h=0.55, roof="#6E9C78", door="coral", ridge="X"),
]


def village_house(i):
    look = dict(HOUSES[i])
    with group(rot=look.pop("rot")):
        house(**look)
