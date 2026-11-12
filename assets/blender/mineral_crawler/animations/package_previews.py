"""Assemble Blender-rendered animation frames for easy review."""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import zipfile

ROOT = Path(__file__).resolve().parent
names = ["Idle", "Walk", "Attack", "Death"]
font = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 20)
samples = {"Idle": [1, 23, 67], "Walk": [1, 9, 19], "Attack": [1, 15, 21], "Death": [1, 31, 67]}
sheet = Image.new("RGB", (960, 1408), (26, 29, 34))
draw = ImageDraw.Draw(sheet)
for row, name in enumerate(names):
    paths = sorted((ROOT / "preview_frames").glob(name + "_*.png"))
    if name in ("Idle", "Walk"):
        paths = paths[:-1]  # omit duplicated loop endpoint
    frames = [Image.open(p).convert("RGB") for p in paths]
    duration = [67] * len(frames)
    if name in ("Attack", "Death"):
        duration[-1] = 800
    frames[0].save(
        ROOT / (name + ".gif"),
        save_all=True,
        append_images=frames[1:],
        duration=duration,
        loop=0,
        optimize=True,
    )
    for col, f in enumerate(samples[name]):
        img = (
            Image.open(ROOT / "preview_frames" / f"{name}_{f:03d}.png")
            .convert("RGB")
            .resize((320, 320))
        )
        sheet.paste(img, (col * 320, row * 352 + 32))
        draw.text(
            (col * 320 + 12, row * 352 + 5),
            f"{name}  /  frame {f}",
            font=font,
            fill=(225, 232, 240),
        )
sheet.save(ROOT / "Animation_Poses.png")
files = [
    ROOT / "MineralCrawler_Animated.blend",
    ROOT / "README.md",
    ROOT / "rig_validation.json",
    ROOT / "export_validation.json",
    ROOT / "Animation_Poses.png",
]
files += list(ROOT.glob("MineralCrawler_*.fbx")) + list(ROOT.glob("*.gif"))
with zipfile.ZipFile(ROOT / "MineralCrawler_Animations.zip", "w", zipfile.ZIP_DEFLATED) as z:
    for p in files:
        z.write(p, p.name)
    for name in ("MineralCrawler_Color.png", "MineralCrawler_Roughness.png"):
        z.write(ROOT.parent / name, name)
print("Packaged animations, FBX files, textures, previews and validation reports.")
