#!/usr/bin/env python3
"""Pad a captured Mac window PNG to the App Store size 1280x800.

The GitHub-hosted macOS runner's screen is shorter than 800 points, so the real window
comes out about 1280x684. Keep the window at the top and extend it downward by repeating
its last row, so the sidebar and page colors continue instead of showing a blank strip.
"""
import sys
from pathlib import Path

from PIL import Image

TARGET = (1280, 800)


def pad(path: Path) -> None:
    image = Image.open(path).convert("RGB")
    if image.size == TARGET:
        print(f"{path.name}: already 1280x800")
        return
    if image.size == (2560, 1600):
        image.resize(TARGET, Image.Resampling.LANCZOS).save(path, "PNG")
        print(f"{path.name}: halved 2560x1600 -> 1280x800")
        return
    width, height = image.size
    if width != TARGET[0] or height > TARGET[1]:
        raise SystemExit(f"{path.name}: unexpected size {width}x{height}")
    canvas = Image.new("RGB", TARGET)
    canvas.paste(image, (0, 0))
    extra = TARGET[1] - height
    last_row = image.crop((0, height - 1, width, height)).resize((width, extra), Image.Resampling.NEAREST)
    canvas.paste(last_row, (0, height))
    canvas.save(path, "PNG")
    print(f"{path.name}: padded {width}x{height} -> 1280x800")


if __name__ == "__main__":
    for arg in sys.argv[1:]:
        pad(Path(arg))
