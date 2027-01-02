"""Makes the player: a new head, real hair, a round body, baggy pants and high-top sneakers.

    pip install bpy numpy pillow        (bpy is Blender, as a Python library)
    python3 tools/people/sculpt_player.py
    python3 tools/people/dress_player.py

Run it once, right after "npm run build" made a fresh assets/people/player.glb. Step by step:

  1  he gets the head of another man, HEAD_FROM. All the men share one skeleton, so it fits
  2  the pants and sleeves get wider, measured around the bones inside them
  3  every flat piece is divided in four and rounded, like Blender's Subdivision Surface
  4  his shoes come off, and new ones are built from rings, like a stack of hoops
  5  hundreds of small cards with painted hair are planted on the head, and fall down
  6  Blender measures how much sky every spot sees. dress_player.py paints that as shadow

The bones stay the same. So all movements, other outfits and the stains on clothes still work.
"""
import pathlib
import sys

import bpy
import mathutils
import numpy as np
from PIL import Image

from glb import Glb

GLB = pathlib.Path(__file__).parents[2] / "assets/people/player.glb"
HEAD_FROM = GLB.with_name("male_adult_08.glb")
CACHE = pathlib.Path(".textures")

# How wide each part becomes, from its start to its end. 1 is how it was.
WIDTH = {"Thigh": (1.04, 1.13), "Calf": (1.13, 1.34), "UpperArm": (1.03, 1.06), "Forearm": (1.06, 1.05)}
BODY_PART = 0.80        # The top of the body's picture is the body. Below it are the shoes.
SKULL = np.array([0.0, -0.022, 1.690])     # The middle of the head, in meters.
WHORL = np.array([0.006, 0.040, 1.800])    # Hair grows away from here, in all directions.
random = np.random.default_rng(17)


class Part:
    """Points (without doubles), and flat pieces that say which points and picture spots they use."""
    def __init__(self, glb, primitive, names):
        get = lambda name: glb.read(primitive["attributes"][name]).astype(np.float64)
        points = get("POSITION")
        _, first, self.same = np.unique(np.round(points, 5), axis=0, return_index=True, return_inverse=True)
        self.same = self.same.ravel()
        self.points = points[first]
        self.pump = np.zeros((len(first), 3))
        if primitive.get("targets"):
            self.pump = glb.read(primitive["targets"][0]["POSITION"]).astype(np.float64)[first]
        self.weights = np.zeros((len(first), len(names)))
        own = [names.index(glb.facts["nodes"][joint]["name"]) for joint in glb.facts["skins"][0]["joints"]]
        joints, amounts = np.array(own)[get("JOINTS_0")[first].astype(int)], get("WEIGHTS_0")[first]
        for k in range(4):
            np.add.at(self.weights, (np.arange(len(first)), joints[:, k]), amounts[:, k])
        corners = glb.read(primitive["indices"]).reshape(-1, 3)
        self.faces = self.same[corners]
        self.uv = get("TEXCOORD_0")[corners]
        whole = (self.faces[:, 0] != self.faces[:, 1]) & (self.faces[:, 1] != self.faces[:, 2]) & (self.faces[:, 0] != self.faces[:, 2])
        self.keep(whole)

    def keep(self, which):
        self.faces, self.uv = self.faces[which], self.uv[which]


def norm(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------- 1 and 2: the shape ----------

def is_eye(uv):
    return np.hypot(uv[..., 0] - 0.263, uv[..., 1] - 0.932) < 0.085


def is_mouth(uv):
    return (uv[..., 0] < 0.20) & (uv[..., 1] > 0.60)


def resize_clothes(part, glb, names):
    skin = glb.facts["skins"][0]
    matrices = glb.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(np.float64)
    lengths = {"Thigh": 0.43, "Calf": 0.43, "UpperArm": 0.28, "Forearm": 0.25}
    # The ends of the pants hang on the feet. For their width, count them as lower legs.
    spot = np.zeros((len(part.points), 2))
    spot[part.faces.ravel()] = part.uv.reshape(-1, 2)
    pants = (spot[:, 1] < 0.455) & (np.abs(spot[:, 0] - 0.5) > 0.185)
    hold = part.weights.copy()
    for side in "LR":
        calf = names.index(f"Bip01 {side} Calf")
        for name in ("Foot", "Toe0"):
            foot = names.index(f"Bip01 {side} {name}")
            hold[pants, calf] += hold[pants, foot]
            hold[pants, foot] = 0
    for field in ("points", "both"):
        source = part.points if field == "points" else part.points_before + part.pump
        moved = np.zeros_like(source)
        for bone in np.nonzero(hold.any(axis=0))[0]:
            weight = hold[:, bone:bone + 1]
            local = np.c_[source, np.ones(len(source))] @ matrices[bone].T
            kind = names[bone].split()[-1]
            if kind in WIDTH:
                # In the space of a bone, x runs along it. y and z are how far we are from it.
                along = np.clip(local[:, 0] / lengths[kind], 0, 1)
                width = WIDTH[kind][0] + (WIDTH[kind][1] - WIDTH[kind][0]) * along
                local[:, 1:3] *= width[:, None]
            moved += weight * (local @ np.linalg.inv(matrices[bone]).T)[:, :3]
        moved /= hold.sum(axis=1, keepdims=True)
        # Pull the ends of the pants up a little, or they would hide the sneakers.
        moved[pants, 2] += 0.055 * smooth(0.32, 0.03, moved[pants, 2])
        if field == "points":
            part.points_before, part.points = part.points, moved
        else:
            part.pump = moved - part.points


# ---------- 3: rounding ----------

def make_mesh(name, points, faces, uv):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(points.tolist(), [], faces.tolist())
    layer = mesh.uv_layers.new(name="UVMap")
    order = np.array([loop.vertex_index for loop in mesh.loops]).reshape(len(faces), -1)
    assert (order == faces).all()
    layer.data.foreach_set("uv", uv.reshape(-1, 2).astype(np.float32).ravel())
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    return thing


def divide(points, faces, uv, extra):
    """Blender's Subdivision Surface, which also carries extra numbers along for every point."""
    thing = make_mesh("divide", points, faces, uv)
    mesh = thing.data
    for column in range(0, extra.shape[1], 3):
        values = np.zeros((len(points), 3), np.float32)
        piece = extra[:, column:column + 3]
        values[:, :piece.shape[1]] = piece
        mesh.attributes.new(f"extra{column}", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", values.ravel())
    bpy.context.view_layer.objects.active = thing
    thing.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.tris_convert_to_quads(face_threshold=0.9, shape_threshold=1.2, uvs=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    modifier = thing.modifiers.new("round", "SUBSURF")
    modifier.levels = 1
    modifier.uv_smooth = "PRESERVE_BOUNDARIES"
    modifier.use_limit_surface = False
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh = thing.data
    get = lambda source, name, width: (lambda a: (source.foreach_get(name, a), a.reshape(-1, width))[1])(np.zeros(len(source) * width, np.float32))
    new_points = get(mesh.vertices, "co", 3)
    corners = np.zeros(len(mesh.loops), np.int32)
    mesh.loops.foreach_get("vertex_index", corners)
    new_uv = get(mesh.uv_layers[0].data, "uv", 2).reshape(-1, 3, 2)
    carried = np.hstack([get(mesh.attributes[f"extra{c}"].data, "vector", 3) for c in range(0, extra.shape[1], 3)])[:, :extra.shape[1]]
    bpy.data.objects.remove(thing)
    return new_points.astype(np.float64), corners.reshape(-1, 3), new_uv.astype(np.float64), carried.astype(np.float64)


def round_off(part, pull=0.85):
    extra = np.hstack([part.weights, part.pump])
    count = len(part.points)
    goal, points = part.points, part.points.copy()
    # Rounding makes everything a little thinner. So push out first, until it ends up right.
    for _ in range(3):
        result = divide(points, part.faces, part.uv, extra)
        points += (goal - result[0][:count]) * pull
    part.points, part.faces, part.uv, carried = divide(points, part.faces, part.uv, extra)
    part.weights, part.pump = np.clip(carried[:, :-3], 0, 1), carried[:, -3:]


def sharpen_jaw(head):
    """Gives him a jawline, like a sculptor: a little more clay along the edge of the jaw,
    and a little less below it and in the cheeks. Everything is a few millimeters.
    Returns where dress_player.py paints shadow (below 0) and light (above 0), like makeup."""
    p = head.points
    # The edge of the jaw on one side: below the ear, the corner, and along to the chin.
    line = np.array([[0.072, 0.004, 1.636], [0.067, -0.010, 1.607], [0.055, -0.050, 1.590],
                     [0.037, -0.092, 1.578], [0.019, -0.124, 1.572], [0.000, -0.130, 1.571]])
    there = np.linspace(0, len(line) - 1, 100)
    line = np.array([np.interp(there, range(len(line)), line[:, k]) for k in range(3)]).T
    spot = np.c_[np.abs(p[:, 0]), p[:, 1:]]                       # Both sides are the same.
    away = np.linalg.norm(spot[:, None] - line[None], axis=2)
    near = np.exp(-(away.min(axis=1) / 0.0085) ** 2)
    edge = np.interp(p[:, 1], line[::-1, 1], line[::-1, 2])       # How high the edge is here.
    below = smooth(0.003, 0.016, edge - p[:, 2]) * smooth(1.530, 1.562, p[:, 2]) * smooth(0.040, 0.010, p[:, 1])
    lump = lambda x, y, z, size: np.exp(-(np.linalg.norm(spot - (x, y, z), axis=1) / size) ** 2)
    cheek, bone = lump(0.060, -0.064, 1.628, 0.019), lump(0.064, -0.066, 1.672, 0.015)
    chin = lump(0.011, -0.134, 1.582, 0.014)
    no_ear = smooth(0.080, 0.075, spot[:, 0])
    out = norm(np.c_[p[:, 0], (p[:, 1] - 0.010) * 0.8, np.zeros(len(p))])
    push = near * (-0.0005 + 0.0045 * smooth(-0.03, -0.09, p[:, 1])) - below * 0.0125 - cheek * 0.0055 + bone * 0.0030
    move = out * (push * no_ear)[:, None]
    move[:, 1] -= chin * 0.0045
    move[:, 2] += below * no_ear * smooth(-0.030, -0.070, p[:, 1]) * 0.004
    # Every point moves like its neighbors, or we would see dents.
    sides = np.vstack([head.faces[:, [0, 1]], head.faces[:, [1, 2]], head.faces[:, [2, 0]]])
    count = np.maximum(np.bincount(sides[:, 0], minlength=len(p)), 1)[:, None]
    for _ in range(6):
        total = np.zeros_like(move)
        np.add.at(total, sides[:, 0], move[sides[:, 1]])
        move = move * 0.5 + total / count * 0.5
    # From below the ear toward the mouth, a soft hollow under the cheekbone.
    way = np.clip((spot[:, 1] - 0.000) / -0.075, 0, 1)
    middle = np.c_[0.072 - 0.022 * way, -0.075 * way, 1.650 - 0.026 * way]
    hollow = np.exp(-((spot[:, 2] - middle[:, 2]) / 0.011) ** 2) * smooth(-0.088, -0.060, p[:, 1]) * smooth(0.010, -0.020, p[:, 1])
    light = 0.45 * bone + 0.35 * near * (1 - below) + 0.3 * chin - 0.9 * below - 0.6 * hollow
    light = np.where(spot[:, 0] > 0.080, 0, light)
    p += move
    return light


def find_normals(points, faces):
    normals = np.zeros_like(points)
    a, b, c = (points[faces[:, k]] for k in range(3))
    flat = np.cross(b - a, c - a)
    for k in range(3):
        np.add.at(normals, faces[:, k], flat)
    return normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)


# ---------- 4: shoes ----------

def take_off_shoes(body, names):
    """Returns where each shoe was: {side: its points}."""
    middle = body.uv.mean(axis=1)
    pants = (middle[:, 1] < 0.455) & (np.abs(middle[:, 0] - 0.5) > 0.185)
    gone = np.zeros(len(body.faces), bool)
    places = {}
    for side in "LR":
        feet = body.weights[:, [names.index(f"Bip01 {side} Foot"), names.index(f"Bip01 {side} Toe0")]].sum(axis=1)
        shoe = (feet[body.faces].mean(axis=1) > 0.5) & ~pants
        places[side] = body.points[np.unique(body.faces[shoe])]
        gone |= shoe
    gone |= ~pants & (body.points[body.faces][:, :, 2].max(axis=1) < 0.22)
    body.keep(~gone)
    return places


def build_shoe(was, side, names):
    """A high-top: 30 hoops from the heel to the toes. Each goes around the sole and the foot."""
    along, around = 30, 32
    heel, toe = was[:, 1].max() + 0.006, was[:, 1].min() - 0.008
    slope, start = np.polyfit(was[:, 1], was[:, 0], 1)             # Feet point a little outward.
    s = np.r_[0, 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, along - 1)), 1]     # The ends twice, to close them.
    round_toe = np.sqrt(np.clip(1 - (np.clip(s - 0.72, 0, 1) / 0.28) ** 2, 0, 1))
    round_heel = np.sqrt(np.clip(1 - (np.clip(0.12 - s, 0, 1) / 0.12) ** 2, 0, 1))
    wide = np.interp(s, [0.12, 0.35, 0.55, 0.72], [0.039, 0.039, 0.045, 0.053]) * round_toe * (0.3 + 0.7 * round_heel)
    tall = np.interp(s, [0, 0.10, 0.30, 0.40, 0.55, 0.70, 0.80], [0.140, 0.162, 0.160, 0.142, 0.108, 0.084, 0.078])
    tall = np.where(s > 0.80, 0.044 + 0.034 * np.sqrt(np.clip(1 - ((s - 0.80) / 0.20) ** 2, 0, 1)), tall)
    sole = 0.031 + 0.005 * smooth(0.90, 1.0, s)
    # Around: under the sole, up its edge, over the foot, and down again.
    points, uv, weights = [], [], np.zeros(((along + 1) * (around + 1), len(names)))
    bow = np.linspace(0, np.pi / 2, 200)
    for i in range(along + 1):
        y = heel + (toe - heel) * s[i]
        # Half of a hoop over the foot. Its points get equal distances, or the picture would stretch.
        narrow = 1 - 0.10 * smooth(0.06, 0.14, tall[i]) * np.sin(bow)
        side_x = wide[i] * np.clip(np.cos(bow), 0, 1) ** 0.55 * narrow
        side_z = sole[i] + (tall[i] - sole[i]) * np.sin(bow) ** 0.85
        walked = np.r_[0, np.cumsum(np.hypot(np.diff(side_x), np.diff(side_z)))]
        for k in range(around + 1):
            v = k / around
            half = min(v, 1 - v)
            sign = -1 if v < 0.5 else 1
            if k in (0, around):
                x, z = 0.0, 0.0
            elif half < 1.5 / around:
                x, z = wide[i] * 1.05, 0.0
            elif half < 2.5 / around:
                x, z = wide[i] * 1.09, sole[i] * 0.5
            elif half < 3.5 / around:
                x, z = wide[i] * 1.07, sole[i]
            else:
                there = (half - 3 / around) / (0.5 - 3 / around) * walked[-1]
                x, z = np.interp(there, walked, side_x), np.interp(there, walked, side_z)
            lift = 0.010 * smooth(0.80, 1.0, s[i]) ** 2
            points.append([start + slope * y + sign * x, y, z + lift + 0.001])
            uv.append([0.02 + 0.96 * s[i], BODY_PART + (1 - BODY_PART) * (0.005 + 0.990 * v)])
            bend = smooth(0.62, 0.80, s[i])
            weights[len(points) - 1, names.index(f"Bip01 {side} Foot")] = 1 - bend
            weights[len(points) - 1, names.index(f"Bip01 {side} Toe0")] = bend
    points, uv = np.array(points), np.array(uv)
    for i in (0, along):       # Close both ends: pull the last hoop together.
        hoop = slice(i * (around + 1), (i + 1) * (around + 1))
        points[hoop] = points[hoop] * 0.02 + points[hoop].mean(axis=0) * 0.98
    faces = []
    for i in range(along):
        for k in range(around):
            a, b = i * (around + 1) + k, (i + 1) * (around + 1) + k
            faces += [[a, a + 1, b], [a + 1, b + 1, b]]
    faces = np.array(faces)
    corner = points[faces]
    flat = np.cross(corner[:, 1] - corner[:, 0], corner[:, 2] - corner[:, 0])
    if (flat * (corner.mean(axis=1) - points.mean(axis=0))).sum() < 0:
        faces = faces[:, ::-1]
    return points, faces, uv[faces], weights


# ---------- 5: hair ----------

def find_hairline(p):
    """Above 0 where hair grows, in meters. Front, temples, around the ears, and the neck."""
    angle = np.arctan2(np.abs(p[:, 0]), -(p[:, 1] - SKULL[1]))     # 0 is the front, pi the back.
    line = np.interp(angle, [0.0, 0.45, 0.80, 1.05, 1.25, 1.55, 1.85, 2.2, 2.6, np.pi],
                     [1.757, 1.757, 1.750, 1.728, 1.712, 1.707, 1.690, 1.640, 1.610, 1.602])
    return p[:, 2] - line


def scatter(part, which, count):
    """Random spots on a part, and which way is out there."""
    normals = find_normals(part.points, part.faces)
    corners = part.points[part.faces]
    size = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1)
    size = size * which(corners.mean(axis=1), part.uv.mean(axis=1))
    picks = random.choice(len(size), count, p=size / size.sum())
    mix = random.dirichlet((1, 1, 1), count)[..., None]
    return (corners[picks] * mix).sum(axis=1), norm((normals[part.faces[picks]] * mix).sum(axis=1))


def plant_hair(head, body):
    """A wolf cut: short layers that stand up at the top, bangs that part in the middle,
    and long hair in the neck. Every card starts on the skin and falls, and never goes
    through the head or the hood."""
    is_ear = lambda p: (np.abs(p[:, 0]) > 0.0745) & (np.abs(p[:, 2] - 1.660) < 0.045) & (np.abs(p[:, 1] + 0.012) < 0.036)
    spots, out = scatter(head, lambda p, uv: ~is_eye(uv) & ~is_mouth(uv) & ~is_ear(p), 60000)
    away = norm(spots - SKULL)
    outside = (out * away).sum(axis=1) > np.where(spots[:, 2] > 1.60, 0.45, -0.2)
    spots, out = spots[outside], out[outside]
    hood, hood_out = scatter(body, lambda p, uv: p[:, 2] > 1.42, 30000)
    ground = mathutils.kdtree.KDTree(len(spots) + len(hood))
    wall, wall_out = np.vstack([spots, hood]), np.vstack([out, hood_out])
    for number, spot in enumerate(wall):
        ground.insert(spot, number)
    ground.balance()

    height = find_hairline(spots)
    chosen, grid, space = [], {}, 0.0058
    for i in np.nonzero(height > 0.001)[0]:       # Keep some distance, so nothing looks like a brush.
        p = spots[i]
        key = tuple((p / space).astype(int))
        near = [q for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1) for q in grid.get((key[0] + dx, key[1] + dy, key[2] + dz), [])]
        if all(np.linalg.norm(p - q) > space for q in near):
            grid.setdefault(key, []).append(p)
            chosen.append(i)
    points, uvs, faces, shade = [], [], [], []
    for i in chosen:
        p, n, edge = spots[i], out[i], height[i]
        top = smooth(1.735, 1.785, p[2])                                        # 1 on top, 0 at the sides.
        bangs = smooth(-0.055, -0.085, p[1]) * smooth(1.735, 1.752, p[2])
        neck = smooth(0.005, 0.045, p[1]) * smooth(1.745, 1.700, p[2])
        side = (1 - neck) * (1 - top) * (1 - bangs)
        length = 0.066 * side + 0.125 * neck + 0.078 * top * (1 - bangs) + 0.112 * bangs
        length = length / max(side + neck + top * (1 - bangs) + bangs, 1e-3) * random.uniform(0.60, 1.15)
        high = (0.007 + 0.009 * top + 0.009 * bangs + 0.004 * neck) * random.uniform(0.35, 1.30)
        width = (0.0125 + 0.003 * top) * random.uniform(0.75, 1.25)
        parted = np.sign(p[0] - 0.006 + random.normal(0, 0.006))
        way = norm(p - WHORL) + np.array([parted * 0.85, -0.15, 0.25]) * bangs + random.normal(0, 0.20 + 0.06 * top + 0.12 * smooth(0.03, 0.0, np.linalg.norm(p - WHORL)), 3)
        way = norm(way - n * (way @ n))
        grow = norm(way + n * (0.28 + 0.20 * top + 0.42 * bangs))
        steps = 6
        first_grow = grow
        for cut in (1.0, 0.78, 0.6, 0.45):        # Too long? Then cut it shorter and try again.
            grow = first_grow
            place, column, base = p - n * 0.001, random.integers(0, 8), len(points)
            good = True
            across = norm(norm(np.cross(way, n)) + n * random.normal(0, 0.20))
            face_out = n
            for step in range(steps + 1):
                t = step / steps
                for s in (-1, 1):
                    points.append(place + across * s * width / 2 * (1 - 0.45 * t ** 2))
                    uvs.append([(column + 0.5 + s * 0.47) / 8, 0.02 + 0.96 * (1 - t)])
                    shade.append(norm(face_out + grow * 0.25 + across * s * 0.25))
                if step == steps:
                    break
                # It falls a little more with every step, and the long hair curls out at the end.
                fall = 0.20 + 0.38 * t
                grow = norm(grow + np.array([0, 0, -fall]) + face_out * (0.55 * neck + 0.25 * side) * smooth(0.55, 1.0, t))
                old, place = place, place + grow * length * cut / steps
                _, number, _ = ground.find(place)
                face_out = norm(face_out + wall_out[number])
                inside = high * np.sin(min((t + 1 / steps) * 2.2, 1.6)) + 0.0015 - (place - wall[number]) @ wall_out[number]
                if inside > 0:
                    place = place + wall_out[number] * min(inside, 0.012)
                grow = norm(place - old)
                # No hair in his eyes, and no single hair that stands far away from the others.
                in_eyes = abs(place[0]) < 0.056 and place[1] < -0.05 and place[2] < 1.702
                good = good and not in_eyes and (place - wall[number]) @ wall_out[number] < 0.034
                across = norm(across - grow * (across @ grow))
            if good:
                break
            del points[base:], uvs[base:], shade[base:]
        else:
            continue
        for step in range(steps):
            a = base + step * 2
            faces += [[a, a + 1, a + 2], [a + 1, a + 3, a + 2]]
    print(len(chosen), "cards of hair")
    return np.array(points), np.array(uvs), np.array(faces), np.array(shade)


def paint_hair():
    """Eight tufts next to each other. The root is at the bottom, and the tips end one by one."""
    size, across = 512, 1024
    color = np.zeros((size, across, 3), np.float32) + np.array([0.135, 0.092, 0.064], np.float32)
    alpha = np.zeros((size, across), np.float32)
    wide = across // 8
    t = 1 - np.arange(size) / size
    for tuft in range(8):
        for _ in range(30):
            at = random.uniform(0.08, 0.92)
            end = random.uniform(0.45, 1.0) * (1 - 0.45 * abs(at - 0.5) ** 1.5)
            x = (0.5 + (at - 0.5) * (1 - 0.45 * t) + random.normal(0, 0.05) * t ** 2 + 0.02 * np.sin(t * random.uniform(3, 9) + random.uniform(0, 6))) * wide
            thick = random.uniform(2.2, 4.6) * np.clip((end - t) * 5, 0, 1) ** 0.6
            light = random.uniform(0.35, 2.0) * (0.55 + 0.65 * t)
            tone = light[:, None] * np.array([0.225, 0.152, 0.104]) * random.uniform(0.9, 1.1, 3)
            for k in np.nonzero(t < end)[0]:
                columns = np.arange(max(int(x[k] - 4), 0), min(int(x[k] + 5), wide))
                cover = np.clip(thick[k] / 2 + 0.5 - np.abs(columns + 0.5 - x[k]), 0, 1)
                spot = (k, tuft * wide + columns)
                color[spot] = color[spot] * (1 - cover[:, None]) + tone[k] * cover[:, None]
                alpha[spot] = np.maximum(alpha[spot], cover)
    return Image.fromarray((np.clip(np.dstack([color, alpha]), 0, 1) * 255).astype(np.uint8), "RGBA")


# ---------- 6: how much sky every spot sees ----------

def bake_shadow(parts, hair, shoes, makeup):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.device = "CPU"
    world = scene.world = bpy.data.worlds.new("sky")
    world.light_settings.distance = 0.22
    things = {name: make_mesh(name, part.points, part.faces, part.uv) for name, part in parts.items()}
    make_mesh("hair", hair[0], hair[2], hair[1][hair[2]]).data.materials.append(bpy.data.materials.new("hair"))
    for points, faces, uv, _ in shoes:
        make_mesh("shoe", points, faces, uv).data.materials.append(bpy.data.materials.new("shoe"))
    for name, thing in things.items():
        thing.data.polygons.foreach_set("use_smooth", np.ones(len(thing.data.polygons), bool))
        image = bpy.data.images.new(name, 1024, 1024, float_buffer=True)
        material = bpy.data.materials.new(name)
        material.use_nodes = True
        node = material.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        material.node_tree.nodes.active = node
        thing.data.materials.append(material)
        bpy.ops.object.select_all(action="DESELECT")
        thing.select_set(True)
        bpy.context.view_layer.objects.active = thing
        bpy.ops.object.bake(type="AO", margin=12)
        values = np.array(image.pixels[:], np.float32).reshape(1024, 1024, 4)[..., 0]
        # Blender starts at the bottom. We gave it pictures upside down, so nothing to turn.
        Image.fromarray((values * 255).astype(np.uint8)).save(CACHE / f"{name}_sky.png")
        if name != "head":
            continue
        # Red says where hair grows: half is the hairline, and full is 2 cm inside it.
        # Green is the makeup: half changes nothing, less is shadow, and more is light.
        height = np.clip(find_hairline(parts[name].points) / 0.04 + 0.5, 0, 1)
        colors = np.c_[height, makeup / 2 + 0.5, height, height].astype(np.float32)
        thing.data.attributes.new("height", "FLOAT_COLOR", "POINT").data.foreach_set("color", colors.ravel())
        nodes, links = material.node_tree.nodes, material.node_tree.links
        source, glow = nodes.new("ShaderNodeAttribute"), nodes.new("ShaderNodeEmission")
        source.attribute_name = "height"
        links.new(source.outputs["Color"], glow.inputs["Color"])
        links.new(glow.outputs[0], next(n for n in nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
        scene.cycles.samples = 1
        bpy.ops.object.bake(type="EMIT", margin=12)
        scene.cycles.samples = 48
        values = np.array(image.pixels[:], np.float32).reshape(1024, 1024, 4)[..., :3]
        Image.fromarray((np.clip(values, 0, 1) * 255).astype(np.uint8)).save(CACHE / "face_map.png")


# ---------- Together ----------

def write(glb, primitive, points, faces, uv, normals, weights, pump):
    """The game wants one point per place AND picture spot, each with at most four bones."""
    corners = np.c_[faces.ravel(), np.round(uv.reshape(-1, 2) * 1e5).astype(np.int64)]
    _, first, numbers = np.unique(corners, axis=0, return_index=True, return_inverse=True)
    own = corners[first, 0]
    best = np.argsort(-weights[own], axis=1)[:, :4]
    amounts = np.take_along_axis(weights[own], best, axis=1)
    amounts /= amounts.sum(axis=1, keepdims=True)
    primitive["attributes"] = {
        "POSITION": glb.add(points[own].astype(np.float32)), "NORMAL": glb.add(normals[own].astype(np.float32)),
        "TEXCOORD_0": glb.add(uv.reshape(-1, 2)[first].astype(np.float32)),
        "JOINTS_0": glb.add(np.where(amounts > 0, best, 0).astype(np.uint8)), "WEIGHTS_0": glb.add(amounts.astype(np.float32)),
    }
    primitive["indices"] = glb.add(numbers.ravel().astype(np.uint32), True)
    primitive["targets"] = [{"POSITION": glb.add(pump[own].astype(np.float32))}]


def main():
    source = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else GLB
    glb = Glb(source.read_bytes())
    if glb.facts["asset"].get("extras", {}).get("sculpted"):
        sys.exit("This player is sculpted already. Run \"npm run build -- player\" first.")
    CACHE.mkdir(exist_ok=True)
    (CACHE / ".gdignore").touch()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    names = [glb.facts["nodes"][joint]["name"] for joint in glb.facts["skins"][0]["joints"]]
    materials = glb.facts["materials"]
    primitives = {materials[p["material"]]["name"]: p for p in glb.facts["meshes"][0]["primitives"]}
    other = Glb(HEAD_FROM.read_bytes())
    other_head = next(p for p in other.facts["meshes"][0]["primitives"] if other.facts["materials"][p["material"]]["name"] == "head")
    body, head = Part(glb, primitives["body"], names), Part(other, other_head, names)
    # His neck is thinner than the old one, and the hood would show a gap.
    head.points[:, 0] *= 1 + 0.22 * smooth(1.568, 1.526, head.points[:, 2])
    places = take_off_shoes(body, names)
    resize_clothes(body, glb, names)
    shoes = [build_shoe(was, side, names) for side, was in places.items()]
    round_off(body)
    round_off(head)
    makeup = sharpen_jaw(head)
    hair = plant_hair(head, body)
    bake_shadow({"body": body, "head": head}, hair, shoes, makeup)

    write(glb, primitives["head"], head.points, head.faces, head.uv, find_normals(head.points, head.faces), head.weights, head.pump)
    # The shoes belong to the body. So they go away with it when he puts on something else.
    points, faces, uv, weights = [body.points], [body.faces], [body.uv * np.array([1, BODY_PART])], [body.weights]
    normals, count = [find_normals(body.points, body.faces)], len(body.points)
    for shoe in shoes:
        points.append(shoe[0])
        faces.append(shoe[1] + count)
        uv.append(shoe[2])
        weights.append(shoe[3])
        normals.append(find_normals(shoe[0], shoe[1]))
        count += len(shoe[0])
    pump = np.vstack([body.pump, np.zeros((count - len(body.points), 3))])
    write(glb, primitives["body"], np.vstack(points), np.vstack(faces), np.vstack(uv), np.vstack(normals), np.vstack(weights), pump)
    everything = glb.facts["meshes"][0]["primitives"]
    weights = np.zeros((len(hair[0]), len(names)))
    weights[:, names.index("Bip01 Head")] = 1
    picture = CACHE / "hair.png"
    paint_hair().save(picture)
    # Called "opacity", like the hair of everybody else.
    materials.append({"name": "opacity", "alphaMode": "MASK", "alphaCutoff": 0.4, "doubleSided": True, "pbrMetallicRoughness": {
        "metallicFactor": 0, "roughnessFactor": 0.78,
        "baseColorTexture": {"index": glb.put_picture("opacity_color", picture.read_bytes(), "image/png")}}})
    everything.append({"material": len(materials) - 1, "mode": 4})
    write(glb, everything[-1], hair[0], hair[2], hair[1][hair[2]], hair[3], weights, np.zeros_like(hair[0]))
    glb.facts["asset"].setdefault("extras", {})["sculpted"] = True
    GLB.write_bytes(glb.pack())
    print("body and shoes", sum(map(len, faces)), "head", len(head.faces), "hair", len(hair[2]), "triangles")


if __name__ == "__main__":
    main()
