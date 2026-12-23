"""From a toy to a picture on paper: photograph it, trace its edges with a pencil, and lay its shadow softly on the ground.

Every picture is made in four steps: photo -> pencil line -> the line laid over the photo at half strength -> grey shadow.
Colours are straight (not premultiplied) sRGB between 0 and 1, height x width x channels.
"""
import os
import tempfile

import bpy
import numpy as np
from PIL import Image, ImageFilter

LINE = np.array([33, 34.6, 48.7], np.float32) / 255     # graphite over paint
LINE_OPACITY = 0.35                                     # of a line pressed at full strength
SHADOW = np.array([34, 38, 38], np.float32) / 255
SHINE = 1.6
DEEPEST = 0.34          # darkest shade of the paint the game colours
LINE_UNIT = 84.0        # the pencil was tuned on a screen with 84 px cells ...
LINE_SCALE = 3          # ... traced at three times that size


# ---------------------------------------------------------------- photographs
def _render(transparent):
    """Render the scene and read it back with 16 bits. bpy cannot hand over the pixels directly."""
    r = bpy.context.scene.render
    r.film_transparent = transparent
    s = r.image_settings
    s.file_format, s.color_mode, s.color_depth, s.compression = "PNG", "RGBA", "16", 0
    with tempfile.TemporaryDirectory() as folder:
        r.filepath = os.path.join(folder, "shot.png")
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(r.filepath)
        im.colorspace_settings.name = "Non-Color"
        im.alpha_mode = "CHANNEL_PACKED"
        a = np.empty(len(im.pixels), np.float32)
        im.pixels.foreach_get(a)
        w, h = im.size
        bpy.data.images.remove(im)
    return a.reshape(h, w, 4)[::-1].copy()


def photo(samples):
    c = bpy.context.scene.cycles
    c.samples, c.use_denoising, c.use_adaptive_sampling = samples, True, True
    return _render(True)


def _emission(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], nt.nodes.new("ShaderNodeOutputMaterial").inputs[0])
    return m, nt, em


def _flat_scene():
    """Settings for pictures that hold data instead of light."""
    sc = bpy.context.scene
    sc.cycles.use_denoising, sc.cycles.use_adaptive_sampling, sc.cycles.max_bounces = False, False, 0
    sc.view_settings.view_transform = "Raw"
    sc.world = None


def coverage():
    """How much of each pixel the toy fills, without its shadow."""
    _flat_scene()
    bpy.context.scene.cycles.samples = 64
    bpy.context.view_layer.material_override = _emission("white")[0]
    a = _render(True)[..., 3]
    bpy.context.view_layer.material_override = None
    return a


def painted_area(is_wanted):
    """How much of each pixel shows one of the wanted materials. Rubbed-off paint does not count.

    Changes the materials for good: take the photo first.
    """
    _flat_scene()
    bpy.context.scene.cycles.samples = 64
    for m in list(bpy.data.materials):
        nt = m.node_tree
        if not nt or "Principled BSDF" not in nt.nodes:
            continue
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs["Color"].default_value = (1, 1, 1, 1) if is_wanted(m.name) else (0, 0, 0, 1)
        worn = nt.nodes.get("worn")
        if is_wanted(m.name) and worn:
            nt.links.new(worn.outputs[2], em.inputs["Color"])
            for link in list(worn.inputs[6].links):
                nt.links.remove(link)
            worn.inputs[6].default_value, worn.inputs[7].default_value = (1, 1, 1, 1), (0, 0, 0, 1)
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        nt.links.new(em.outputs[0], out.inputs["Surface"])
    a = _render(True)
    return a[..., 0] * a[..., 3]


# ---------------------------------------------------------------- pencil
def _surface_data(kind, near, far):
    m, nt, em = _emission(kind)
    if kind == "normal":
        g, v = nt.nodes.new("ShaderNodeNewGeometry"), nt.nodes.new("ShaderNodeVectorMath")
        v.operation = "MULTIPLY_ADD"
        v.inputs[1].default_value = v.inputs[2].default_value = (0.5, 0.5, 0.5)
        nt.links.new(g.outputs["Normal"], v.inputs[0])
        nt.links.new(v.outputs[0], em.inputs["Color"])
    elif kind == "depth":
        c, r = nt.nodes.new("ShaderNodeCameraData"), nt.nodes.new("ShaderNodeMapRange")
        r.inputs["From Min"].default_value, r.inputs["From Max"].default_value = near, far
        nt.links.new(c.outputs["View Z Depth"], r.inputs["Value"])
        nt.links.new(r.outputs["Result"], em.inputs["Color"])
    else:       # one random colour per part
        o, w = nt.nodes.new("ShaderNodeObjectInfo"), nt.nodes.new("ShaderNodeTexWhiteNoise")
        w.noise_dimensions = "1D"
        nt.links.new(o.outputs["Random"], w.inputs["W"])
        nt.links.new(w.outputs["Color"], em.inputs["Color"])
    return m


def _noise(shape, size, seed, amount):
    h, w = shape
    g = np.random.default_rng(seed).random((int(h / size) + 3, int(w / size) + 3)).astype(np.float32)
    return (np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC)) - 0.5) * 2 * amount


def _spread(m, r):
    return np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * r + 1)), np.float32) / 255


def pencil(res, unit):
    """Trace the edges of what the camera sees: how hard the pencil presses on each pixel.

    res: size of the finished picture. unit: its pixels per LINE_UNIT-sized cell; larger = finer line.
    """
    sc = bpy.context.scene
    k = LINE_UNIT * LINE_SCALE / unit
    full = sc.render.resolution_x, sc.render.resolution_y
    sc.render.resolution_x, sc.render.resolution_y = (max(1, round(v * k)) for v in res)
    _flat_scene()
    sc.cycles.samples, sc.cycles.pixel_filter_type, sc.cycles.filter_width = 1, "BOX", 0.01
    for o in sc.objects:
        if o.get("no_line"):
            o.hide_render = True
    d = sc.camera.location.length
    data = {}
    for kind in ("normal", "depth", "id"):
        bpy.context.view_layer.material_override = _surface_data(kind, d - 14, d + 14)
        data[kind] = _render(False)[..., :3]
    bpy.context.view_layer.material_override = None
    sc.render.resolution_x, sc.render.resolution_y = full
    line = _edges(data["normal"] * 2 - 1, data["depth"][..., 0] * 28, data["id"])
    return np.asarray(Image.fromarray(line).resize(res, Image.LANCZOS)).clip(0, 1)


def _edges(normal, depth, part):
    h, w = depth.shape
    s, k = LINE_SCALE, round(LINE_SCALE / 2)
    outline, inner = np.zeros((h, w), np.float32), np.zeros((h, w), np.float32)
    for dy, dx in ((0, k), (k, 0)):
        a, b = (slice(0, h - dy), slice(0, w - dx)), (slice(dy, h), slice(dx, w))
        step = np.abs(depth[a] - depth[b]) > 0.16
        bend = np.clip((1 - (normal[a] * normal[b]).sum(-1) - 0.10) / 0.25, 0, 1)
        seam = (np.abs(part[a] - part[b]).max(-1) > 0.02) * 0.8
        outline[a] = np.maximum(outline[a], step)
        inner[a] = np.maximum(inner[a], np.maximum(bend, seam))
    line = np.maximum(_spread(outline, int(s * 0.5)), inner * 0.8)
    # a hand is never quite straight, and graphite is never quite even
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = np.clip(xx + _noise((h, w), s * 16, 1, s * 0.75), 0, w - 1).astype(int)
    v = np.clip(yy + _noise((h, w), s * 16, 2, s * 0.75), 0, h - 1).astype(int)
    press = 0.95 + _noise((h, w), s * 5, 3, 0.24) + _noise((h, w), max(1.0, s * 0.7), 4, 0.30)
    return (line[v, u] * np.clip(press, 0.25, 1)).astype(np.float32)


# ---------------------------------------------------------------- the finished picture
def over(top, top_a, base, base_a):
    """Lay one colour over a picture. Returns straight colour and alpha."""
    a = top_a + base_a * (1 - top_a)
    c = (top * top_a[..., None] + base * (base_a * (1 - top_a))[..., None]) / np.maximum(a, 1e-4)[..., None]
    return c, a


def split_shadow(shot, cover):
    """The photo holds the toy and its shadow in one alpha. Returns the toy's colour and the shadow behind it."""
    a = shot[..., 3]
    toy = shot[..., :3] * (a / np.maximum(cover, 1e-3))[..., None]
    toy = np.where(cover[..., None] > 0.02, toy, shot[..., :3]).clip(0, 1)
    shadow = np.clip((a - cover) / np.maximum(1 - cover, 0.02), 0, 1)
    return toy, shadow


def tintable(toy, mask, grey):
    """Paint photographed in grey -> white, ready to be multiplied by a colour.

    A colour can only be multiplied darker, so where the light is brighter than plain white the mask lets some of
    the white through. That keeps the shine on the edges. Paint is never quite black either: parts of the body lie
    inside the head, and a tilting head can uncover them.
    """
    white = toy / grey
    shine = np.clip((white.mean(-1) - 1) * SHINE, 0, 0.45)
    toy = toy * (1 - mask[..., None]) + white.clip(DEEPEST, 1) * mask[..., None]
    return toy, mask * (1 - shine)


def soft_shadow(shadow, strength):
    """Neutral grey, without the haze that reaches the borders of the picture.

    The renderer darkens light but the game blends screen colours, so the same number would come out too dark there.
    """
    h, w = shadow.shape
    y, x = np.mgrid[0:h, 0:w]
    border = np.minimum.reduce([x, w - 1 - x, y, h - 1 - y]) / (0.06 * min(w, h))
    s = np.clip((shadow - 0.05) / 0.95, 0, 1) * np.clip(border, 0, 1)
    return (1 - (1 - s) ** 0.72) * strength


def finish(toy, cover, shadow, line):
    base, a = over(toy, cover, SHADOW, shadow)
    return over(LINE, line * LINE_OPACITY, base, a)


def save(path, color, alpha):
    px = np.dstack([color, alpha]).clip(0, 1)
    px[px[..., 3] < 1.5 / 255] = 0
    Image.fromarray((px * 255 + 0.5).astype(np.uint8), "RGBA").save(path, optimize=True)
