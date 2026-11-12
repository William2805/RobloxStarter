"""Assemble lightweight animation review GIFs, contact sheet and delivery ZIP."""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import zipfile

ROOT = Path(__file__).resolve().parent
NAMES = ["Idle", "Walk", "Attack1", "Attack2", "Attack3", "Death"]
font = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 18)
samples = {
    "Idle": [1, 31, 61, 91],
    "Walk": [1, 19, 37, 55],
    "Attack1": [1, 28, 34, 61],
    "Attack2": [1, 25, 34, 61],
    "Attack3": [1, 37, 49, 91],
    "Death": [1, 28, 52, 106],
}
sheet = Image.new("RGB", (1280, 6 * 350), (24, 28, 33))
draw = ImageDraw.Draw(sheet)
allframes = {}
for row, name in enumerate(NAMES):
    paths = sorted((ROOT / "preview_frames").glob(name + "_*.png"))
    frames = [Image.open(p).convert("RGB") for p in paths]
    allframes[name] = frames
    gif_frames = frames[:-1] if name in ("Idle", "Walk") else frames
    duration = [100] * len(gif_frames)
    if name == "Death":
        duration[-1] = 900
    gif_frames[0].save(
        ROOT / (name + ".gif"),
        save_all=True,
        append_images=gif_frames[1:],
        duration=duration,
        loop=0,
        optimize=True,
    )
    for col, f in enumerate(samples[name]):
        path = ROOT / "preview_frames" / f"{name}_{f:03d}.png"
        im = Image.open(path).convert("RGB").resize((320, 320))
        sheet.paste(im, (col * 320, row * 350 + 30))
        draw.text(
            (col * 320 + 8, row * 350 + 5), f"{name} / frame {f}", font=font, fill=(230, 235, 242)
        )
sheet.save(ROOT / "Animation_Poses.png")
combo = []
for name in ["Attack1", "Attack2", "Attack3"]:
    combo.extend(allframes[name][:-1])
combo.append(allframes["Attack3"][-1])
combo[0].save(
    ROOT / "Combo.gif",
    save_all=True,
    append_images=combo[1:],
    duration=[100] * (len(combo) - 1) + [500],
    loop=0,
    optimize=True,
)
files = [
    ROOT / "CaveGuardian_Animated.blend",
    ROOT / "README.md",
    ROOT / "rig_validation.json",
    ROOT / "export_validation.json",
    ROOT / "Animation_Poses.png",
    ROOT / "clips.json",
    ROOT / "session_adjustments.json",
]
files += (
    list(ROOT.glob("CaveGuardian_*.fbx"))
    + list(ROOT.glob("*.gif"))
    + list(ROOT.glob("*_Mobile.png"))
)
with zipfile.ZipFile(ROOT / "CaveGuardian_Animations.zip", "w", zipfile.ZIP_DEFLATED) as z:
    for p in files:
        if p.exists():
            z.write(p, p.name)
print("Animation previews and package created.")
