"""Cuts the long recordings in tools/sounds/raw into the short sounds the game plays.

    pip install imageio-ffmpeg
    python tools/sounds/build_sounds.py

Reads   voices.json (what each person says, and when) and effects.json
Writes  assets/sounds/*.ogg, assets/sounds/voices/*.ogg and assets/sounds/voices/lines.json

The recordings were made with ElevenLabs. raw/ is not needed to play the game,
only to cut the sounds again.
"""

import json
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).parent
RAW = HERE / "raw"
OUT = HERE.parent.parent / "assets" / "sounds"

try:
    import imageio_ffmpeg
    FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
except ImportError:
    FFMPEG = "ffmpeg"

FADE = 1.0  # Seconds over which the end of a loop melts into its start.


def run(*args):
    done = subprocess.run([FFMPEG, "-hide_banner", "-nostdin", *map(str, args)], capture_output=True, text=True)
    if done.returncode:
        raise SystemExit(done.stderr[-800:])
    return done.stderr


def loudest(path, start=0.0, length=None):
    """The highest peak in decibels, where 0 is the loudest a file can be."""
    part = ["-ss", start] + (["-t", length] if length else [])
    log = run(*part, "-i", path, "-af", "volumedetect", "-f", "null", "-")
    return float(re.search(r"max_volume: (\S+) dB", log)[1])


def cut(raw, start, length, gain, target):
    fade = min(0.08, length / 4)
    shape = f"volume={gain:.2f}dB,afade=t=in:d=0.005,afade=t=out:st={length - fade:.3f}:d={fade:.3f}"
    run("-y", "-ss", f"{start:.3f}", "-t", f"{length:.3f}", "-i", raw, "-af", shape, "-ac", 1, "-ar", 44100,
        "-c:a", "libvorbis", "-q:a", 4, target)


def make_loop(name, spec):
    raw = RAW / f"{spec['raw']}.mp3"
    gain = spec["peak"] - loudest(raw)
    if spec.get("ready"):  # Music that already joins up on the beat.
        run("-y", "-i", raw, "-af", f"volume={gain:.2f}dB", "-ac", spec["channels"], "-ar", 44100,
            "-c:a", "libvorbis", "-q:a", 4, OUT / f"{name}.ogg")
        return
    first, fade = spec.get("from", 0.0), spec.get("fade", FADE)
    # Start a little in, play to the end, then fade into that first bit.
    # The last moment then runs straight into the first one, so you can't hear the join.
    hours, minutes, seconds = re.search(r"time=(\d+):(\d+):([\d.]+)\s", run("-i", raw, "-f", "null", "-").split("size=")[-1]).groups()
    end = int(hours) * 3600 + int(minutes) * 60 + float(seconds) - 0.05
    part = "asetpts=PTS-STARTPTS"
    graph = (f"[0:a]volume={gain:.2f}dB,asplit=3[a][b][c];"
             f"[a]atrim={first + fade}:{end - fade},{part}[main];"
             f"[b]atrim={end - fade}:{end},{part},afade=t=out:d={fade}:curve=qsin[tail];"
             f"[c]atrim={first}:{first + fade},{part},afade=t=in:d={fade}:curve=qsin[head];"
             f"[tail][head]amix=normalize=0[join];[main][join]concat=v=0:a=1")
    run("-y", "-i", raw, "-filter_complex", graph, "-ac", spec["channels"], "-ar", 44100,
        "-c:a", "libvorbis", "-q:a", 4, OUT / f"{name}.ogg")


def make_cuts(name, spec):
    raw = RAW / f"{spec['raw']}.mp3"
    for number, start in enumerate(spec["at"], 1):
        gain = -3.0 - loudest(raw, start, spec["length"])
        cut(raw, start, spec["length"], gain, OUT / f"{name}_{number}.ogg")


def make_voice(name, voice):
    raw = RAW / f"{name}.mp3"
    # One gain for the whole recording, so a shout stays louder than a hello.
    gain = -2.0 - loudest(raw)
    for number, line in enumerate(voice["lines"], 1):
        start = max(line["from"] - 0.04, 0.0)
        cut(raw, start, line["to"] + 0.12 - start, gain, OUT / "voices" / f"{name}_{number:02d}.ogg")


def main():
    (OUT / "voices").mkdir(parents=True, exist_ok=True)
    effects = json.loads((HERE / "effects.json").read_text(encoding="utf-8"))
    voices = json.loads((HERE / "voices.json").read_text(encoding="utf-8"))
    with ThreadPoolExecutor(8) as pool:
        jobs = [pool.submit(make_loop, *item) for item in effects["loops"].items()]
        jobs += [pool.submit(make_cuts, *item) for item in effects["cuts"].items()]
        jobs += [pool.submit(make_voice, *item) for item in voices.items()]
        for job in jobs:
            job.result()

    # The game only needs to know which words belong to which file.
    lines = {name: {kind + "s": [{"file": f"{name}_{number:02d}", "text": line["text"]}
                                 for number, line in enumerate(voice["lines"], 1) if line["kind"] == kind]
                    for kind in ("greeting", "complaint")}
             for name, voice in voices.items() if not name.endswith("_acts")}
    # Lines for one special moment are found by their own name instead.
    lines["acts"] = {line["id"]: {"file": f"{name}_{number:02d}", "text": line["text"]}
                     for name, voice in voices.items()
                     for number, line in enumerate(voice["lines"], 1) if "id" in line}
    (OUT / "voices" / "lines.json").write_text(json.dumps(lines, indent="\t") + "\n", encoding="utf-8")
    print(len(list(OUT.rglob("*.ogg"))), "sounds")


if __name__ == "__main__":
    main()
