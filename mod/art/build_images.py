"""Converts the SVG files of this folder to the .iwi images in mod/raw/images.

Only the transparency of the SVG counts: the image is always white, so that the
HUD can tint it (setRGB in LUI, hudelem.color in GSC) and no dark edge shows. The
SVGs are gray just to be visible in a browser. The ones in COLORED keep their colors:
they are for places that cannot tint them. The size is the SVG's width and
height, in multiples of 4 (DXT5).

Building the mod does not need this: the .iwi files are in the repository.
Needs Pillow and resvg-py (pip install pillow resvg-py) and OpenAssetTools in
tools/oat/bin (see README.md).
Usage: python build_images.py [name ...]   (no names = all)
"""
import io
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

import resvg_py
from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "raw" / "images"
CONVERTER = HERE.parents[1] / "tools" / "oat" / "bin" / "ImageConverter.exe"
COLORED = {"br_deploy_pin", "br_deploy_cursor"}
SCALE = 4   # drawn this much larger and averaged, for smooth edges


def draw(svg):
    png = resvg_py.svg_to_bytes(svg_path=str(svg), zoom=SCALE)
    return Image.open(io.BytesIO(bytes(png))).convert("RGBA").reduce(SCALE)


def white_dds(alpha):
    """A white DXT5 .dds with this transparency (Pillow's own encoder leaves bands in soft edges)."""
    width, height = alpha.size
    pixels = alpha.load()
    data = bytearray()
    for y in range(0, height, 4):
        for x in range(0, width, 4):
            block = [pixels[x + i % 4, y + i // 4] for i in range(16)]
            high, low = max(block), min(block)
            steps = [high, low] + [((7 - i) * high + i * low) // 7 for i in range(1, 7)]
            bits = 0
            for i, value in enumerate(block):
                bits |= min(range(8), key=lambda k: abs(steps[k] - value)) << (3 * i)
            data += struct.pack("<BB6sHHI", high, low, bits.to_bytes(6, "little"), 0xFFFF, 0xFFFF, 0)
    header = struct.pack("<4s7I44x", b"DDS ", 124, 0x81007, height, width, len(data), 0, 1)
    header += struct.pack("<II4s5I", 32, 0x4, b"DXT5", 0, 0, 0, 0, 0)
    header += struct.pack("<5I", 0x1000, 0, 0, 0, 0)
    return header + data


names = sys.argv[1:] or sorted(svg.stem for svg in HERE.glob("*.svg"))
with tempfile.TemporaryDirectory() as folder:
    for name in names:
        dds = Path(folder) / (name + ".dds")
        image = draw(HERE / (name + ".svg"))
        if name in COLORED:
            image.save(dds, pixel_format="DXT5")
        else:
            dds.write_bytes(white_dds(image.getchannel("A")))
        subprocess.run([str(CONVERTER), "--t6", str(dds)], check=True, stdout=subprocess.DEVNULL)
        (OUT / (name + ".iwi")).write_bytes(dds.with_suffix(".iwi").read_bytes())
        print(name)
