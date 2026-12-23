"""Painted wooden toy kit: materials, shapes, light and camera shared by every picture.

1 unit = 1 cell. X = east, Y = north, Z = up. The camera is orthographic, looks north and 50 degrees down.
"""
import math

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

PITCH = 50.0
WEAR = 0.55             # how far the paint is rubbed off the edges of blocks, so the birch shows
TINT = "tint"           # paint colour of the parts the game colours itself
TINT_GREY = "#BCBCBC"   # what those parts are photographed in: light enough to colour, dark enough not to burn out

PALETTE = dict(
    cream="#F7F3E8", ink="#1E2A44", violet="#7A5AE0",
    apple="#E5483A", carrot="#F58220", corn="#F6C62D", leaf="#5FA052", leaf2="#7FB45E",
    coral="#DE6B57", slate="#5B7FA6", wall="#FBF1DF", birch="#E2BE8C", birch_d="#C4955C", trunk="#A97B50",
    skin="#F3C9A2", hair="#7A4A2E", navy="#34477A", blush="#EF9A8C", brass="#D8A23C", plum="#8A4F7D",
    mustard="#E3A93B", sage="#6E9C78", white="#FFFDF6", grey="#C9CDD2",
    glass="#BFE0E2", stone="#D9D3C5", night="#16233A", mint="#A6FFE9", rose="#E79AA0", lilac="#A78BC4",
)


def linear(color, alpha=1.0):
    """A palette name or #RRGGBB as linear RGBA."""
    h = PALETTE.get(color, color).lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple((x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c) + (alpha,)


# ---------------------------------------------------------------- materials
_materials = {}


def _new_material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    return m, m.node_tree, m.node_tree.nodes["Principled BSDF"]


def _coords(nt, scale):
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = scale
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    return mp.outputs["Vector"]


def _noise(nt, vector, scale, detail, distortion=0.0):
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    n.inputs["Distortion"].default_value = distortion
    nt.links.new(vector, n.inputs["Vector"])
    return n.outputs[0]


def _map_range(nt, value, from_min, from_max, to_min=0.0, to_max=1.0, smooth=False):
    r = nt.nodes.new("ShaderNodeMapRange")
    if smooth:
        r.interpolation_type = "SMOOTHSTEP"
    for key, v in (("From Min", from_min), ("From Max", from_max), ("To Min", to_min), ("To Max", to_max)):
        r.inputs[key].default_value = v
    nt.links.new(value, r.inputs["Value"])
    return r.outputs["Result"]


def _times(nt, a, b, clamp=False):
    m = nt.nodes.new("ShaderNodeMath")
    m.operation = "MULTIPLY"
    m.use_clamp = clamp
    nt.links.new(a, m.inputs[0])
    if isinstance(b, float):
        m.inputs[1].default_value = b
    else:
        nt.links.new(b, m.inputs[1])
    return m.outputs[0]


def _bump(nt, bsdf, height, strength):
    bp = nt.nodes.new("ShaderNodeBump")
    bp.inputs["Strength"].default_value = strength
    bp.inputs["Distance"].default_value = 0.02
    nt.links.new(height, bp.inputs["Height"])
    nt.links.new(bp.outputs["Normal"], bsdf.inputs["Normal"])


def _along(axis, long, short):
    """Noise scale with the grain running along one axis."""
    s = [short] * 3
    s["XYZ".index(axis)] = long
    return s


def paint(color, rough=0.38, var=0.09, bump=0.16, coat=0.25, axis="X", wear=None):
    """Satin paint on wood: the long grain stays faintly visible, brush blotches vary the tone."""
    wear = WEAR if wear is None else wear
    key = ("paint", color, rough, var, bump, coat, axis, wear)
    if key in _materials:
        return _materials[key]
    m, nt, b = _new_material("paint_" + color)
    grain = _noise(nt, _coords(nt, _along(axis, 1.1, 14.0)), 2.0, 6.0)
    value = _map_range(nt, grain, 0.3, 0.7, 1 - var, 1 + var)
    hsv = nt.nodes.new("ShaderNodeHueSaturation")
    hsv.inputs["Color"].default_value = linear(TINT_GREY if color == TINT else color)
    if wear:
        blotch = _noise(nt, _coords(nt, _along(axis, 0.8, 2.6)), 3.2, 3.0)
        value = _times(nt, value, _map_range(nt, blotch, 0.32, 0.68, 0.86, 1.10))
        bump = min(0.5, bump * 1.7)
    nt.links.new(value, hsv.inputs["Value"])
    if wear:
        _wear_edges(nt, b, hsv.outputs["Color"], wear)
    else:
        nt.links.new(hsv.outputs["Color"], b.inputs["Base Color"])
    _bump(nt, b, grain, bump)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = 0.35
    _materials[key] = m
    return m


def _wear_edges(nt, b, color, wear):
    """Birch shows where hands have rubbed the paint off the edges."""
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    at = nt.nodes.new("ShaderNodeAttribute")
    at.attribute_type, at.attribute_name = "OBJECT", "wear"
    patchy = _noise(nt, _coords(nt, (1, 1, 1)), 5.0, 5.0)
    k = _times(nt, _map_range(nt, geo.outputs["Pointiness"], 0.530, 0.600, smooth=True), _map_range(nt, patchy, 0.46, 0.60, smooth=True), True)
    k = _times(nt, _times(nt, k, at.outputs["Fac"], True), float(wear), True)
    mix = nt.nodes.new("ShaderNodeMix")
    mix.name = "worn"
    mix.data_type = "RGBA"
    nt.links.new(k, mix.inputs[0])
    nt.links.new(color, mix.inputs[6])
    mix.inputs[7].default_value = linear("#E4C08C")
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])


def wood(light="birch", dark="birch_d", axis="X", scale=1.0, rough=0.55, shift=0.0):
    """Bare birch with long grain along one axis. `shift` picks another part of the plank."""
    key = ("wood", light, dark, axis, scale, rough, shift)
    if key in _materials:
        return _materials[key]
    m, nt, b = _new_material("wood_%s_%s" % (light, axis))
    v = _coords(nt, _along(axis, 0.9 * scale, 9.0 * scale))
    v.node.inputs["Location"].default_value = (shift, shift, shift)
    grain = _noise(nt, v, 1.6, 6.0, 0.6)
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.36, 0.62
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = linear(dark), linear(light)
    nt.links.new(grain, ramp.inputs["Fac"])
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs[0].default_value = 0.42
    mix.inputs[6].default_value = linear(light)
    nt.links.new(ramp.outputs["Color"], mix.inputs[7])
    nt.links.new(mix.outputs[2], b.inputs["Base Color"])
    _bump(nt, b, grain, 0.08)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = 0.08
    _materials[key] = m
    return m


def _plain(kind, color, **inputs):
    key = (kind, color, *inputs.values())
    if key not in _materials:
        m, _nt, b = _new_material("%s_%s" % (kind, color))
        b.inputs["Base Color"].default_value = linear(color)
        for name, value in inputs.items():
            b.inputs[name.replace("_", " ")].default_value = value
        _materials[key] = m
    return _materials[key]


def metal(color="brass", rough=0.28):
    return _plain("metal", color, Metallic=1.0, Roughness=rough)


def gloss(color, rough=0.12):
    return _plain("gloss", color, Roughness=rough, Coat_Weight=0.6, Coat_Roughness=0.08)


def screen(color="night"):
    """The robot's face: stays dark from every side, so whatever the game draws on it is readable."""
    return _plain("screen", color, Roughness=0.45, Specular_IOR_Level=0.12)


def glow(color, strength=0.95):
    """A lit lamp or window. Stronger than about 1 burns out to white."""
    return _plain("glow", color, Emission_Color=linear(color), Emission_Strength=strength)


# ---------------------------------------------------------------- building
_parent = None
_layer = ""


class group:
    """with group((x, y, z), rot_z, scale): parts made inside are placed as one object."""

    def __init__(self, loc=(0, 0, 0), rot=0.0, scale=1.0, lean=0.0, euler=None):
        self.loc, self.rot, self.scale, self.lean, self.euler = loc, rot, scale, lean, euler

    def __enter__(self):
        global _parent
        self.outer = _parent
        e = bpy.data.objects.new("group", None)
        bpy.context.scene.collection.objects.link(e)
        e.location = self.loc
        e.rotation_mode = "XYZ"
        turn = Euler(self.euler or (0, 0, math.radians(self.rot)))
        if self.lean:       # tips the top away from the camera, so faces stay readable from above
            turn = (Euler((math.radians(-self.lean), 0, 0)).to_matrix() @ turn.to_matrix()).to_euler()
        e.rotation_euler = turn
        e.scale = (self.scale,) * 3
        e.parent = _parent
        _parent = e
        return e

    def __exit__(self, *_exc):
        global _parent
        _parent = self.outer


class layer:
    """with layer("head"): parts made inside can be photographed on their own."""

    def __init__(self, name):
        self.name = name

    def __enter__(self):
        global _layer
        self.outer, _layer = _layer, self.name

    def __exit__(self, *_exc):
        global _layer
        _layer = self.outer


def _place(data, loc, rot):
    o = bpy.data.objects.new("part", data)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = [math.radians(r) for r in rot]
    o.parent = _parent
    o["layer"] = _layer
    return o


def add_mesh(bm, mat, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0, seg=4):
    me = bpy.data.meshes.new("m")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = _place(me, loc, rot)
    if mat:
        me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    if bevel > 0:
        o["wear"] = 1.0
        b = o.modifiers.new("bevel", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, seg, "ANGLE", math.radians(28)
        b.use_clamp_overlap = True
        w = o.modifiers.new("normals", "WEIGHTED_NORMAL")
        w.keep_sharp = False
        w.weight = 80
    return o


def thicken(o, thick, bevel, seg):
    """Give a sheet of faces a thickness and round its edges."""
    s = o.modifiers.new("solid", "SOLIDIFY")
    s.thickness, s.offset = thick, 0.0
    b = o.modifiers.new("bevel", "BEVEL")
    b.width, b.segments, b.limit_method = bevel, seg, "ANGLE"


# ---------------------------------------------------------------- shapes
def _strip(bm, rows, closed):
    """Faces between neighbouring rows of vertices. A row of one vertex is a tip."""
    for a, b in zip(rows, rows[1:]):
        n = max(len(a), len(b))
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            if len(a) == 1:
                bm.faces.new((a[0], b[i], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))


def box(size, loc, mat, bevel=0.05, seg=5, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((*size, 1.0)))
    o = add_mesh(bm, mat, loc, rot, min(bevel, min(size) * 0.49), seg)
    if not bevel:
        o.data.shade_flat()
    return o


def cyl(r, h, loc, mat, bevel=0.03, rot=(0, 0, 0), r2=None, n=48):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=h)
    return add_mesh(bm, mat, loc, rot, bevel)


def ball(r, loc, mat, scale=(1, 1, 1), rot=(0, 0, 0), n=48):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=n, v_segments=n * 7 // 12, radius=r, matrix=Matrix.Diagonal((*scale, 1.0)))
    return add_mesh(bm, mat, loc, rot)


def lathe(profile, loc, mat, rot=(0, 0, 0), n=56, scale=(1, 1, 1), caps=True):
    """Spin [(radius, z), ...] around Z."""
    bm = bmesh.new()
    rows = []
    for r, z in profile:
        turn = [0.0] if r < 1e-5 else [2 * math.pi * i / n for i in range(n)]
        rows.append([bm.verts.new((r * math.cos(a) * scale[0], r * math.sin(a) * scale[1], z * scale[2])) for a in turn])
    _strip(bm, rows, True)
    for end in (rows[0], rows[-1]):
        if caps and len(end) > 1:
            bm.faces.new(end)
    return add_mesh(bm, mat, loc, rot)


def lathe_arc(profile, a0, a1, loc, mat, thick=0.012, n=28):
    """Part of a turned surface between two angles (0 = front, degrees), with thickness."""
    bm = bmesh.new()
    turn = [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
    _strip(bm, [[bm.verts.new((r * math.sin(a), -r * math.cos(a), z)) for a in turn] for r, z in profile], False)
    o = add_mesh(bm, mat, loc)
    thicken(o, thick, thick * 0.45, 3)
    return o


def smooth_profile(points, steps=10):
    """Catmull-Rom through profile points, for turned-wood curves."""
    out = []
    p = [points[0]] + list(points) + [points[-1]]
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1:i + 3]
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * p1[k] + (p2[k] - p0[k]) * t + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * t * t
                                    + (3 * p1[k] - p0[k] - 3 * p2[k] + p3[k]) * t ** 3) for k in (0, 1)))
    out.append(points[-1])
    return [(max(0.0, r), z) for r, z in out]


def plate(points, thick, loc, mat, rot=(0, 0, 0), bevel=0.02, seg=3):
    """A board sawn along a 2D outline (XY), `thick` along Z."""
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new((x, y, -thick / 2)) for x, y in points])
    grown = bmesh.ops.extrude_face_region(bm, geom=[face])
    bmesh.ops.translate(bm, vec=(0, 0, thick), verts=[v for v in grown["geom"] if isinstance(v, bmesh.types.BMVert)])
    return add_mesh(bm, mat, loc, rot, bevel, seg)


def tube(points, r, mat, closed=False, taper=None, loc=(0, 0, 0), rot=(0, 0, 0)):
    """A round bar bent through the points."""
    cu = bpy.data.curves.new("t", "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth, cu.bevel_resolution, cu.resolution_u = r, 6, 10
    cu.use_fill_caps = True
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(points) - 1)
    for i, p in enumerate(points):
        bp = sp.bezier_points[i]
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
        if taper:
            bp.radius = taper[i]
    sp.use_cyclic_u = closed
    cu.materials.append(mat)
    return _place(cu, loc, rot)


def rounded(w, h, r, n=8):
    """Outline of a rounded rectangle."""
    pts = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


# ---------------------------------------------------------------- scene
def reset(threads=0):
    global _parent
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()
    _parent = None
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    c = sc.cycles
    c.device = "CPU"
    c.use_denoising, c.denoiser = True, "OPENIMAGEDENOISE"
    c.use_adaptive_sampling, c.adaptive_threshold = True, 0.02
    c.max_bounces, c.diffuse_bounces = 6, 3
    c.caustics_reflective = c.caustics_refractive = False
    sc.view_settings.view_transform = "Standard"
    if threads:
        sc.render.threads_mode, sc.render.threads = "FIXED", threads
    return sc


def sun_direction(elevation, azimuth=-50.0):
    """Where the sun stands: front left of the toys."""
    a, e = math.radians(azimuth), math.radians(elevation)
    return Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))


def light(sun=2.45, sky=0.72, soft=14.0, elevation=57.0):
    """Warm key light from the front left, cool sky fill. Shadows fall short to the back right."""
    sc = bpy.context.scene
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = linear("#D6E6FF")
    bg.inputs["Strength"].default_value = sky
    lamp = bpy.data.lights.new("sun", "SUN")
    lamp.energy, lamp.angle, lamp.color = sun, math.radians(soft), linear("#FFEFD2")[:3]
    o = bpy.data.objects.new("sun", lamp)
    sc.collection.objects.link(o)
    o.rotation_euler = sun_direction(elevation).to_track_quat("Z", "Y").to_euler()


def camera(center, scale, res, pitch=PITCH):
    """Orthographic camera looking north. `center` is the point in the middle of the frame, `scale` pixels per unit."""
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    c.type = "ORTHO"
    c.ortho_scale = max(res) / scale
    c.clip_end = 400
    o = bpy.data.objects.new("cam", c)
    sc.collection.objects.link(o)
    p = math.radians(pitch)
    o.location = Vector(center) + Vector((0, -math.cos(p), math.sin(p))) * 80
    o.rotation_euler = (math.pi / 2 - p, 0, 0)
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = res


def shadow_floor(color):
    """Ground that shows nothing but the shadows on it. Its colour still shines up onto the toys."""
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=60)
    o = add_mesh(bm, _plain("floor", color, Roughness=1.0, Specular_IOR_Level=0.0))
    o.is_shadow_catcher = True
    return o
