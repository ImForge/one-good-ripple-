"""Step 2: turn the downloaded map into city.json, which the game reads.

Run after download_map.py:
    pip install shapely
    python build_city.py

The map uses longitude and latitude. The game uses meters:
    x = meters east of the map center
    z = meters SOUTH of the center (in Godot, "forward" is -Z, so north is -Z)
Inside this script, points are (east, north). They are flipped when saved.
"""

import json
import math
import random
from collections import defaultdict
from pathlib import Path

import shapely
import shapely.affinity
import shapely.ops
from shapely.geometry import LineString, Point, Polygon, box, shape
from shapely.geometry.polygon import orient
from shapely.ops import unary_union
from shapely.strtree import STRtree

from download_map import (
    CENTER_LAT, CENTER_LON, HALF_SIZE, METERS_PER_DEGREE_LAT, METERS_PER_DEGREE_LON,
)

HERE = Path(__file__).parent
FEET = 0.3048
DEFAULT_HEIGHT = 12.0   # meters, for a building with no recorded height
ARCH_BIN = "1088400"    # the city's ID number for the Washington Square Arch
SQUARE = box(-HALF_SIZE, -HALF_SIZE, HALF_SIZE, HALF_SIZE)

BRICKS = [
    (0.55, 0.27, 0.21), (0.62, 0.34, 0.26), (0.48, 0.25, 0.21), (0.43, 0.29, 0.24),
    (0.70, 0.49, 0.37), (0.74, 0.66, 0.55), (0.58, 0.43, 0.34), (0.80, 0.76, 0.69),
]
STONES = [(0.77, 0.71, 0.61), (0.69, 0.65, 0.59), (0.62, 0.40, 0.31), (0.72, 0.60, 0.47)]


# Places we added ourselves. The real neighborhood has empty lots and very few gas
# stations, so: [kind, x and z of the middle of its front, direction inward, width, depth].
PLACES = [
    ("gas", 116.4, 185.8, -122.1, 28.0, 21.0),
    ("gas", -16.9, -205.0, -120.8, 24.0, 17.0),
    ("court", 50.7, -131.9, 151.8, 19.0, 17.0),
    ("court", -59.5, -185.8, -120.1, 17.0, 15.0),
    # The bigger map. The last two stand where the real West 4th Street Courts are.
    ("gas", 368.0, 416.8, 56.0, 28.0, 21.0),
    ("gas", 205.5, -546.8, 60.5, 28.0, 21.0),
    ("gas", -244.5, -499.6, 22.5, 28.0, 21.0),
    ("gas", -93.0, 489.3, 56.0, 28.0, 21.0),
    ("court", 425.4, 363.5, 57.0, 19.0, 17.0),
    ("court", 188.9, -381.2, 150.5, 17.0, 15.0),
    ("court", -317.2, -41.8, -27.3, 19.0, 17.0),
    ("court", -306.2, -63.1, -27.3, 19.0, 17.0),
]
PAVED_PARKS = {"West 4th Street Courts", "William F. Passannante Ballfield"}  # No grass here.
GREEN_PARKS = {"Washington Square Park", "Union Square Park", "Jefferson Market Garden", "Christopher Park"}

# Famous things, at their real spots: [x, z, direction they face in degrees].
LANDMARKS = {
    "cube": (531.0, 100.0, 0.0),      # The Alamo, on Astor Place. It spins when you push it.
    "rider": (591.0, -488.0, 151.0),  # George Washington on his horse, in Union Square.
}
# The old Jefferson Market courthouse. The city only records the height of its tower.
COURTHOUSE_BIN = "1082668"
COURTHOUSE_ROOF = 17.0


# ---------- Reading ----------

def load(name):
    """Returns [(shape in meters, its details), ...] for one layer."""
    def to_meters(points):
        points[:, 0] = (points[:, 0] - CENTER_LON) * METERS_PER_DEGREE_LON
        points[:, 1] = (points[:, 1] - CENTER_LAT) * METERS_PER_DEGREE_LAT
        return points

    data = json.loads((HERE / "source" / f"{name}.geojson").read_text())
    found = [
        (shapely.make_valid(shapely.transform(shape(f["geometry"]), to_meters)), f["properties"])
        for f in data["features"]
    ]
    if name == "buildings":  # Two small ones make room for the places we added.
        taken = unary_union([place_shape(p) for p in PLACES])
        found = [(g, p) for g, p in found if g.intersection(taken).area < 1.0]
    return found


def place_shape(place, front=0.0):
    """The ground a place covers. "front" makes it stick out toward the street."""
    _, x, z, angle, width, depth = place
    inward = (math.cos(math.radians(angle)), math.sin(math.radians(angle)))
    along = (-inward[1], inward[0])
    return Polygon([
        (x + along[0] * a * width / 2 + inward[0] * b, -z + along[1] * a * width / 2 + inward[1] * b)
        for a, b in ((-1, -front), (1, -front), (1, depth), (-1, depth))])


def make_places(road):
    """What the game needs to build them: the middle, the direction, and how far the curb is."""
    result = []
    for place in PLACES:
        kind, x, z, angle, width, depth = place
        inward = (math.cos(math.radians(angle)), math.sin(math.radians(angle)))
        along = (-inward[1], inward[0])
        curbs = []
        for side in (-1, 1):  # From the middle of each driveway to the road.
            start = (x + along[0] * side * width * 0.3, -z + along[1] * side * width * 0.3)
            line = LineString([start, (start[0] - inward[0] * 25, start[1] - inward[1] * 25)])
            curbs.append(round(road.intersection(line).distance(Point(start)), 2))
        result.append({
            "kind": kind, "x": round(x + inward[0] * depth / 2, 2), "z": round(z - inward[1] * depth / 2, 2),
            "angle": round(math.atan2(-inward[0], inward[1]), 4), "width": width, "depth": depth, "curbs": curbs,
        })
    return result


def keep_clear(spots, step, area):
    """Leaves out the things that would stand in a driveway."""
    kept = []
    for i in range(0, len(spots), step):
        if not area.contains(Point(spots[i], -spots[i + 1])):
            kept += spots[i:i + step]
    return kept


def merged(name):
    """One layer as a single tidy shape, cut to the edges of the map."""
    together = unary_union([g for g, _ in load(name)]).simplify(0.05)
    return shapely.set_precision(together.intersection(SQUARE), 0.01)


def polygons(geometry):
    return [p for p in getattr(geometry, "geoms", [geometry]) if p.geom_type == "Polygon" and p.area > 0]


# ---------- Writing ----------

def flat(points):
    """[(east, north), ...] becomes [x, z, x, z, ...]."""
    return [round(v, 2) + 0.0 for p in points for v in (p[0], -p[1])]


def triangles(geometry):
    """Cuts a flat shape into triangles, because graphics cards only draw those."""
    result = []
    for polygon in polygons(geometry):
        for t in shapely.constrained_delaunay_triangles(polygon).geoms:
            # Clockwise from above is the side Godot treats as the front.
            result += flat(orient(t, -1).exterior.coords[:3])
    return result


# ---------- The parts of the city ----------

def make_ground():
    """Splits the square into pieces that never overlap, so nothing flickers."""
    road = merged("roadbed")
    walk = shapely.set_precision(merged("sidewalk").difference(road), 0.01)
    park_shapes = [(g, p) for g, p in load("park")]
    park = shapely.set_precision(
        unary_union([g for g, _ in park_shapes]).simplify(0.05).intersection(SQUARE).difference(road), 0.01)
    main_park = next(g for g, p in park_shapes if p["park_name"] == "Washington Square Park")

    # The fountain is the round hole in the paths near the middle of the park.
    holes = [Polygon(r) for poly in polygons(walk) for r in poly.interiors]
    fountain = min(
        (h for h in holes if 200 < h.area < 900 and h.area / h.minimum_rotated_rectangle.area < 0.82),
        key=lambda h: h.centroid.distance(main_park.centroid))

    green = unary_union([g for g, p in park_shapes if p["park_name"] in GREEN_PARKS])
    paved = unary_union([g for g, p in park_shapes if p["park_name"] in PAVED_PARKS]).intersection(SQUARE).difference(road)
    path = walk.intersection(green).union(fountain)
    walk = shapely.set_precision(walk.union(paved), 0.01)
    pavement = walk.difference(path)
    grass = park.difference(walk).difference(fountain)
    lot = SQUARE.difference(unary_union([road, path, pavement, grass]))
    layers = {"road": road, "pavement": pavement, "path": path, "grass": grass, "lot": lot}
    layers = {k: shapely.set_precision(v, 0.01) for k, v in layers.items()}

    # A curb runs wherever the road ends, except at the edge of the map.
    inside = SQUARE.buffer(-0.05)
    curbs = []
    for polygon in polygons(road):
        polygon = orient(polygon)
        for ring in [polygon.exterior, *polygon.interiors]:
            points = list(ring.coords)
            for a, b in zip(points, points[1:]):
                if inside.contains(Point((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)):
                    curbs += flat([a, b])
    radius = math.sqrt(fountain.area / math.pi)
    center = fountain.centroid
    return layers, curbs, {"x": round(center.x, 2), "z": round(-center.y, 2), "radius": round(radius, 2)}


def find_entrance(polygon, height, blank_sides, road, pavement):
    """Decides whether a building can have a real inside, and where its door goes.

    Only simple, box-shaped buildings of a sensible size qualify. Returns the box's
    middle, size, direction and which sides are windowless, or None.
    """
    frame = polygon.minimum_rotated_rectangle
    if polygon.interiors or polygon.area / frame.area < 0.95 or not 9 <= height <= 27:
        return None
    if not SQUARE.buffer(-8).contains(frame):
        return None
    corners = list(orient(frame).exterior.coords)[:4]
    best = None
    for i in range(4):
        a, b = corners[i], corners[(i + 1) % 4]
        width = math.dist(a, b)
        depth = polygon.minimum_rotated_rectangle.area / width
        if not (6.2 <= width <= 16 and 10.5 <= depth <= 26):
            continue
        right = ((b[0] - a[0]) / width, (b[1] - a[1]) / width)
        out = (right[1], -right[0])
        # The entrance hall is on the left when you face the building.
        door = (a[0] + right[0] * 1.5, a[1] + right[1] * 1.5)
        steps = [Point(door[0] + out[0] * d, door[1] + out[1] * d) for d in (0.6, 1.2, 1.8)]
        if all(pavement.contains(p) for p in steps):
            distance = road.distance(steps[0])
            if distance < 9 and (best is None or distance < best[0]):
                best = (distance, i, width, depth, out)
    if best is None:
        return None
    _, i, width, depth, out = best
    middle = frame.centroid
    sides = [blank_sides(corners[(i + k) % 4], corners[(i + k + 1) % 4]) for k in range(4)]
    if sides[0]:
        return None
    return {
        "x": round(middle.x, 3), "z": round(-middle.y, 3),
        "width": round(width, 3), "depth": round(depth, 3),
        # The turn that makes +Z point out of the front door.
        "angle": round(math.atan2(out[0], -out[1]), 4),
        "blank": {"right": sides[1], "back": sides[2], "left": sides[3]},
    }


def make_buildings(road, pavement):
    raw = []
    arch = None
    # Buildings keep the number they had in the last city.json, and new ones come after.
    # So when the map grows, the buildings you can enter keep their order.
    before = HERE / "city.json"
    known = {b["bin"]: i for i, b in reversed(list(enumerate(json.loads(before.read_text())["buildings"])))} if before.exists() else {}
    for geometry, info in sorted(load("buildings"), key=lambda b: (known.get(b[1]["bin"], math.inf), b[1]["bin"])):
        if not geometry.intersects(SQUARE):
            continue  # Only for the view. See make_backdrop.
        height = float(info.get("height_roof") or 0) * FEET or DEFAULT_HEIGHT
        if info["bin"] == COURTHOUSE_BIN:
            height = COURTHOUSE_ROOF
        if info["bin"] == ARCH_BIN:
            arch = (geometry, height)
            continue
        for polygon in polygons(geometry.simplify(0.1)):
            if polygon.area > 4:
                raw.append((orient(polygon), height, info))

    tree = STRtree([p for p, _, _ in raw])
    buildings = []
    towers = []
    for index, (polygon, height, info) in enumerate(raw):
        # The same building always gets the same look.
        rng = random.Random(f"{info['bin']}-{round(polygon.area)}")
        color = rng.choice(STONES if height > 32 else BRICKS)
        shade = rng.uniform(0.9, 1.08)

        rings = []
        for ring in [polygon.exterior, *polygon.interiors]:
            points = list(ring.coords)
            # For each wall: 0 has windows, 1 has none, 2 has windows and faces a street.
            blank = []
            for a, b in zip(points, points[1:]):
                # Step 0.4 m out from the middle of the wall. If that lands in the
                # neighbor, the two buildings touch, so this wall has no windows.
                length = math.dist(a, b)
                if length < 0.01:
                    blank.append(1)
                    continue
                out = Point(
                    (a[0] + b[0]) / 2 + (b[1] - a[1]) / length * 0.4,
                    (a[1] + b[1]) / 2 - (b[0] - a[0]) / length * 0.4)
                hits = tree.query(out, predicate="intersects")
                if any(i != index for i in hits):
                    blank.append(1)
                else:
                    blank.append(2 if length > 3 and road.distance(out) < 9 else 0)
            rings.append({"points": flat(points), "walls": blank})

        def blank_side(a, b, index=index):
            """True if most of this side is up against another building."""
            length = math.dist(a, b)
            out = ((b[1] - a[1]) / length * 0.5, -(b[0] - a[0]) / length * 0.5)
            touching = 0
            for t in (0.1, 0.3, 0.5, 0.7, 0.9):
                spot = Point(a[0] + (b[0] - a[0]) * t + out[0], a[1] + (b[1] - a[1]) * t + out[1])
                touching += any(k != index for k in tree.query(spot, predicate="intersects"))
            return touching >= 2

        entrance = find_entrance(polygon, height, blank_side, road, pavement)
        buildings.append({
            "entrance": entrance,
            "bin": info["bin"],
            "height": round(height, 2),
            "color": [round(min(1.0, c * shade), 3) for c in color],
            "seed": round(rng.random(), 3),
            "rings": rings,
            "roof": triangles(polygon),
        })

        # Wooden water towers stand on many of New York's taller roofs.
        if not entrance and height > 20 and polygon.area > 180 and rng.random() < 0.7:
            spot = shapely.maximum_inscribed_circle(polygon)
            if spot.length > 3.5:
                towers += [*flat([spot.coords[0]]), round(height, 2)]
    return buildings, towers, arch


def make_backdrop():
    """Plain boxes for the buildings past the edge: [x, z, width, depth, angle, height, seed]."""
    boxes = []
    for geometry, info in load("buildings"):
        height = float(info.get("height_roof") or 0) * FEET or DEFAULT_HEIGHT
        if geometry.intersects(SQUARE) or geometry.area < 60 or height < 7:
            continue
        a, b, c = orient(geometry.minimum_rotated_rectangle).exterior.coords[:3]
        width, depth = math.dist(a, b), math.dist(b, c)
        fill = math.sqrt(geometry.area / (width * depth))  # Odd shapes get a smaller box.
        middle = geometry.centroid
        boxes += [*flat([(middle.x, middle.y)]), round(width * fill, 1), round(depth * fill, 1),
                  round(math.atan2(b[1] - a[1], b[0] - a[0]), 3), round(height, 1),
                  round(random.Random(info["bin"]).random(), 3)]
    return boxes


def make_landmarks():
    marks = [{"kind": kind, "x": x, "z": z, "angle": round(math.radians(turn), 3), "height": 0.0}
             for kind, (x, z, turn) in LANDMARKS.items()]
    shape_, info = next(b for b in load("buildings") if b[1]["bin"] == COURTHOUSE_BIN)
    corner = min(street_ends(), key=lambda p: Point(p).distance(shape_))
    spot = shapely.ops.nearest_points(shape_.buffer(-3.4), Point(corner))[0]
    a, b = list(shape_.minimum_rotated_rectangle.exterior.coords)[:2]
    marks.append({"kind": "clock_tower", "x": round(spot.x, 2), "z": round(-spot.y, 2),
                  "angle": round(math.atan2(b[1] - a[1], b[0] - a[0]), 3),
                  "height": round(float(info["height_roof"]) * FEET, 1)})
    return marks


def make_arch(footprint, height):
    """The Washington Square Arch: its real spot, size and direction, simply shaped."""
    corners = list(footprint.minimum_rotated_rectangle.exterior.coords)
    sides = sorted([(math.dist(corners[i], corners[i + 1]), i) for i in range(4)])
    width, i = sides[-1]
    depth = sides[0][0]
    along = [(corners[i + 1][k] - corners[i][k]) / width for k in (0, 1)]
    across = (along[1], -along[0])
    middle = footprint.minimum_rotated_rectangle.centroid

    def slab(face, thickness):
        """Gives a flat face (width, height) some thickness. Returns x, y, z triples."""
        def place(u, v, side):
            d = side * thickness / 2
            return [round(middle.x + along[0] * u + across[0] * d, 3), round(v, 3),
                    round(-(middle.y + along[1] * u + across[1] * d), 3)]
        out = []
        for polygon in polygons(face):
            for t in shapely.constrained_delaunay_triangles(polygon).geoms:
                a, b, c = orient(t, -1).exterior.coords[:3]
                for p in (a, b, c):
                    out += place(*p, 1)
                for p in (a, c, b):
                    out += place(*p, -1)
            polygon = orient(polygon)
            for ring in [polygon.exterior, *polygon.interiors]:
                points = list(ring.coords)
                for a, b in zip(points, points[1:]):
                    for p, side in ((a, 1), (a, -1), (b, -1), (a, 1), (b, -1), (b, 1)):
                        out += place(*p, side)
        return out

    half = width / 2
    gap = width * 0.25  # half the width of the opening
    spring = height * 0.45
    opening = unary_union([box(-gap, -1, gap, spring), Point(0, spring).buffer(gap, 24)])
    body = box(-half * 0.94, 0, half * 0.94, height).difference(opening)
    stone = slab(body, depth * 0.88)
    for low, high in ((0.72, 0.755), (0.965, 1.0)):  # two ledges near the top
        stone += slab(box(-half, height * low, half, height * high), depth)
    for sign in (-1, 1):  # a wider foot under each leg
        stone += slab(box(*sorted((sign * gap, sign * half))[:1], 0, max(sign * gap, sign * half), 1.6), depth)
    return stone


def make_trees(road, buildings_shape):
    trees = []
    for point, info in load("trees"):
        alive = info.get("tpstructure") == "Full" and info.get("tpcondition") != "Dead"
        if alive and SQUARE.contains(point) and not road.contains(point) and not buildings_shape.contains(point):
            trunk_cm = min(float(info.get("dbh") or 6) * 2.54, 120)
            trees += [*flat([(point.x, point.y)]), round(max(trunk_cm, 8), 1)]
    return trees


def sign_name(name):
    words = " ".join(name.split()).title()
    for old, new in {"Mac Dougal": "MacDougal", "La Guardia": "LaGuardia", " Aly": " Alley",
                     "Ave Of The": "Ave of the"}.items():
        words = words.replace(old, new)
    return words


def make_signs(road, pavement):
    """Finds where two named streets meet and puts one signpost on a corner."""
    meets = defaultdict(dict)
    for line, info in load("streets"):
        if info["rw_type"] != "1":
            continue
        for part in getattr(line, "geoms", [line]):
            points = list(part.coords)
            for end, other in ((points[0], points[1]), (points[-1], points[-2])):
                angle = math.atan2(other[1] - end[1], other[0] - end[0])
                meets[round(end[0]), round(end[1])][sign_name(info["full_street_name"])] = angle
    signs = []
    for (x, y), streets in sorted(meets.items()):
        if len(streets) < 2 or not SQUARE.buffer(-6).contains(Point(x, y)):
            continue
        spots = []
        for step in range(24):
            turn = math.tau * step / 24
            for distance in range(4, 26):
                spot = Point(x + math.cos(turn) * distance, y + math.sin(turn) * distance)
                if pavement.contains(spot) and road.distance(spot) > 0.5:
                    spots.append((distance, step, spot))
                    break
        if spots:
            spot = min(spots)[2]
            signs.append({
                "x": round(spot.x, 2), "z": round(-spot.y, 2),
                "names": [{"text": n, "angle": round(a, 3)} for n, a in list(streets.items())[:2]],
            })
    return signs


def street_ends():
    """{(x, y) of a crossing: [(street name, angle leaving the crossing, road width), ...]}"""
    ends = defaultdict(list)
    for line, info in load("streets"):
        if info["rw_type"] != "1":
            continue
        width = float(info.get("streetwidth") or 30) * FEET
        for part in getattr(line, "geoms", [line]):
            points = list(part.coords)
            for end, other in ((points[0], points[1]), (points[-1], points[-2])):
                angle = math.atan2(other[1] - end[1], other[0] - end[0])
                ends[round(end[0]), round(end[1])].append((info["full_street_name"], angle, width))
    return ends


def make_crosswalks(road):
    """White stripes where each street meets a crossing. Returns them with their area."""
    stripes = []
    lanes = []
    inner_road = road.buffer(-0.35)
    shapely.prepare(inner_road)
    for (x, y), streets in street_ends().items():
        if len({name for name, _, _ in streets}) < 2:
            continue
        for name, angle, width in streets:
            crossing = max(w for n, _, w in streets if n != name)
            if width < 7 or crossing < 7:
                continue  # Alleys have no crosswalks.
            along = (math.cos(angle), math.sin(angle))
            side = (-along[1], along[0])
            near, far = crossing / 2 + 1.3, crossing / 2 + 4.3
            before = len(stripes)
            count = int(width / 2 / 1.2) + 1
            for k in range(-count, count + 1):
                corners = [(x + along[0] * d + side[0] * (k * 1.2 + w), y + along[1] * d + side[1] * (k * 1.2 + w))
                           for d, w in ((near, -0.3), (far, -0.3), (far, 0.3), (near, 0.3))]
                stripe = Polygon(corners)
                if inner_road.contains(stripe) and SQUARE.contains(stripe):
                    stripes.append(stripe)
            if len(stripes) > before + 1:
                # The strip people walk on reaches onto the sidewalk on both sides.
                half = width / 2 + 3.5
                lanes.append(Polygon([(x + along[0] * d + side[0] * w, y + along[1] * d + side[1] * w)
                                      for d, w in ((near, -half), (far, -half), (far, half), (near, half))]))
    return unary_union(stripes), unary_union(lanes)


def make_walkways(pavement, path, road, lanes, solid, trees, things, fountain):
    """Where people can walk: sidewalks, park paths and crossings, minus everything in the way."""
    ground = unary_union([pavement, path]).buffer(0.05)
    ground = unary_union([ground, lanes.intersection(unary_union([road, ground]))])
    in_the_way = [solid, Point(fountain["x"], -fountain["z"]).buffer(fountain["radius"] + 0.2, quad_segs=6)]
    in_the_way += [Point(x, -z).buffer(2.6, quad_segs=4) for x, z, _ in LANDMARKS.values()]
    in_the_way += [Point(trees[i], -trees[i + 1]).buffer(0.35, quad_segs=1) for i in range(0, len(trees), 3)]
    for name, size in (("lamps", 0.2), ("hydrants", 0.25), ("bins", 0.4), ("benches", 0.5), ("bike_racks", 1.5)):
        spots = things[name]
        in_the_way += [Point(spots[i], -spots[i + 1]).buffer(size, quad_segs=1) for i in range(0, len(spots), 3)]
    # Shrunk by a person's width, so anyone inside this area fits everywhere.
    area = ground.difference(unary_union(in_the_way)).intersection(SQUARE.buffer(-4))
    area = area.buffer(-0.4, quad_segs=1).simplify(0.08)
    # Leave out islands that connect to nothing.
    parts = [p for p in polygons(area) if p.area > 400]
    print("walkable parts:", sorted((round(p.area), [round(v) for v in p.bounds]) for p in parts))
    return unary_union(parts)


def make_street_things(road, pavement, path, grass, crosswalks, solid, trees):
    """Places lamps, hydrants, bins, benches and parked cars by simple rules."""
    rng = random.Random(1892)
    bike_rng = random.Random(1903)  # Its own, so adding bikes doesn't change the cars.
    crossings = STRtree([Point(p) for p, s in street_ends().items() if len({n for n, _, _ in s}) > 1])
    tree_spots = STRtree([Point(trees[i], -trees[i + 1]) for i in range(0, len(trees), 3)])
    inside = SQUARE.buffer(-3)
    things = {"lamps": [], "hydrants": [], "bins": [], "cars": [], "benches": [], "bike_racks": [], "motorcycles": []}

    def clear(spot, distance):
        nearest = tree_spots.geometries[tree_spots.nearest(spot)]
        return nearest.distance(spot) > distance and solid.distance(spot) > 0.5

    wide = road.buffer(-3.2).buffer(3.2)  # Leaves out the alleys.
    for polygon in polygons(road):
        for ring in [polygon.exterior, *polygon.interiors]:
            line = LineString(ring.coords)
            position = 3.0
            count = 0
            while position < line.length - 3:
                here, ahead = line.interpolate(position - 0.5), line.interpolate(position + 0.5)
                spot = line.interpolate(position)
                position += 1.0
                if not inside.contains(spot) or here.distance(ahead) < 0.98:
                    continue
                direction = math.atan2(ahead.y - here.y, ahead.x - here.x)
                normal = (-math.sin(direction), math.cos(direction))
                if road.contains(Point(spot.x + normal[0], spot.y + normal[1])):
                    normal = (-normal[0], -normal[1])  # Now it points at the sidewalk.
                curb = Point(spot.x + normal[0] * 0.6, spot.y + normal[1] * 0.6)
                facing = round(math.atan2(-normal[0], normal[1]), 3)  # Toward the road.
                from_crossing = crossings.geometries[crossings.nearest(spot)].distance(spot)

                count += 1
                if pavement.contains(curb):
                    kind = None
                    if count % 26 == 0:
                        kind = "lamps"
                    elif count % 97 == 40:
                        kind = "hydrants"
                    elif count % 88 == 70 and clear(curb, 2.6):
                        kind = "bike_racks"
                    elif 12 < from_crossing < 14 and count % 3 == 0:
                        kind = "bins"
                    if kind and clear(curb, 1.2):
                        things[kind] += [*flat([(curb.x, curb.y)]), facing]

                # A parked car needs a straight stretch of a wide road.
                if count % 6 == 0 and from_crossing > 17 and rng.random() < 0.6:
                    middle = Point(spot.x - normal[0] * 1.25, spot.y - normal[1] * 1.25)
                    a, b = line.interpolate(position - 3.6), line.interpolate(position + 1.6)
                    lane = Point(spot.x - normal[0] * 5.5, spot.y - normal[1] * 5.5)
                    if (a.distance(b) > 5.18 and wide.contains(middle.buffer(1.0)) and road.contains(lane)
                            and crosswalks.distance(middle) > 3.5):
                        turn = round(direction + (math.pi if rng.random() < 0.5 else 0), 3)
                        things["cars"] += [*flat([(middle.x, middle.y)]), turn, rng.randrange(1000)]
                # Motorcycles stand in the gaps that cars leave, with their back to the curb.
                elif count % 6 == 0 and from_crossing > 14 and bike_rng.random() < 0.22:
                    middle = Point(spot.x - normal[0] * 1.35, spot.y - normal[1] * 1.35)
                    cars = things["cars"]
                    is_free = all(math.hypot(cars[i] - middle.x, -cars[i + 1] - middle.y) > 3.4 for i in range(0, len(cars), 4))
                    if is_free and wide.contains(middle.buffer(1.0)) and crosswalks.distance(middle) > 2.5:
                        things["motorcycles"] += [*flat([(middle.x, middle.y)]), facing]

    # Benches line the park's paths, facing in.
    for polygon in polygons(path):
        for ring in [polygon.exterior, *polygon.interiors]:
            line = LineString(ring.coords)
            position = 4.0
            while position < line.length - 4:
                a, b = line.interpolate(position - 0.9), line.interpolate(position + 0.9)
                spot = line.interpolate(position)
                position += 7.5
                if a.distance(b) < 1.77:
                    continue
                direction = math.atan2(b.y - a.y, b.x - a.x)
                normal = (-math.sin(direction), math.cos(direction))
                if path.contains(Point(spot.x + normal[0], spot.y + normal[1])):
                    normal = (-normal[0], -normal[1])
                behind = Point(spot.x + normal[0] * 0.5, spot.y + normal[1] * 0.5)
                if grass.contains(behind) and clear(behind, 1.4):
                    things["benches"] += [*flat([(behind.x, behind.y)]), round(math.atan2(-normal[0], normal[1]), 3)]
    return things


CAR_HALF_WIDTH = 0.92


def make_lanes(road, pavement, things):
    """Where cars drive, one lane per direction, with the city's real one-way streets.

    Lanes run down the middle of the free space between the parked cars. They stop
    before each crossing. Between lanes, traffic.gd draws the turn itself.
    """
    cars = things["cars"]
    ends = street_ends()
    numbers = {}
    lanes = []
    parked = STRtree([shapely.affinity.rotate(box(x - 2.35, y - 0.95, x + 2.35, y + 0.95), turn, use_radians=True)
                      for x, y, turn in ((cars[i], -cars[i + 1], cars[i + 2]) for i in range(0, len(cars), 4))])
    free_road = road.buffer(-0.1)
    shapely.prepare(free_road)

    def node(point):
        key = round(point[0]), round(point[1])
        return numbers.setdefault(key, len(numbers))

    def gap_at(point, side):
        """How far to each side of the center line there is nothing."""
        free = []
        for k in range(-24, 25):
            spot = Point(point.x + side[0] * k * 0.25, point.y + side[1] * k * 0.25)
            if free_road.contains(spot) and not len(parked.query(spot.buffer(0.15), "intersects")):
                free.append(k * 0.25)
        # The connected stretch of free road closest to the middle.
        runs = []
        for value in free:
            if runs and value - runs[-1][-1] < 0.3:
                runs[-1].append(value)
            else:
                runs.append([value])
        runs = [r for r in runs if r[-1] - r[0] > 2.0]
        if not runs:
            return None
        best = min(runs, key=lambda r: abs((r[0] + r[-1]) / 2))
        return best[0], best[-1]

    for line, info in load("streets"):
        width = float(info.get("streetwidth") or 0) * FEET
        if info["rw_type"] != "1" or width < 7:
            continue
        for part in getattr(line, "geoms", [line]):
            points = list(part.coords)
            if info["trafdir"] == "TF":
                points.reverse()
            ways = [points, points[::-1]] if info["trafdir"] == "TW" else [points]
            for way in ways:
                whole = LineString(way)
                trims = []
                for end in (way[0], way[-1]):
                    others = [w for n, _, w in ends[round(end[0]), round(end[1])] if n != info["full_street_name"]]
                    trims.append(max(others) / 2 + 5.8 if others else 0.0)
                inside = SQUARE.buffer(-4).intersection(whole)
                if inside.is_empty or inside.geom_type != "LineString":
                    continue
                first, last = (whole.project(Point(inside.coords[i])) for i in (0, -1))
                is_cut = first > 0.5, last < whole.length - 0.5
                start = max(first, trims[0])
                stop = min(last, whole.length - trims[1])
                if stop - start < 8:
                    continue
                count = max(2, int((stop - start) / 4))
                spots, offsets = [], []
                for i in range(count + 1):
                    d = start + (stop - start) * i / count
                    here, ahead = whole.interpolate(d), whole.interpolate(min(d + 0.5, whole.length))
                    if ahead.equals(here):
                        ahead, back = here, whole.interpolate(d - 0.5)
                        way_x, way_y = here.x - back.x, here.y - back.y
                    else:
                        way_x, way_y = ahead.x - here.x, ahead.y - here.y
                    size = math.hypot(way_x, way_y)
                    side = way_y / size, -way_x / size  # To the right.
                    gap = gap_at(here, side)
                    offset = None
                    if gap:
                        low, high = gap
                        if len(ways) == 2:
                            low = max(low, 0.0)
                        elif high - low > 6.5:
                            low = (low + high) / 2 if len(lanes) % 2 else low
                            high = high if len(lanes) % 2 else low + 3.4
                        offset = (low + high) / 2
                    spots.append((here, side))
                    offsets.append(offset)
                known = [o for o in offsets if o is not None]
                if not known:
                    continue
                usual = sorted(known)[len(known) // 2]
                offsets = [usual if o is None else o for o in offsets]
                # A moving average, so nobody swerves around every single car.
                smooth = [sum(offsets[max(0, i - 4):i + 5]) / len(offsets[max(0, i - 4):i + 5]) for i in range(len(offsets))]
                path = [(p.x + s[0] * o, p.y + s[1] * o) for (p, s), o in zip(spots, smooth)]
                # The pole of the traffic light stands on the sidewalk to the right.
                (x1, y1), (x2, y2) = path[-2], path[-1]
                size = math.hypot(x2 - x1, y2 - y1)
                right = (y2 - y1) / size, -(x2 - x1) / size
                pole = None
                for k in range(8, 48):
                    spot = Point(x2 + right[0] * k * 0.25, y2 + right[1] * k * 0.25)
                    if pavement.contains(spot) and road.distance(spot) > 0.45:
                        pole = flat([(spot.x, spot.y)])
                        break
                lanes.append({
                    "pole": pole, "from": -1 if is_cut[0] else node(way[0]), "to": -1 if is_cut[1] else node(way[-1]),
                    "street": sign_name(info["full_street_name"]), "points": flat(path),
                })
    crossings = [None] * len(numbers)
    for (x, y), number in numbers.items():
        names = {n for n, _, w in ends[x, y] if w >= 7}
        crossings[number] = {"x": x, "z": -y, "lights": len(names) > 1}
    # Nobody may park where a passing car would scrape along them.
    paths = unary_union([LineString([(x, -z) for x, z in zip(l["points"][::2], l["points"][1::2])]) for l in lanes])
    for kind, step, size in (("cars", 4, (2.35, 0.95)), ("motorcycles", 3, (0.45, 1.05))):
        kept = []
        for i in range(0, len(things[kind]), step):
            x, z, turn = things[kind][i:i + 3]
            outline = shapely.affinity.rotate(box(x - size[0], -z - size[1], x + size[0], -z + size[1]), turn, use_radians=True)
            if outline.distance(paths) > CAR_HALF_WIDTH + 0.22:
                kept += things[kind][i:i + step]
        print(f"{kind}: kept {len(kept) // step} of {len(things[kind]) // step} next to the lanes")
        things[kind] = kept
    return lanes, crossings


def leave_room(cars):
    """Takes out some cars, so nobody is ever boxed in from both sides."""
    spots = [cars[i:i + 4] for i in range(0, len(cars), 4)]

    def is_boxed_in(car):
        front = back = False
        for other in spots:
            # The front of a car with turn t points to (cos t, -sin t).
            x, z = other[0] - car[0], other[1] - car[1]
            if abs(x) + abs(z) > 13:
                continue  # Too far away to matter.
            along = x * math.cos(car[2]) - z * math.sin(car[2])
            aside = x * math.sin(car[2]) + z * math.cos(car[2])
            if abs(aside) < 1.8 and 0.5 < abs(along) < 7.0:
                front, back = front or along > 0, back or along < 0
        return front and back

    for car in list(spots):
        if is_boxed_in(car):
            spots.remove(car)
    return [value for car in spots for value in car]


def main():
    layers, curbs, fountain = make_ground()
    buildings, towers, (arch_shape, arch_height) = make_buildings(layers["road"], layers["pavement"])
    solid = unary_union([g for g, _ in load("buildings")])
    signs = make_signs(layers["road"], layers["pavement"])
    trees = make_trees(layers["road"], solid)
    crosswalks, crossing_lanes = make_crosswalks(layers["road"])
    things = make_street_things(
        layers["road"], layers["pavement"], layers["path"], layers["grass"], crosswalks, solid, trees)
    places = make_places(layers["road"])
    sights = [Point(x, -z).buffer(4.5) for x, z, _ in LANDMARKS.values()]  # Nothing stands in them.
    driveways = unary_union(sights + [place_shape(p, 11.0 if p[0] == "gas" else 0.5) for p in PLACES])
    trees = keep_clear(trees, 3, driveways)
    things = {name: keep_clear(spots, 4 if name == "cars" else 3, driveways) for name, spots in things.items()}
    things["cars"] = leave_room(things["cars"])
    walkways = make_walkways(layers["pavement"], layers["path"], layers["road"], crossing_lanes, solid, trees, things, fountain)
    lanes, crossings = make_lanes(layers["road"], layers["pavement"], things)
    backdrop = make_backdrop()
    city = {
        "backdrop": backdrop,
        "landmarks": make_landmarks(),
        "places": places,
        "lanes": lanes,
        "crossings": crossings,
        "half_size": HALF_SIZE,
        "ground": {name: triangles(g) for name, g in layers.items()},
        "curbs": curbs,
        "buildings": buildings,
        "water_towers": towers,
        "arch": make_arch(arch_shape, arch_height),
        "fountain": fountain,
        "trees": trees,
        "signs": signs,
        "crosswalks": triangles(crosswalks),
        "walkways": triangles(walkways),
        **things,
    }
    (HERE / "city.json").write_text(json.dumps(city, separators=(",", ":")))

    covered = sum(g.area for g in layers.values())
    print(f"ground covers {covered:.1f} of {SQUARE.area:.1f} square meters")
    print({name: round(g.area) for name, g in layers.items()})
    print(f"{len(backdrop) // 7} more past the edge, only to look at")
    print(f"{len(buildings)} buildings, tallest {max(b['height'] for b in buildings)} m")
    print(f"{len(city['trees']) // 3} trees, {len(signs)} street signs, {len(towers) // 3} water towers")
    print(f"{sum(1 for b in buildings if b['entrance'])} buildings with a real inside")
    print({k: len(v) // (4 if k == "cars" else 3) for k, v in things.items()})
    print(f"people can walk on {walkways.area:.0f} square meters in {len(list(polygons(walkways)))} connected parts")
    print(f"fountain {fountain}, arch {arch_height:.1f} m tall at {arch_shape.centroid}")
    print(f"city.json is {(HERE / 'city.json').stat().st_size / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
