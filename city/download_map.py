"""Step 1: download NYC's own map data for the square around Washington Square Park.

Run once:  python download_map.py
The results are saved in source/, so the game never needs the internet for them.
Uses only what comes with Python.
"""

import json
import math
import urllib.parse
import urllib.request
from pathlib import Path

# The middle of the map: the fountain area of Washington Square Park.
CENTER_LAT, CENTER_LON = 40.7308, -73.9973
HALF_SIZE = 600  # meters from the center to each edge
BACKDROP = 220   # buildings this far past the edge are drawn too, but you can't go there

METERS_PER_DEGREE_LAT = 111_050
METERS_PER_DEGREE_LON = 111_320 * math.cos(math.radians(CENTER_LAT))

# file name: (dataset id on data.cityofnewyork.us, geometry column, other columns)
LAYERS = {
    "buildings": ("5zhs-2jue", "the_geom", "bin,height_roof,ground_elevation,construction_year,feature_code"),
    "roadbed": ("i36f-5ih7", "the_geom", "feat_code,sub_code"),
    "sidewalk": ("52n9-sdep", "the_geom", "feat_code,sub_code"),
    "park": ("y6ja-fw4f", "the_geom", "feat_code,sub_code,park_name,landuse"),
    "streets": ("inkn-q76z", "the_geom", "full_street_name,streetwidth,rw_type,trafdir,posted_speed,number_travel_lanes"),
    "trees": ("hn5i-inap", "location", "dbh,genusspecies,tpstructure,tpcondition"),
}


def square(half_size: float) -> str:
    """The map's outline, in the text format the city's site expects (longitude first)."""
    dx = half_size / METERS_PER_DEGREE_LON
    dy = half_size / METERS_PER_DEGREE_LAT
    corners = [(-dx, -dy), (dx, -dy), (dx, dy), (-dx, dy), (-dx, -dy)]
    points = ", ".join(f"{CENTER_LON + x:.6f} {CENTER_LAT + y:.6f}" for x, y in corners)
    return f"POLYGON(({points}))"


def main() -> None:
    folder = Path(__file__).parent / "source"
    folder.mkdir(exist_ok=True)
    for name, (dataset, geometry, columns) in LAYERS.items():
        reach = HALF_SIZE + (BACKDROP if name == "buildings" else 0)
        query = urllib.parse.urlencode({
            "$select": f"{geometry},{columns}",
            "$where": f"intersects({geometry}, '{square(reach)}')",
            "$limit": 50_000,
        })
        url = f"https://data.cityofnewyork.us/resource/{dataset}.geojson?{query}"
        with urllib.request.urlopen(url, timeout=60) as response:
            data = json.load(response)
        (folder / f"{name}.geojson").write_text(json.dumps(data))
        print(f"{name}: {len(data['features'])} shapes")


if __name__ == "__main__":
    main()
