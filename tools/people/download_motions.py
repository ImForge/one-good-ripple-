"""Downloads the recordings that build_motions.gd uses into a folder.

    python3 tools/people/download_motions.py .motions

From the Carnegie Mellon Motion Capture Database, which is free for any use. The data
used in this project was obtained from mocap.cs.cmu.edu. The database was created
with funding from NSF EIA-0196217.
"""
import pathlib
import re
import sys
import urllib.request

SOURCE = "https://raw.githubusercontent.com/una-dinosauria/cmu-mocap/master/data/%03d/%s.bvh"
folder = pathlib.Path(sys.argv[1])
folder.mkdir(exist_ok=True)
(folder / ".gdignore").touch()  # Godot should not look in here.
script = pathlib.Path(__file__).with_name("build_motions.gd").read_text()
for name in sorted(set(re.findall(r'\["(\d+_\d+)"', script))):
    file = folder / f"{name}.bvh"
    if not file.exists():
        print(name)
        urllib.request.urlretrieve(SOURCE % (int(name.split("_")[0]), name), file)
