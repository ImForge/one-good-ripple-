# How the map is made

The game only needs `city.json`, which is already here. You only need the steps
below to change the map, for example to move it or make it bigger.

| File | What it is |
| --- | --- |
| `download_map.py` | Step 1: downloads the map layers into `source/` |
| `build_city.py` | Step 2: turns them into `city.json` |
| `source/` | The city's data, exactly as downloaded |
| `city.json` | What the game reads |

```
python download_map.py
pip install shapely
python build_city.py
```

To make the map bigger, change `HALF_SIZE` in `download_map.py`. Buildings that were already
there keep their order, because `build_city.py` looks at the last `city.json` first.

To move the map, change `CENTER_LAT` and `CENTER_LON` in `download_map.py`. The Arch
and the fountain are found by rules written for Washington Square, so another place
needs changes in `build_city.py` too.

## Where the data comes from

Everything comes from [NYC Open Data](https://data.cityofnewyork.us):

| Layer | Dataset |
| --- | --- |
| Buildings and heights | [BUILDING](https://data.cityofnewyork.us/d/5zhs-2jue) |
| Roads | [Planimetric Database: Roadbed](https://data.cityofnewyork.us/d/i36f-5ih7) |
| Sidewalks and park paths | [Planimetric Database: Sidewalk](https://data.cityofnewyork.us/d/52n9-sdep) |
| Parks | [Planimetric Database: Open Space (Parks)](https://data.cityofnewyork.us/d/y6ja-fw4f) |
| Street names | [Centerline](https://data.cityofnewyork.us/d/inkn-q76z) |
| Trees | [Forestry Tree Points](https://data.cityofnewyork.us/d/hn5i-inap) |

Read the city's terms of use before releasing the game to the public.

## What is real and what is invented

- **Real:** the position, outline and height of every building, the roads,
  sidewalks and park paths, the street names, and where each tree stands and how
  thick its trunk is.
- **Invented:** wall colors, windows, doors, shops and their names, everything
  inside the buildings, house numbers, water towers, tree shapes, street lamps,
  hydrants, benches, crosswalks, parked cars and the exact corner each street sign
  stands on. Nobody's real home is shown.
- **Added by us:** the gas stations and courts stand on lots that are empty in the real
  data. The list is `PLACES` in `build_city.py`. Famous things are in `LANDMARKS`.
- **Simplified:** buildings past the edge of the map are plain boxes. The ground is flat. The real streets rise and fall by a few
  meters.
