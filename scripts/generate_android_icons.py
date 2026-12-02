#!/usr/bin/env python3
"""Generate Android launcher PNGs from the project's web app icon.

Run from the repository root:
    python scripts/generate_android_icons.py
Requires Pillow: python -m pip install Pillow
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "web" / "icons" / "Icon-512.png"
ANDROID_RES = ROOT / "android" / "app" / "src" / "main" / "res"

DENSITIES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}


def main() -> None:
    if not SOURCE.is_file():
        raise FileNotFoundError(f"Android icon source not found: {SOURCE}")

    with Image.open(SOURCE) as source:
        if source.width != source.height:
            raise ValueError(
                f"Expected a square app icon, got {source.width}x{source.height}"
            )
        icon = source.convert("RGBA")

    for folder, size in DENSITIES.items():
        output_dir = ANDROID_RES / folder
        output_dir.mkdir(parents=True, exist_ok=True)
        output_path = output_dir / "ic_launcher.png"
        resized = icon.resize((size, size), Image.Resampling.LANCZOS)
        resized.save(output_path, format="PNG", optimize=True)
        print(f"Generated {output_path.relative_to(ROOT)} ({size}x{size})")


if __name__ == "__main__":
    main()
