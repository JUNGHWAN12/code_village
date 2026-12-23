"""Make the pictures of the game: assets/sprites/*.png and assets/sprites.json.

python art/make.py                          everything
python art/make.py --only robot_090,tile_*  some of them, by name or pattern
python art/make.py --new                    only what is not there yet (goes on after a stop)
"""
import argparse
import fnmatch
import json
import math
import os
import subprocess
import sys
import threading
from dataclasses import dataclass, field
from pathlib import Path
from typing import Callable

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
OUT = HERE.parent / "assets" / "sprites"
INDEX = HERE.parent / "assets" / "sprites.json"
CELL = 192              # pixels per cell of everything that stands in the village
MARGIN = 0.15           # free space around a toy, in cells
TILE = 1.02             # width of a tile's picture in cells: neighbours overlap a little, so no gap can open
MARK = "@picture "      # a worker process reports a finished picture on a line that starts like this
LAWN, PLANK = "#A0AA8A", "#EADCC4"


@dataclass
class Picture:
    build: Callable
    cell: float = CELL                  # pixels per unit
    pitch: float = 50.0                 # how far the camera looks down
    frame: tuple = None                 # (width, height, middle of the picture as x, y, z); None = around the toy
    foot: tuple = None                  # None = where the model's origin lands
    ground: str = LAWN                  # colour that shines up from below; None = the toy floats and has no shadow
    shadow: float = 0.9
    line: float = CELL                  # see ink.pencil: a larger number is a finer line
    joins: bool = False                 # neighbours run on: the layers "end" and "run" of models.tile()
    light: dict = field(default_factory=dict)
    layer: str = ""                     # photograph only this layer of the model ...
    unseen: tuple = ()                  # ... while these layers still throw their shadows on it


def pictures():
    """Every picture made from a model, by name."""
    from kit import buildings, models, scenery
    p = {}
    robot = dict(frame=(365, 326, (0, 0.35, 0)), ground=PLANK)
    for a in range(0, 360, 15):         # 0 = north, clockwise
        p["robot_%03d" % a] = Picture(lambda a=a: models.robot(180 - a), layer="body", unseen=("head", "arrow"), **robot)
        p["arrow_%03d" % a] = Picture(lambda a=a: models.robot(180 - a), layer="arrow", unseen=("head",), shadow=0, **robot)
    p["robot_head"] = Picture(lambda: models.robot(0), layer="head", unseen=("body",), shadow=0, **robot)

    for i, seed in enumerate((3, 4, 6, 9)):
        p["tile_%d" % i] = Picture(lambda s=seed: models.tile(s), joins=True)
    for item, build in models.ITEMS.items():
        p[item] = Picture(lambda b=build: scaled(1.12, b), ground=PLANK)
        p["icon_" + item] = Picture(build, cell=208, pitch=40, frame=(192, 192, (0, 0.20 if item == "carrot" else 0.16, 0)), ground=None, line=130)
        p["box_" + item] = Picture(lambda i=item: models.crate_with(i), cell=300, pitch=22, frame=(408, 330, (0.05, 0, 0.36)),
                                   ground="#FBFCFA", shadow=0.55, line=130, light=dict(sun=2.35, sky=0.80, elevation=52.0))
    p["flag"] = Picture(models.flag, ground=PLANK)

    for who in models.VILLAGERS:
        p[who] = Picture(lambda w=who: models.villager(w, rot=-8, scale=1.12))
        for mood in models.MOODS:       # a bust for the 116 x 122 corner of the request, four times that size
            p["%s_%s" % (who, mood)] = Picture(lambda w=who, m=mood: models.villager(w, m, lean=0), cell=522, pitch=6,
                                               frame=(464, 488, (0, 0, 0.823)), foot=(232, 488), ground=None, line=170)

    for name in ("ch01", "ch03", "ch10"):
        p[name] = Picture(getattr(buildings, name))
    for i in range(len(buildings.HOUSES)):
        p["house_%d" % i] = Picture(lambda i=i: buildings.village_house(i))
    for i in range(len(scenery.TREES)):
        p["tree_%d" % i] = Picture(lambda i=i: scenery.tree(i), shadow=0.75)
    p["lamp"], p["bench"], p["duck"] = (Picture(f) for f in (scenery.lamp, scenery.bench, scenery.duck))
    p["fence"] = Picture(lambda: scenery.fence((-0.5, 0), (0.5, 0), 3))
    p["button_run"] = Picture(lambda: models.button(142, 60, 18), ground="#FBFCFA", shadow=0.55)
    return p


def scaled(s, build):
    from kit import toy
    with toy.group(scale=s):
        build()


def drawn():
    """Every picture that needs no model."""
    import brushes
    d = {name: lambda n=name: brushes.brush_sheet(n) for name in brushes.BRUSHES}
    d.update({"tuft_%d" % i: lambda i=i: brushes.tuft(i, CELL) for i in range(len(brushes.TUFT_WIDTHS))})
    return d


# ---------------------------------------------------------------- one picture
def fit_frame(pic, elevation):
    """Room for the toy, its margin and its shadow."""
    import bpy
    from kit import toy
    s, c = math.sin(math.radians(pic.pitch)), math.cos(math.radians(pic.pitch))
    sun = toy.sun_direction(elevation)
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    us, vs = [], []
    for o in bpy.context.scene.objects:
        if o.type not in ("MESH", "CURVE"):
            continue
        ev = o.evaluated_get(deps)
        me = ev.to_mesh()
        for vert in me.vertices:
            q = ev.matrix_world @ vert.co
            blur = MARGIN + 0.16 * max(0.0, q.z)
            gx, gy = q.x - sun.x / sun.z * q.z, (q.y - sun.y / sun.z * q.z) * s
            u, v = q.x, q.y * s + q.z * c
            us += [u - MARGIN, u + MARGIN] + ([gx - blur, gx + blur] if pic.shadow else [])
            vs += [v - MARGIN, v + MARGIN] + ([gy - blur, gy + blur] if pic.shadow else [])
        ev.to_mesh_clear()
    w, h = (math.ceil((max(a) - min(a)) * pic.cell) for a in (us, vs))
    return w, h, ((max(us) + min(us)) / 2, (max(vs) + min(vs)) / 2 / s, 0)


def show_layer(pic):
    """Hide the other layers, or only take them out of the camera's sight."""
    import bpy
    for o in bpy.context.scene.objects:
        if pic.layer and "layer" in o and o["layer"] != pic.layer:
            if o["layer"] in pic.unseen:
                o.visible_camera = False
            else:
                o.hide_render = True


def show_only(which):
    """One of two versions of a part."""
    import bpy
    for o in bpy.context.scene.objects:
        if o.get("layer") in ("end", "run"):
            o.hide_render = o["layer"] != which


def make(name, pic, samples, threads):
    """Photograph, trace, lay over, soften the shadow. Returns {picture name: info}."""
    import bpy
    import numpy as np
    import ink
    from kit import toy
    toy.reset(threads)
    pic.build()
    toy.light(**pic.light)
    w, h, middle = pic.frame or fit_frame(pic, pic.light.get("elevation", 57.0))
    toy.camera(middle, pic.cell, (w, h), pic.pitch)
    show_layer(pic)
    floor = None
    if pic.ground:
        floor = toy.shadow_floor(pic.ground)
        floor.visible_camera = pic.shadow > 0
    if pic.joins:
        show_only("end")
        end_shot = ink.photo(samples)
        show_only("run")
    shot = ink.photo(samples)
    if floor:
        floor.hide_render = True
    cover = ink.coverage()
    toy_color, shadow = ink.split_shadow(shot, cover)
    if pic.joins:       # the middle of the endless tray with the shadow of one that ends here. Tiles are laid from
        # left to right: a shadow on the left would fall on the neighbour, one on the right goes under it
        show_only("end")
        end_shadow = ink.split_shadow(end_shot, ink.coverage())[1]
        show_only("run")
        beyond = abs(np.arange(w) + 0.5 - w / 2 + middle[0] * pic.cell) > TILE * pic.cell / 2
        cover[:, beyond] = 0
        shadow[:, beyond] = end_shadow[:, beyond]
        shadow[:, :np.argmin(beyond)] = 0
    out = {}
    if pic.layer in ("body", "head"):
        mask = np.clip(ink.painted_area(lambda m: m.startswith("paint_" + toy.TINT)) / np.maximum(cover, 1e-3), 0, 1) * (cover > 0.02)
        toy_color, mask = ink.tintable(toy_color, mask, int(toy.TINT_GREY[1:3], 16) / 255)
        out[name + "_m"] = (np.repeat(mask[..., None], 3, -1), mask)
    if pic.layer == "head":
        area = ink.painted_area(lambda m: m.startswith("screen_"))
        out["robot_screen"] = (np.repeat(area[..., None], 3, -1), area)
    line = ink.pencil((w, h), pic.line)
    if pic.joins:
        line[:, beyond] = 0
    out[name] = ink.finish(toy_color, cover, ink.soft_shadow(shadow, pic.shadow), line)

    foot = pic.foot
    if not foot:
        up = middle[1] * math.sin(math.radians(pic.pitch)) + middle[2] * math.cos(math.radians(pic.pitch))
        foot = (w / 2 - middle[0] * pic.cell, h / 2 + up * pic.cell)
    box = bounds(cover > 0.05)
    if pic.frame:
        crop = (0, 0, w, h)
    else:           # give back the room the shadow did not need
        m = round(MARGIN * pic.cell)
        seen = bounds(out[name][1] > 1.5 / 255)
        crop = (max(0, min(box[0] - m, seen[0] - 2)), max(0, min(box[1] - m, seen[1] - 2)),
                min(w, max(box[2] + m, seen[2] + 2)), min(h, max(box[3] + m, seen[3] + 2)))
    info = {"w": crop[2] - crop[0], "h": crop[3] - crop[1], "foot": [round(foot[0] - crop[0], 1), round(foot[1] - crop[1], 1)],
            "box": [box[0] - crop[0], box[1] - crop[1], box[2] - box[0], box[3] - box[1]], "cell": pic.cell}
    for n, (color, alpha) in out.items():
        cut = slice(crop[1], crop[3]), slice(crop[0], crop[2])
        ink.save(OUT / (n + ".png"), color[cut], alpha[cut])
    return {n: info for n in out}


def bounds(mask):
    """Left, top, right, bottom of the true pixels."""
    import numpy as np
    ys, xs = np.nonzero(mask)
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def draw(name, paint):
    im, info = paint()
    im.save(OUT / (name + ".png"), optimize=True)
    left, top, right, bottom = im.getchannel("A").getbbox()
    return {name: {"w": im.width, "h": im.height, "foot": [round(v, 1) for v in info.pop("foot")], "box": [left, top, right - left, bottom - top], **info}}


# ---------------------------------------------------------------- all pictures
def work(names, samples, threads):
    toys, flat = pictures(), drawn()
    for name in names:
        made = draw(name, flat[name]) if name in flat else make(name, toys[name], samples, threads)
        print(MARK + json.dumps(made), flush=True)


def read_index():
    return json.loads(INDEX.read_text("utf-8")) if INDEX.exists() else {}


def write_index(index):
    rows = ",\n".join("%s: %s" % (json.dumps(k), json.dumps(index[k])) for k in sorted(index))
    INDEX.write_text("{\n%s\n}\n" % rows, "utf-8", newline="\n")


def follow(process, index, lock, count):
    for line in process.stdout:
        if line.startswith(MARK):
            made = json.loads(line[len(MARK):])
            with lock:
                index.update(made)
                write_index(index)
                count[0] += 1
                print("%3d/%d %s" % (count[0], count[1], ", ".join(made)), flush=True)
        elif "Error" in line or "Traceback" in line:
            print(line, end="", file=sys.stderr, flush=True)


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--only", default="*", help="names or patterns with *, separated by commas")
    a.add_argument("--samples", type=int, default=48)
    a.add_argument("--new", action="store_true", help="skip pictures that are already there")
    a.add_argument("--jobs", type=int, default=2, help="pictures rendered at the same time")
    a.add_argument("--worker", action="store_true", help=argparse.SUPPRESS)
    a.add_argument("--threads", type=int, default=0, help=argparse.SUPPRESS)
    o = a.parse_args()
    if o.worker:
        return work(o.only.split(","), o.samples, o.threads)

    wanted = o.only.split(",")
    names = [n for n in [*drawn(), *pictures()] if any(fnmatch.fnmatch(n, w.strip()) for w in wanted)]
    index = read_index()
    if o.new:
        names = [n for n in names if n not in index or not (OUT / (n + ".png")).exists()]
    if not names:
        sys.exit("nothing to make for " + o.only)
    OUT.mkdir(parents=True, exist_ok=True)
    jobs = min(o.jobs, len(names))
    threads = max(1, (os.cpu_count() or 2) // jobs)
    lock, count, running = threading.Lock(), [0, len(names)], []
    for i in range(jobs):
        cmd = [sys.executable, "-X", "utf8", str(HERE / "make.py"), "--worker", "--only", ",".join(names[i::jobs]), "--samples", str(o.samples), "--threads", str(threads)]
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
        t = threading.Thread(target=follow, args=(p, index, lock, count))
        t.start()
        running.append((p, t))
    for p, t in running:
        t.join()
        p.wait()
    if any(p.returncode for p, _t in running):
        sys.exit("a worker stopped early; run again with --new to go on")


if __name__ == "__main__":
    main()
