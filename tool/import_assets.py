#!/usr/bin/env python3
"""Copy the finished art and audio from the project's asset folder into the app.

Usage: python3 tool/import_assets.py /path/to/project-files/assets

* Sprite sheets are scaled by SPRITE_SCALE and re-packed into grids no wider
  than MAX_W so they fit the texture limit of older phones.
* Every animation is described in one file, assets/images/anim.json:
    {name: {image, frameW, frameH, baseline, loop, frames: [{x, y, w, h, ms}]}}
* Audio: .m4a for in-app playback (iOS and Android), .caf alarm tones for
  AlarmKit, re-encoded as IMA4 to keep the bundle small.
"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

SPRITE_SCALE = 0.5
MAX_W = 4096

src = Path(sys.argv[1])
root = Path(__file__).resolve().parent.parent
img_out = root / "assets" / "images"
audio_out = root / "assets" / "audio"


def frames_of(meta_path: Path):
    """Yield (name, sheet_path, frame_w, frame_h, baseline, loop, frames)."""
    d = json.loads(meta_path.read_text())
    folder = meta_path.parent
    if "animations" in d:  # jumps: several animations in one file
        m = d["meta"]
        for name, a in d["animations"].items():
            yield (name, folder / a["image"], m["frameSize"]["w"], m["frameSize"]["h"],
                   m.get("baselineFromBottom", 0), False, a["frames"])
        return
    if isinstance(d.get("frames"), dict):  # walk: TexturePacker-style hash
        m = d["meta"]
        fs = m["frameSize"]
        frames = [dict(v["frame"], duration=v["duration"]) for _, v in sorted(d["frames"].items())]
        yield ("walk", folder / m["image"], fs, fs, m.get("baselineFromBottom", 0), True, frames)
        return
    fs = d["frameSize"]
    fw, fh = (fs, fs) if isinstance(fs, int) else (fs["w"], fs["h"])
    name = meta_path.stem.replace("bichon_", "")
    yield (name, folder / d["image"], fw, fh, d.get("baselineFromBottom", 0), bool(d.get("loop", False)), d["frames"])


def pack(name, sheet_path, fw, fh, baseline, loop, frames, scale):
    sheet = Image.open(sheet_path).convert("RGBA")
    w, h = round(fw * scale), round(fh * scale)
    cols = max(1, min(len(frames), MAX_W // w))
    rows = (len(frames) + cols - 1) // cols
    out = Image.new("RGBA", (cols * w, rows * h))
    out_frames = []
    for i, f in enumerate(frames):
        cell = sheet.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
        if scale != 1:
            cell = cell.resize((w, h), Image.LANCZOS)
        x, y = (i % cols) * w, (i // cols) * h
        out.paste(cell, (x, y))
        out_frames.append({"x": x, "y": y, "w": w, "h": h, "ms": f["duration"]})
    rel = f"anim/{name}.png"
    (img_out / "anim").mkdir(parents=True, exist_ok=True)
    out.save(img_out / rel)
    return {"image": rel, "frameW": w, "frameH": h, "baseline": round(baseline * scale),
            "loop": loop, "frames": out_frames}


def main():
    atlas = {}
    for meta in sorted((src / "dog").glob("*/*.json")):
        for name, sheet, fw, fh, base, loop, frames in frames_of(meta):
            atlas[name] = pack(name, sheet, fw, fh, base, loop, frames, SPRITE_SCALE)
    for meta in sorted((src / "effects").glob("*.json")):
        for name, sheet, fw, fh, base, loop, frames in frames_of(meta):
            atlas[name] = pack(name, sheet, fw, fh, base, loop, frames, 1.0)
    (img_out / "anim.json").write_text(json.dumps(atlas, indent=1))

    copies = {
        "backgrounds": ["E1_sky.png", "E2_mountain.png", "E3_far_hills_tile.png",
                        "E4_mid_trees_tile.png", "E5_ground_tile.png", "E6_foreground_tile.png"],
        "props": ["finish_lantern.png", "marker_post.png", "puddle_small.png",
                  "puddle_medium.png", "puddle_large.png"],
    }
    for folder, names in copies.items():
        (img_out / folder).mkdir(parents=True, exist_ok=True)
        for n in names:
            shutil.copy(src / folder / n, img_out / folder / n)
    # Endless-walk obstacles and the dog's still poses, already at game size.
    (img_out / "obstacles").mkdir(parents=True, exist_ok=True)
    for p in (src / "obstacles").glob("*.png"):
        shutil.copy(p, img_out / "obstacles" / p.name)
    for sub in ("components", "icons"):
        (img_out / "ui" / sub).mkdir(parents=True, exist_ok=True)
        for p in (src / "ui" / sub).glob("*.png"):
            shutil.copy(p, img_out / "ui" / sub / p.name)
    (root / "assets" / "fonts").mkdir(parents=True, exist_ok=True)
    for n in ("Nunito-Variable.ttf", "OFL.txt"):
        shutil.copy(src / "ui" / "fonts" / n, root / "assets" / "fonts" / n)

    for sub in ("sfx", "music", "alarms"):
        (audio_out / sub).mkdir(parents=True, exist_ok=True)
        for p in (src / "audio" / sub).glob("*.m4a"):
            shutil.copy(p, audio_out / sub / p.name)
    for p in (src / "audio" / "alarms").glob("*.caf"):
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(p),
                        "-c:a", "adpcm_ima_qt", str(audio_out / "alarms" / p.name)], check=True)


if __name__ == "__main__":
    main()
