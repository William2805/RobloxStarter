"""Assemble GIFs with exact frame intervals, contact sheets, and delivery ZIP."""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import json, zipfile

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "animations"
clips = json.loads((OUT / "clips.json").read_text(encoding="utf-8"))["clips"]
font = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 18)
samples = {
    "Idle": [1, 31, 61, 91],
    "Rise": [1, 49, 74, 121],
    "CombatIdle": [1, 31, 61, 91],
    "Walk": [1, 22, 43, 64],
    "Attack1": [1, 19, 27, 55],
    "Attack2": [1, 19, 27, 55],
    "Attack3": [1, 22, 31, 61],
    "Attack4": [1, 58, 65, 79],
    "bean": [24, 103, 112, 142],
    "Death": [45, 82, 117, 181],
}
sheet = Image.new("RGB", (1280, len(clips) * 350), (20, 23, 30))
draw = ImageDraw.Draw(sheet)
allframes = {}
alldurations = {}
for row, (name, c) in enumerate(clips.items()):
    paths = sorted((OUT / "preview_frames").glob(name + "_*.png"))
    frames = [Image.open(p).convert("RGB") for p in paths]
    numbers = [int(p.stem.rsplit("_", 1)[1]) for p in paths]
    assert numbers[0] == 1 and numbers[-1] == c["frames"][1]
    durations = [
        max(10, round((b - a) / 30 * 1000 / 10) * 10) for a, b in zip(numbers, numbers[1:])
    ]
    durations.append(100)
    # GIF delay granularity is 10 ms. Preview end holds do not affect source clips.
    if name == "Death":
        durations[-1] = 1000
    allframes[name] = frames
    alldurations[name] = durations
    used = frames[:-1] if c["looped"] else frames
    ds = durations[:-1] if c["looped"] else durations
    used[0].save(
        OUT / (name + ".gif"),
        save_all=True,
        append_images=used[1:],
        duration=ds,
        loop=0,
        optimize=True,
    )
    for col, f in enumerate(samples[name]):
        image = (
            Image.open(OUT / "preview_frames" / f"{name}_{f:03d}.png")
            .convert("RGB")
            .resize((320, 320))
        )
        sheet.paste(image, (col * 320, row * 350 + 30))
        draw.text(
            (col * 320 + 8, row * 350 + 6),
            f"{name} / {(f-1)/30:.2f}s",
            fill=(232, 226, 243),
            font=font,
        )
sheet.save(OUT / "Animation_Poses.png")
for label, names in [
    ("Combo", ["Attack1", "Attack2", "Attack3", "Attack4"]),
    ("Awakening", ["Idle", "Rise", "CombatIdle"]),
]:
    frames = []
    ds = []
    for name in names:
        frames += allframes[name][:-1]
        ds += alldurations[name][:-1]
    frames.append(allframes[names[-1]][-1])
    ds.append(500)
    frames[0].save(
        OUT / (label + ".gif"),
        save_all=True,
        append_images=frames[1:],
        duration=ds,
        loop=0,
        optimize=True,
    )
files = (
    list(ROOT.glob("*.py"))
    + list(ROOT.glob("*.png"))
    + [ROOT / "CrystalElemental.blend", ROOT / "README.md"]
)
files += (
    list(OUT.glob("*.fbx"))
    + list(OUT.glob("*.gif"))
    + list(OUT.glob("*.json"))
    + [
        OUT / "CrystalElemental_Animated.blend",
        OUT / "Animation_Poses.png",
        OUT / "Revision_Profile.png",
    ]
)
with zipfile.ZipFile(ROOT / "CrystalElemental_Package.zip", "w", zipfile.ZIP_DEFLATED) as z:
    for path in files:
        if path.exists():
            z.write(path, path.relative_to(ROOT))
with zipfile.ZipFile(ROOT / "CrystalElemental_Package.zip") as z:
    assert z.testzip() is None
print("PACKAGED", len(files), "files; ZIP integrity verified")
