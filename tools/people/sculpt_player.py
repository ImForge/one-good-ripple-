"""Reshapes the player: round instead of cut from flat pieces, slimmer clothes, and real hair.

    pip install bpy numpy pillow        (bpy is Blender, as a Python library)
    python3 tools/people/sculpt_player.py
    python3 tools/people/dress_player.py

Run it once, right after "npm run build" made a fresh assets/people/player.glb. Step by step:

  1  the cap comes off, and a skull closes the hole under it
  2  the jeans and sleeves get narrower, measured around the bones inside them
  3  every flat piece is divided in four and rounded, like Blender's Subdivision Surface
  4  a thousand small cards with painted hair are planted on the head
  5  Blender measures how much sky every spot sees. dress_player.py paints that as shadow

The bones, the face and the place of every picture stay the same. So all movements, other
outfits and the stains on clothes still work.
"""
import pathlib
import sys

import bpy
import mathutils
import numpy as np
from PIL import Image

from glb import Glb

GLB = pathlib.Path(__file__).parents[2] / "assets/people/player.glb"
CACHE = pathlib.Path(".textures")

# How wide each part becomes, from its start to its end. 1 is how it was.
SLIM = {"Thigh": (0.95, 0.83), "Calf": (0.83, 0.64), "UpperArm": (0.97, 0.90), "Forearm": (0.90, 0.90)}
SKULL = np.array([0.0, -0.022, 1.690])     # The middle of the head, in meters.
EGG = np.array([0.0760, 0.0960, 0.1030])   # How far the skull reaches: sideways, front and back, up.
random = np.random.default_rng(17)


class Part:
    """Points (without doubles), and flat pieces that say which points and picture spots they use."""
    def __init__(self, glb, primitive, bones):
        get = lambda name: glb.read(primitive["attributes"][name]).astype(np.float64)
        points = get("POSITION")
        _, first, self.same = np.unique(np.round(points, 5), axis=0, return_index=True, return_inverse=True)
        self.same = self.same.ravel()
        self.points = points[first]
        self.pump = glb.read(primitive["targets"][0]["POSITION"]).astype(np.float64)[first]
        self.weights = np.zeros((len(first), bones))
        joints, amounts = get("JOINTS_0")[first].astype(int), get("WEIGHTS_0")[first]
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

def take_off_cap(head, head_bone):
    middle = head.uv.mean(axis=1)
    brim = (middle[:, 1] < 0.24) & ((middle[:, 0] < 0.31) | (middle[:, 0] > 0.69))
    button = (middle[:, 1] > 0.955) & (np.abs(middle[:, 0] - 0.594) < 0.02)
    head.keep(~brim & ~button)
    middle = head.uv.mean(axis=1)
    head.keep(~((middle[:, 1] > 0.68) & (middle[:, 0] > 0.20) & ~is_eye(middle)))

    # Under the cap is a big hole. Its edge is where a side belongs to one piece only.
    sides = {}
    for face in head.faces:
        for k in range(3):
            sides[(face[k], face[(k + 1) % 3])] = True
    after = {b: a for a, b in sides if (b, a) not in sides}     # Around the hole, the other way.
    start = max(after, key=lambda i: head.points[i, 2])
    edge = [start]
    while after[edge[-1]] != start:
        edge.append(after[edge[-1]])
    # Close it with rings that get smaller toward the top, on the shape of an egg.
    rings, pole = 8, norm(np.array([0.0, 0.10, 1.0]))
    from_middle = head.points[edge] - SKULL
    far = np.linalg.norm(from_middle, axis=1, keepdims=True)
    layers, points = [np.array(edge)], [head.points]
    count = len(head.points)
    for ring in range(1, rings + 1):
        t = ring / rings
        way = norm(from_middle / far * (1 - t) + pole * t * 1.0)
        egg = 1 / np.linalg.norm(way / EGG, axis=1, keepdims=True)
        blend = smooth(0.0, 0.5, t)
        new = SKULL + way * (far * (1 - blend) + egg * blend)
        if ring == rings:
            new = new[:1]
        points.append(new)
        layers.append(count + np.arange(len(new)) if ring < rings else np.full(len(edge), count))
        count += len(new)
    faces, uv, around = [], [], len(edge)
    spot = lambda i, ring: [0.30 + 0.60 * i / around, 0.76 + 0.02 * ring]      # A plain part of the picture.
    for ring in range(rings):
        low, high = layers[ring], layers[ring + 1]
        for i in range(around):
            k = (i + 1) % around
            faces.append([low[i], low[k], high[i]])
            uv.append([spot(i, ring), spot(i + 1, ring), spot(i, ring + 1)])
            if ring < rings - 1:
                faces.append([low[k], high[k], high[i]])
                uv.append([spot(i + 1, ring), spot(i + 1, ring + 1), spot(i, ring + 1)])
    extra = count - len(head.points)
    head.points = np.vstack(points)
    head.faces = np.vstack([head.faces, faces])
    head.uv = np.vstack([head.uv, uv])
    weights = np.zeros((extra, head.weights.shape[1]))
    weights[:, head_bone] = 1
    head.weights = np.vstack([head.weights, weights])
    head.pump = np.vstack([head.pump, np.zeros((extra, 3))])


def is_eye(uv):
    return np.hypot(uv[..., 0] - 0.19, uv[..., 1] - 0.715) < 0.075


def slim_down(part, glb, names):
    skin = glb.facts["skins"][0]
    matrices = glb.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(np.float64)
    lengths = {"Thigh": 0.43, "Calf": 0.43, "UpperArm": 0.28, "Forearm": 0.25}
    # The jacket follows the body a little: narrower at the waist, as it was at the shoulders.
    middle = sum(part.weights[:, i] for i, name in enumerate(names) if name.split()[-1] in ("Spine", "Spine1", "Spine2", "Pelvis"))
    z = part.points[:, 2]
    waist = 0.09 * smooth(0.90, 1.08, z) * smooth(1.34, 1.14, z) * middle
    part.points[:, :2] *= (1 - waist)[:, None]
    # The ends of the jeans hang on the feet. For their width, count them as lower legs.
    spot = np.zeros((len(part.points), 2))
    spot[part.faces.ravel()] = part.uv.reshape(-1, 2)
    jeans = (spot[:, 1] < 0.455) & (np.abs(spot[:, 0] - 0.5) > 0.185)
    hold = part.weights.copy()
    for side in "LR":
        calf = names.index(f"Bip01 {side} Calf")
        for name in ("Foot", "Toe0"):
            foot = names.index(f"Bip01 {side} {name}")
            hold[jeans, calf] += hold[jeans, foot]
            hold[jeans, foot] = 0
    for field in ("points", "both"):
        source = part.points if field == "points" else part.points_before + part.pump
        moved = np.zeros_like(source)
        for bone in np.nonzero(hold.any(axis=0))[0]:
            weight = hold[:, bone:bone + 1]
            local = np.c_[source, np.ones(len(source))] @ matrices[bone].T
            kind = names[bone].split()[-1]
            if kind in SLIM:
                # In the space of a bone, x runs along it. y and z are how far we are from it.
                along = np.clip(local[:, 0] / lengths[kind], 0, 1)
                width = SLIM[kind][0] + (SLIM[kind][1] - SLIM[kind][0]) * along
                local[:, 1:3] *= width[:, None]
            moved += weight * (local @ np.linalg.inv(matrices[bone]).T)[:, :3]
        moved /= hold.sum(axis=1, keepdims=True)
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


def find_normals(points, faces):
    normals = np.zeros_like(points)
    a, b, c = (points[faces[:, k]] for k in range(3))
    flat = np.cross(b - a, c - a)
    for k in range(3):
        np.add.at(normals, faces[:, k], flat)
    return normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)


# ---------- 4: hair ----------

def find_hairline(p):
    """Above 0 where hair grows, in meters. Front, temples, around the ears, and the neck."""
    angle = np.arctan2(np.abs(p[:, 0]), -(p[:, 1] - SKULL[1]))     # 0 is the front, pi the back.
    line = np.interp(angle, [0.0, 0.45, 0.80, 1.05, 1.25, 1.55, 1.85, 2.2, 2.6, np.pi],
                     [1.757, 1.757, 1.753, 1.731, 1.713, 1.709, 1.690, 1.642, 1.618, 1.610])
    return p[:, 2] - line


def plant_hair(head):
    """Cards: narrow strips that start on the skin, bend with the head, and end in the air."""
    normals = find_normals(head.points, head.faces)
    corners = head.points[head.faces]
    size = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1)
    spot = head.uv.mean(axis=1)
    is_ear = (np.abs(np.abs(spot[:, 0] - 0.5) - 0.255) < 0.045) & (np.abs(spot[:, 1] - 0.36) < 0.065)
    size *= (corners.mean(axis=1)[:, 2] > 1.62) * ~is_eye(spot) * ~is_ear
    picks = random.choice(len(size), 60000, p=size / size.sum())
    mix = random.dirichlet((1, 1, 1), len(picks))
    roots = (corners[picks] * mix[..., None]).sum(axis=1)
    out = norm((normals[head.faces[picks]] * mix[..., None]).sum(axis=1))
    away = norm(roots - SKULL)
    # Only on the outside, not in the mouth.
    far = np.linalg.norm(roots - SKULL, axis=1)
    height = find_hairline(roots)
    fine = (height > 0.001) & ((out * away).sum(axis=1) > 0.45) & (far > 0.068)
    ground = mathutils.kdtree.KDTree(int(((out * away).sum(axis=1) > 0.45).sum()))
    for number in np.nonzero((out * away).sum(axis=1) > 0.45)[0]:
        ground.insert(roots[number], number)
    ground.balance()
    every_root, every_away = roots, away
    roots, away, height = roots[fine], away[fine], height[fine]
    chosen, grid = [], {}
    for i, p in enumerate(roots):       # Keep some distance, so nothing looks like a brush.
        top = smooth(1.735, 1.775, p[2])
        space = 0.0046 - 0.0002 * top
        key = tuple((p / 0.0062).astype(int))
        near = [q for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1) for q in grid.get((key[0] + dx, key[1] + dy, key[2] + dz), [])]
        if all(np.linalg.norm(p - q) > space for q in near):
            grid.setdefault(key, []).append(p)
            chosen.append(i)
    points, uvs, faces, shade = [], [], [], []
    for i in chosen:
        p, n, edge = roots[i], away[i], height[i]
        top = smooth(1.722, 1.775, p[2])            # 1 on top, 0 at the sides and the back.
        front = smooth(0.02, -0.09, p[1])
        length = (0.027 + 0.023 * top + 0.016 * top * front) * (0.55 + 0.45 * smooth(0.0, 0.02, edge)) * random.uniform(0.75, 1.2)
        width = (0.0105 + 0.0020 * top) * random.uniform(0.8, 1.25)
        # The front is brushed up and back, and the top to one side. The rest lies down.
        way = (np.array([0.60, -0.5, 0.0]) * (1 - front) + np.array([0.45, 0.9, 0.0]) * front) * top + np.array([0.0, 0.35, -1.0]) * (1 - top)
        way = way + random.normal(0, 0.38 if top > 0.5 else 0.16, 3)
        way = norm(way - n * (way @ n))
        side = norm(np.cross(way, n))
        side = norm(side + n * random.normal(0, 0.22))
        steps = 4 if top > 0.3 else 3
        place, grow = p, n
        high = (0.0045 + 0.014 * top + 0.014 * top * front) * random.uniform(0.35, 1.25)
        if edge < 0.012 and p[1] < -0.03:    # Small hairs at the forehead hide where it starts.
            high *= 0.6
            length *= 0.8
        column = random.integers(0, 8)
        base = len(points)
        for step in range(steps + 1):
            t = step / steps
            for s in (-1, 1):
                points.append(place + side * s * width / 2 * (1 - 0.35 * t))
                uvs.append([(column + 0.5 + s * 0.47) / 8, 0.02 + 0.96 * (1 - t)])
                shade.append(norm(n * 1.0 + grow * 0.35 + side * s * 0.25))
            # Every next bit lies a little higher above the head. The tip falls down again.
            t = (step + 1) / steps
            _, number, _ = ground.find(place + way * length / steps)
            step_up = every_away[number]
            new_place = place + way * length / steps
            new_place += step_up * ((every_root[number] - new_place) @ step_up + high * np.sin(t * 2.3) + 0.0012)
            grow = norm(new_place - place)
            way = norm(way - step_up * (way @ step_up))
            place = new_place
        for step in range(steps):
            a = base + step * 2
            faces += [[a, a + 1, a + 2], [a + 1, a + 3, a + 2]]
    print(len(chosen), "cards of hair")
    return np.array(points), np.array(uvs), np.array(faces), np.array(shade)


def paint_hair():
    """Eight tufts next to each other. The root is at the bottom, and the tips end one by one."""
    size, across = 512, 1024
    color = np.zeros((size, across, 3), np.float32) + np.array([0.075, 0.055, 0.042], np.float32)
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
            tone = light[:, None] * np.array([0.125, 0.092, 0.068]) * random.uniform(0.9, 1.1, 3)
            for k in np.nonzero(t < end)[0]:
                columns = np.arange(max(int(x[k] - 4), 0), min(int(x[k] + 5), wide))
                cover = np.clip(thick[k] / 2 + 0.5 - np.abs(columns + 0.5 - x[k]), 0, 1)
                spot = (k, tuft * wide + columns)
                color[spot] = color[spot] * (1 - cover[:, None]) + tone[k] * cover[:, None]
                alpha[spot] = np.maximum(alpha[spot], cover)
    return Image.fromarray((np.clip(np.dstack([color, alpha]), 0, 1) * 255).astype(np.uint8), "RGBA")


# ---------- 5: how much sky every spot sees ----------

def bake_shadow(parts, hair):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 48
    scene.cycles.device = "CPU"
    world = scene.world = bpy.data.worlds.new("sky")
    world.light_settings.distance = 0.22
    things = {name: make_mesh(name, part.points, part.faces, part.uv) for name, part in parts.items()}
    make_mesh("hair", hair[0], hair[2], hair[1][hair[2]]).data.materials.append(bpy.data.materials.new("hair"))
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
        # A map of where hair grows: gray is the hairline, and white is 2 cm inside it.
        height = np.clip(find_hairline(parts[name].points) / 0.04 + 0.5, 0, 1)
        colors = np.repeat(height[:, None], 4, axis=1).astype(np.float32)
        thing.data.attributes.new("height", "FLOAT_COLOR", "POINT").data.foreach_set("color", colors.ravel())
        nodes, links = material.node_tree.nodes, material.node_tree.links
        source, glow = nodes.new("ShaderNodeAttribute"), nodes.new("ShaderNodeEmission")
        source.attribute_name = "height"
        links.new(source.outputs["Color"], glow.inputs["Color"])
        links.new(glow.outputs[0], next(n for n in nodes if n.type == "OUTPUT_MATERIAL").inputs["Surface"])
        scene.cycles.samples = 1
        bpy.ops.object.bake(type="EMIT", margin=12)
        scene.cycles.samples = 48
        values = np.array(image.pixels[:], np.float32).reshape(1024, 1024, 4)[..., 0]
        Image.fromarray((values * 255).astype(np.uint8)).save(CACHE / "hairline.png")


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
    primitives = glb.facts["meshes"][0]["primitives"]
    materials = glb.facts["materials"]
    parts = {materials[p["material"]]["name"]: Part(glb, p, len(names)) for p in primitives}
    take_off_cap(parts["head"], names.index("Bip01 Head"))
    slim_down(parts["body"], glb, names)
    for part in parts.values():
        round_off(part)
    hair = plant_hair(parts["head"])
    bake_shadow(parts, hair)

    for primitive in primitives:
        part = parts[materials[primitive["material"]]["name"]]
        write(glb, primitive, part.points, part.faces, part.uv, find_normals(part.points, part.faces), part.weights, part.pump)
    weights = np.zeros((len(hair[0]), len(names)))
    weights[:, names.index("Bip01 Head")] = 1
    picture = CACHE / "hair.png"
    paint_hair().save(picture)
    # Called "opacity", like the hair of everybody else.
    materials.append({"name": "opacity", "alphaMode": "MASK", "alphaCutoff": 0.4, "doubleSided": True, "pbrMetallicRoughness": {
        "metallicFactor": 0, "roughnessFactor": 0.62,
        "baseColorTexture": {"index": glb.put_picture("opacity_color", picture.read_bytes(), "image/png")}}})
    primitives.append({"material": len(materials) - 1, "mode": 4})
    write(glb, primitives[-1], hair[0], hair[2], hair[1][hair[2]], hair[3], weights, np.zeros_like(hair[0]))
    glb.facts["asset"].setdefault("extras", {})["sculpted"] = True
    GLB.write_bytes(glb.pack())
    print({name: len(part.faces) for name, part in parts.items()}, "hair", len(hair[2]), "triangles")


main()
