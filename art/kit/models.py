"""Robot, villagers and things on the road. Every model faces south (toward the camera) and stands on z = 0."""
import math
import random

import bmesh

from .toy import (PITCH, TINT, add_mesh, ball, box, cyl, gloss, glow, group, lathe, lathe_arc, layer, metal, paint, plate,
                  rounded, screen, smooth_profile, thicken, tube, wood)


# ---------------------------------------------------------------- robot
HEAD_TILT = 24
ARROW = [(-0.205, -0.045), (0.015, -0.045), (0.015, -0.132), (0.225, 0.0), (0.015, 0.132), (0.015, 0.045), (-0.205, 0.045)]


def robot(turn, lean=8):
    """Three layers: the body and the arrow turn, the head is a screen and always looks at the player.

    turn: 0 = facing the camera, 90 = east, 180 = north.
    """
    with group(lean=lean):
        with layer("body"):
            _robot_body(turn)
        with layer("head"):
            _robot_head()
        with layer("arrow"):
            _robot_arrow(turn)


def _robot_body(turn):
    with group(rot=turn):
        cream, wheel = paint("cream"), wood(axis="Y")
        box((0.54, 0.62, 0.20), (0, 0, 0.235), paint(TINT), 0.085, 7)
        box((0.565, 0.645, 0.055), (0, 0, 0.165), cream, 0.026, 4)
        # nose: which way it drives
        box((0.34, 0.12, 0.115), (0, -0.335, 0.225), cream, 0.05, 5)
        for x in (-0.095, 0.095):
            cyl(0.038, 0.03, (x, -0.396, 0.232), metal(), 0.008, (90, 0, 0))
            cyl(0.026, 0.034, (x, -0.399, 0.232), glow("mint"), 0.006, (90, 0, 0))
        for x in (-1, 1):
            for y in (-0.185, 0.185):
                cyl(0.135, 0.085, (x * 0.315, y, 0.135), wheel, 0.026, (0, 90, 0))
                cyl(0.05, 0.03, (x * 0.365, y, 0.135), metal(), 0.012, (0, 90, 0))
        # wind-up key on the back
        cyl(0.05, 0.05, (0, 0.325, 0.27), metal(), 0.012, (90, 0, 0))
        cyl(0.022, 0.16, (0, 0.40, 0.27), metal(), 0.005, (90, 0, 0))
        for x in (-1, 1):
            tube([(x * 0.03, 0, 0), (x * 0.10, 0, 0.055), (x * 0.165, 0, 0), (x * 0.10, 0, -0.055)], 0.021, metal(), True, loc=(0, 0.47, 0.27))


def _robot_head():
    with group((0, 0.02, 0.335)):
        cyl(0.085, 0.07, (0, 0, 0.02), metal(), 0.012)
        with group((0, 0, 0.05), lean=HEAD_TILT):
            box((0.66, 0.47, 0.47), (0, 0.035, 0.225), paint(TINT), 0.125, 9)
            plate(rounded(0.575, 0.385, 0.105), 0.05, (0, -0.192, 0.225), paint("cream"), (90, 0, 0), 0.018, 4)
            plate(rounded(0.485, 0.295, 0.08), 0.03, (0, -0.215, 0.225), screen(), (90, 0, 0), 0.010, 3)
            for x in (-1, 1):
                cyl(0.105, 0.06, (x * 0.345, 0.0, 0.225), wood(axis="Z"), 0.02, (0, 90, 0))
                cyl(0.045, 0.03, (x * 0.382, 0.0, 0.225), metal(), 0.012, (0, 90, 0))


def _robot_arrow(turn):
    """Weather vane on top of the (tilted) head: always points the way the body drives."""
    a, h = math.radians(HEAD_TILT), 0.455
    with group((0, 0.02 + h * math.sin(a), 0.385 + h * math.cos(a))):
        cyl(0.020, 0.185, (0, 0, 0.107), metal(), 0.003)
        ball(0.028, (0, 0.012, 0.222), metal())
        with group((0, 0.030, 0.185), turn - 90):       # cream rim, moved back so that it shows evenly on screen
            rim = [(x * 1.12 + (0.006 if x > 0.1 else -0.012), y * 1.30) for x, y in ARROW]
            plate(rim, 0.030, (0, 0, 0), paint("cream", 0.5, 0.0), bevel=0.012)
        with group((0, 0.012, 0.200), turn - 90):
            plate(ARROW, 0.046, (0, 0, 0), paint("#F4B024", 0.35, 0.02, 0.04, 0.4), bevel=0.018, seg=4)


# ---------------------------------------------------------------- villagers (peg dolls)
MOODS = ("idle", "talk", "happy", "worry")
BODY = smooth_profile([(0.262, 0.0), (0.285, 0.05), (0.262, 0.24), (0.205, 0.44), (0.15, 0.585), (0.095, 0.66)], 8)
HEAD = (0, 0, 0.83)
HEAD_R = 0.232


def _body_radius(z):
    for (r0, z0), (r1, z1) in zip(BODY, BODY[1:]):
        if z0 <= z <= z1:
            return r0 + (r1 - r0) * (z - z0) / max(1e-6, z1 - z0)
    return BODY[-1][0]


def on_head(az, el, r=HEAD_R, center=HEAD):
    """A point on the head: degrees to the right of the nose, degrees up."""
    a, e = math.radians(az), math.radians(el)
    return (center[0] + r * math.sin(a) * math.cos(e), center[1] - r * math.cos(a) * math.cos(e), center[2] + r * math.sin(e))


def _head_patch(outline, mat, r):
    """A flat painted shape that follows the curve of the head. outline: [(az, el), ...] around its middle."""
    ca, ce = (sum(p[k] for p in outline) / len(outline) for k in (0, 1))
    bm = bmesh.new()
    rows = [[bm.verts.new(on_head(ca, ce, r))]]
    for ring in range(1, 7):
        t = ring / 6
        rows.append([bm.verts.new(on_head(ca + (az - ca) * t, ce + (el - ce) * t, r)) for az, el in outline])
    for a, b in zip(rows, rows[1:]):
        for i in range(len(b)):
            j = (i + 1) % len(b)
            bm.faces.new((a[0], b[i], b[j]) if len(a) == 1 else (a[i], a[j], b[j], b[i]))
    return add_mesh(bm, mat)


def _flat(color):
    return paint(color, 0.55, 0.0, 0.0, 0.0, wear=0)


def _ellipse(az, el, w, h, n=28):
    return [(az + w * math.cos(2 * math.pi * i / n), el + h * math.sin(2 * math.pi * i / n)) for i in range(n)]


def _brow(s, inner, outer, color, r, thick):
    """inner, outer: (az, el) of the two ends."""
    ends = [on_head(s * az, el, r) for az, el in (outer, inner)]
    mid = on_head(s * (inner[0] + outer[0]) / 2, (inner[1] + outer[1]) / 2 + 1.0, r + 0.002)
    tube([ends[0], mid, ends[1]], thick, _flat(color))


def _eyes(mood):
    for s in (-1, 1):
        if mood == "happy":         # laughing eyes, closed into two arches
            tube([on_head(s * 21 + dx, 1.5 + dy, 0.236) for dx, dy in ((-8.5, -1), (-5, 5), (0, 7.5), (5, 5), (8.5, -1))], 0.0120, _flat("ink"))
        else:
            tall = 1.42 if mood == "worry" else 1.25
            ball(0.0265, on_head(s * 21, 4, 0.226), gloss("ink", 0.15), (0.9, 0.55, tall))
            ball(0.0075, on_head(s * 21 - 2.2, 8.5, 0.243), glow("white", 0.6))


def _mouth(mood):
    dark, tongue = _flat("#7C2A2B"), _flat("#E2776C")
    if mood == "talk":
        _head_patch(_ellipse(0, -23.5, 9.5, 9.0), dark, 0.2340)
        _head_patch(_ellipse(0, -28.4, 6.2, 3.3), tongue, 0.2352)
    elif mood == "happy":
        top, w, deep = -13.5, 19.0, 19.0
        smile = [(w * math.cos(math.pi * i / 24), top - deep * math.sin(math.pi * i / 24)) for i in range(25)]
        _head_patch(smile, dark, 0.2340)
        _head_patch([(x * 0.86, top - 0.6 + (y - top) * 0.24) for x, y in smile], _flat("white"), 0.2352)
        _head_patch(_ellipse(0, top - deep * 0.74, 8.0, 3.6), tongue, 0.2352)
    elif mood == "worry":
        tube([on_head(x, -26.0 + 6.0 * (1 - (x / 10) ** 2), 0.2345) for x in (-10, -6.7, -3.3, 0, 3.3, 6.7, 10)], 0.0110, _flat("#7C2A2B"))
    else:
        tube([on_head(x, -16.5 - 6.5 * (1 - (x / 13) ** 2), 0.2345) for x in (-13, -8.7, -4.3, 0, 4.3, 8.7, 13)], 0.0078, _flat("#9C4238"))


def face(mood="idle", brow="hair", glasses=None):
    skin = paint("skin", 0.45, 0.02, 0.03)
    ball(HEAD_R, HEAD, skin)
    ball(0.026, on_head(0, -5, 0.233), skin, (1, 0.8, 0.85))
    _eyes(mood)
    _mouth(mood)
    if mood == "worry":
        ball(0.026, on_head(42, 7, 0.250), gloss("#8CCBEA"), (0.85, 0.55, 1.0))
        ball(0.017, on_head(41, 11.5, 0.250), gloss("#8CCBEA"), (0.70, 0.55, 1.5))
    for s in (-1, 1):
        big = 1.25 if mood == "happy" else 1.0
        ball(0.040 * big, on_head(s * 37, -10, 0.206), paint("blush", 0.6, 0.0, 0.0, 0.0), (1, 0.75, 0.72))
        if mood == "worry":         # drawn together: the inner ends go up
            _brow(s, (9, 25), (29, 14), brow, 0.256, 0.0125)
        elif mood == "talk":
            _brow(s, (14, 25), (29, 23), brow, 0.252, 0.0095)
        else:
            _brow(s, (15, 24), (27, 21), brow, 0.230, 0.0085)
        if glasses:
            tube([(0.058, 0, 0), (0, 0, 0.058), (-0.058, 0, 0), (0, 0, -0.058)], 0.0075, metal(glasses), True, loc=on_head(s * 21, 4, 0.252), rot=(0, 0, s * 18))
    if glasses:
        tube([on_head(-8, 5, 0.262), on_head(8, 5, 0.262)], 0.0065, metal(glasses))


def body(color, trim="cream"):
    lathe(BODY, (0, 0, 0), paint(color, axis="Z"))
    lathe([(0.268, 0.0), (0.293, 0.018), (0.294, 0.055), (0.283, 0.075)], (0, 0, 0), paint(trim))


def arms(color, mood, x=0.255, y=-0.17, z=0.36):
    """x, y, z: where the hands rest. The mood lifts them or brings them together, so that it shows from afar."""
    sleeve, skin = paint(color, axis="Z"), paint("skin", 0.45, 0.02, 0.03)
    for s in (-1, 1):
        elbow, hand = (s * 0.265, -0.05, 0.455), (s * x, y, z)
        if mood == "happy" or (mood == "talk" and s == 1):
            up = 0.67 if mood == "happy" else 0.60
            elbow, hand = (s * 0.285, -0.07, 0.470), (s * 0.345, -0.15, up)
        elif mood == "worry":
            hand = (s * 0.050, -0.275, 0.455)
        tube([(s * 0.148, -0.01, 0.55), elbow, hand], 0.052, sleeve, taper=(1.0, 1.0, 0.9))
        ball(0.054, hand, skin)


def hair_cap(color, dy, dz, part):
    """Two balls pushed back and up: where they meet the head is the hairline, parted in the middle."""
    for s in (-1, 1):
        ball(HEAD_R, (s * part, dy, HEAD[2] + dz), paint(color, 0.45, 0.12, 0.2, axis="Z"), (1.03, 1.0, 1.0))


def headscarf(color, dots, opening=47, tilt=95, r=0.290):
    m = paint(color, 0.5, 0.05, 0.1)
    prof = [(r * math.sin(math.radians(t)), r * math.cos(math.radians(t))) for t in [opening + (180 - opening) * i / 24 for i in range(25)]]
    prof[-1] = (0.0, -r)
    c = (0, 0.022, 0.868)
    with group(c, euler=(math.radians(tilt), 0, 0)):
        lathe(prof, (0, 0, 0), m, caps=False)
        rr, zz = prof[0]
        tube([(rr * math.cos(a), rr * math.sin(a), zz) for a in [2 * math.pi * i / 12 for i in range(12)]], 0.021, m, True)
    for az, el in ((-62, 26), (62, 26), (-34, 62), (34, 62), (0, 74), (-80, -8), (80, -8), (-100, 50), (100, 50), (0, 104)):
        ball(0.021, on_head(az, el, r - 0.006, c), _flat(dots))
    ball(0.045, (0, -0.165, 0.622), m, (1, 0.8, 0.85))
    for s in (-1, 1):
        ball(0.082, (s * 0.080, -0.188, 0.590), m, (0.95, 0.30, 0.55), (20, s * 30, 0))


def apron(color="cream", half=46, pocket=True):
    prof = [(r + 0.010, z) for r, z in BODY if 0.10 <= z <= 0.545]
    lathe_arc(prof, -half, half, (0, 0, 0), paint(color, 0.6))
    if pocket:
        box((0.17, 0.02, 0.10), (0, -_body_radius(0.27) - 0.016, 0.27), paint("white", 0.6), 0.012, 3, (-12, 0, 0))


def olga(mood):
    body("navy")
    apron()
    arms("navy", mood, 0.235, -0.175, 0.40)
    face(mood, "#4A2A19")
    hair_cap("hair", 0.018, 0.050, 0.040)
    headscarf("coral", "cream")


def marta(mood):
    body("sage")
    apron("white", 38, False)
    arms("sage", mood, 0.16, -0.235, 0.40)
    face(mood, "#8E9096", "brass")
    hair_cap("#E4E2DE", 0.034, 0.066, 0.05)
    ball(0.105, (0, 0.05, 1.09), paint("#E4E2DE", 0.45, 0.12, 0.2, axis="Z"))
    shawl = [(r + 0.022, z) for r, z in BODY if 0.40 <= z <= 0.62]
    lathe_arc(shawl, -172, 172, (0, 0, 0), paint("lilac", 0.6), 0.03, 48)
    ball(0.035, (0, -0.21, 0.50), metal())


def ivan(mood):
    body("#8FA05A")
    arms("#8FA05A", mood)
    face(mood, "#8A5B1E")
    hair_cap("mustard", 0.045, 0.055, 0.04)
    straw = paint("#E8C983", 0.6)
    cyl(0.33, 0.03, (0, 0.02, 0.98), straw, 0.012, (-8, 0, 0))
    cyl(0.20, 0.14, (0, 0.03, 1.05), straw, 0.05, (-8, 0, 0), r2=0.16)


VILLAGERS = {"granny": marta, "ivan": ivan, "olga": olga}


def villager(who, mood="idle", loc=(0, 0, 0), rot=0, lean=14, scale=1.0):
    with group(loc, rot, scale), group(lean=lean):
        VILLAGERS[who](mood)


# ---------------------------------------------------------------- things to pick up
def apple(lean=10):
    with group(rot=18), group(lean=lean):
        prof = smooth_profile([(0.0, 0.028), (0.075, 0.0), (0.165, 0.05), (0.212, 0.165), (0.188, 0.285), (0.105, 0.338), (0.038, 0.312), (0.0, 0.272)], 9)
        lathe(prof, (0, 0, 0), gloss("apple", 0.22))
        tube([(0, 0, 0.27), (0.008, 0, 0.35), (0.032, 0.006, 0.415)], 0.0155, paint("trunk"), taper=(0.8, 0.9, 1.25))
        length, half, n = 0.185, 0.044, 14
        leaf = [(length * i / n, half * math.sin(math.pi * (i / n) ** 0.8)) for i in range(n + 1)]
        leaf += [(x, -y) for x, y in reversed(leaf[1:-1])]
        plate(leaf, 0.02, (0.022, -0.004, 0.375), paint("leaf", 0.45, 0.06, 0.1), (18, -24, -14), 0.008)


def carrot():
    with group((-0.135, -0.125, 0.105), euler=(math.radians(-68), 0, math.radians(-46))):
        prof = smooth_profile([(0.0, -0.03), (0.032, 0.0), (0.066, 0.12), (0.098, 0.27), (0.118, 0.385), (0.098, 0.45), (0.045, 0.468), (0.0, 0.462)], 9)
        lathe(prof, (0, 0, 0), gloss("carrot", 0.30))
        for z, a in ((0.12, 0), (0.205, 70), (0.285, -30), (0.36, 40)):
            r = 0.066 + (z - 0.12) * 0.205
            tube([(r * math.sin(t), -r * math.cos(t), z) for t in [math.radians(a + d) for d in (-50, -20, 10, 40)]], 0.0055, _flat("#C9620F"))
        for a, length, bend in ((-26, 0.215, 0), (0, 0.265, 12), (25, 0.215, -8), (6, 0.17, 40)):
            b = math.radians(a)
            tube([(0, 0, 0.45), (math.sin(b) * length * 0.5, -0.01 + 0.0008 * bend, 0.45 + math.cos(b) * length * 0.55),
                  (math.sin(b) * length * 1.12, 0.02 - 0.001 * bend, 0.45 + math.cos(b) * length)],
                 0.031, paint("leaf2" if bend > 10 else "leaf"), taper=(0.42, 1.0, 0.52))


def corn(lean=34):
    with group((0, -0.10, 0.03), lean=lean):
        core = smooth_profile([(0.0, 0.0), (0.085, 0.02), (0.122, 0.13), (0.120, 0.26), (0.088, 0.385), (0.040, 0.455), (0.0, 0.47)], 8)
        lathe(core, (0, 0, 0), paint("#DDA019", 0.5))
        for row in range(12):
            z = 0.075 + row * 0.0325
            r = 0.121 * math.sqrt(max(0.06, 1 - (max(0.0, z - 0.19) / 0.285) ** 2))
            for i in range(11):
                a = 2 * math.pi * (i + 0.5 * (row % 2)) / 11
                ball(0.030 * (0.62 + 0.38 * r / 0.121), (r * math.sin(a), -r * math.cos(a), z), gloss("corn", 0.30), (1.08, 0.8, 0.70), (0, 0, math.degrees(a)), 12)
        for side, color in ((-1, "leaf"), (1, "leaf2")):
            husk = smooth_profile([(0.0, 0.0), (0.078, 0.05), (0.108, 0.16), (0.075, 0.29), (0.0, 0.40)], 8)
            lathe(husk, (side * 0.055, -0.060, -0.045), paint(color), (8, side * 27, side * 24), scale=(1, 0.36, 1))
        ball(0.075, (0, -0.02, -0.005), paint("leaf"), (1.1, 1, 0.7))


ITEMS = {"apple": apple, "carrot": carrot, "corn": corn}


def crate_with(item):
    """A wooden box with one thing in it. The game writes the key and the value on it."""
    w, d = 0.94, 0.60
    along, across = wood(scale=0.8), wood(axis="Y", scale=0.8)
    box((w - 0.05, d - 0.05, 0.05), (0, 0, 0.05), along, 0.01)
    box((w - 0.10, d - 0.10, 0.03), (0, 0, 0.26), paint("#D9B982", 0.9, 0.2, 0.5, 0.0), 0.01)
    for s in (-1, 1):
        for h in (0.14, 0.29):
            box((w, 0.045, 0.125), (0, s * (d / 2 - 0.02), h), along, 0.014, 3)
            box((0.045, d, 0.125), (s * (w / 2 - 0.02), 0, h), across, 0.014, 3)
        for t in (-1, 1):
            box((0.07, 0.07, 0.40), (s * (w / 2 - 0.05), t * (d / 2 - 0.05), 0.20), wood(axis="Z"), 0.012, 3)
    with group((0, -0.02, 0.27), scale={"apple": 1.14, "carrot": 1.10, "corn": 1.18}[item]):
        ITEMS[item]()


# ---------------------------------------------------------------- road and goal
def tile(seed):
    """One plank of the road on its piece of base board.

    The base comes twice: "run" goes on past the cell and gives the picture edges that meet the neighbours without
    a seam, "end" stops at the cell and gives the shadow beside a road that ends here.
    In front the base shows a little more; the next row covers that.
    """
    rnd = random.Random(seed * 7919 + 13)
    light, dark = rnd.choice([("#EDD7B0", "#D8BA87"), ("#EDD7B0", "#DEC291"), ("#EAD2A6", "#D5B580")])
    base = wood("#C99F69", "#C49A65")
    for name, width in (("run", 1.8), ("end", 1.02)):
        with layer(name):
            box((width, 1.08, 0.06), (0, -0.02, 0.03), base, 0.026, 4)
    box((0.955, 0.955, 0.10), (0, 0, 0.095), wood(light, dark, "X", 0.8 + rnd.random() * 0.4, 0.5, seed * 3.7), 0.035, 5)


def flag(lean=16):
    """The middle of the white base, as the camera sees it, lands on the foot: the goal ring goes round it."""
    with group((0, -0.031, 0), lean=lean):
        cyl(0.155, 0.06, (0, 0, 0.03), paint("cream"), 0.018)
        cyl(0.105, 0.05, (0, 0, 0.08), paint("violet"), 0.016)
        cyl(0.030, 1.10, (0, 0, 0.60), wood(axis="Z"), 0.004)
        ball(0.055, (0, 0, 1.17), metal())
        bm = bmesh.new()
        rows = []
        for i in range(19):         # a waving pennant
            u = i / 18
            x, half, wave = 0.03 + 0.60 * u, 0.215 * (1 - u) + 0.012, 0.055 * math.sin(u * 5.2)
            rows.append([bm.verts.new((x, wave, 0.90 + half)), bm.verts.new((x, wave, 0.90 - half))])
        for p, q in zip(rows, rows[1:]):
            bm.faces.new((p[0], q[0], q[1], p[1]))
        thicken(add_mesh(bm, paint("violet")), 0.045, 0.018, 4)


def basket():
    """Marta's: oval, of willow, 0.42 cells wide. It has only a cloth in it, or it would look like something to pick up."""
    staves, rows, tall = 18, 6, 0.145
    willow = [paint(c, 0.6, 0.10, 0.2, 0.05, wear=0) for c in ("#C68F4E", "#D9A968")]

    def around(grow, z, n, wave=lambda i: 0.0):
        turn = [2 * math.pi * i / n for i in range(n)]
        return [((0.148 + grow + wave(i)) * math.cos(a), (0.098 + grow + wave(i)) * math.sin(a), z) for i, a in enumerate(turn)]

    def lean(z):
        return 0.034 * math.sin(z / tall * math.pi / 2)

    with group(rot=-7):
        lathe([(0.0, 0.0), (0.138, 0.0), (0.138, 0.02), (0.0, 0.02)], (0, 0, 0), willow[0], scale=(1, 0.65, 1))
        for x, y, _z in around(0, 0, staves):
            out = [(x * (1 + lean(z) / 0.148), y * (1 + lean(z) / 0.098), z) for z in (0.01, tall / 2, tall)]
            tube(out, 0.009, willow[0])
        for row in range(rows):         # over one stave and under the next
            z = 0.014 + row * (tall - 0.014) / rows
            tube(around(lean(z), z, staves, lambda i, r=row: 0.008 * (-1) ** (i + r)), 0.0135, willow[row % 2], True)
        for grow, z in ((lean(tall), tall), (lean(tall) + 0.004, tall + 0.014)):
            tube(around(grow, z, 24), 0.0135, willow[1], True)
        for turn in (0, math.pi):       # the handle: two rods twisted into one
            arch = [math.pi * i / 16 for i in range(17)]
            tube([(0.176 * math.cos(a), 0.008 * math.sin(6 * a + turn), tall + 0.30 * math.sin(a) + 0.006 * math.cos(6 * a + turn)) for a in arch],
                 0.0115, willow[turn > 0])
        cloth = paint("rose", 0.7, 0.05, 0.1, 0.0, wear=0)
        ball(0.15, (0, 0.004, tall - 0.012), cloth, (1.12, 0.74, 0.30))
        # one corner hangs over the rim: from inside, over the edge and down to a tip
        fall = smooth_profile([(0.004, tall + 0.022), (0.036, tall + 0.040), (0.064, tall + 0.022), (0.068, tall - 0.035), (0.056, 0.040)], 5)
        bm = bmesh.new()
        sheet = []
        for i, (far, z) in enumerate(fall):
            half = math.radians(40) * (1 - (i / (len(fall) - 1)) ** 1.5) + 0.03
            turn = [-math.pi / 2 + 0.25 + half * k / 6 for k in range(-6, 7)]
            sheet.append([bm.verts.new(((0.148 + far) * math.cos(a), (0.098 + far) * math.sin(a), z)) for a in turn])
        for a, b in zip(sheet, sheet[1:]):
            for k in range(12):
                bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
        thicken(add_mesh(bm, cloth), 0.010, 0.003, 2)


# ---------------------------------------------------------------- the one button made of wood
def button(w, h, r, unit=84.0, thick=0.17):
    """Plate whose top face covers w x h pixels of the 1600 x 900 screen. The middle of that face lands on the origin."""
    k, up = math.sin(math.radians(PITCH)), math.cos(math.radians(PITCH))
    outline = [(x / unit, y / unit / k) for x, y in rounded(w, h, r, 14)]
    color = paint("#0E968F", 0.42, 0.035, 0.07, 0.08, wear=0)
    color.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.12     # no pale film of sky on it
    plate(outline, thick, (0, -thick * up / k, thick / 2), color, bevel=0.042, seg=6)
