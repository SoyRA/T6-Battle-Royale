"""Makes the models of the red wall at the edge of the zone: br_zone_wall_0 to _24, in mod/raw.

A script cannot change the size of a model, so the wall is part of a very tall funnel, almost
upright: raising it makes the circle at the height of the players smaller. Each model covers
180 units of radius and the next one takes over (br_wallshrink in br_storm.gsc). They are too
big for the repository and quick to make, so build_mod.ps1 makes them on every build. The
material and the image come from mod/art/build_models.py.

Usage: python -I make_wall.py [folder raw]
"""
import base64
import json
import math
import struct
import sys
from pathlib import Path

RAW = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / "mod" / "raw"
NAME = "br_zone_wall"
# The first four are also in br_storm.gsc (br_wallindex, br_wallpos)
COUNT = 25          # models: up to 4500 units of radius
STEP = 180          # units of radius that each one covers...
RISE = 9000         # ...while it goes up this much
LOW = 300           # how far under its origin the ground is when it starts
DEEP = 1500         # wall under the ground, for the lower parts of the maps
FADE, TOP = 12000, 40000    # solid up to here, gone here
SIDES = 96


def heights(low):
    """Rows of vertices. The game works out the fog only at the vertices: with rows far apart, the
    wall would get darker and lighter as it goes up. So, one every 250 units in all the heights that can
    be next to a player, and fewer above."""
    rows = [*range(-LOW - RISE - 1250, 2250, 250), *range(3000, FADE + 1, 1000), *range(FADE + 4000, TOP + 1, 4000)]
    return [low] + [z for z in rows if z > low + 10]


def model(j):
    """As glTF, which is Y up: the game's (x, y, z) is (x, z, -y) there"""
    slope = STEP / RISE
    # Closed at the bottom before the radius gets to 0
    rows = heights(max(-LOW - RISE - DEEP, (2 - (j + 1) * STEP) / slope - LOW))
    pos, vertices, idx = [], b"", []
    for z in rows:
        radius = (j + 1) * STEP + slope * (z + LOW)
        v = min(1, (TOP - z) / (TOP - FADE))        # 0 is the clear end of the image
        for i in range(SIDES + 1):
            a = math.tau * (i % SIDES) / SIDES
            p = (radius * math.cos(a), z, -radius * math.sin(a))
            pos.append(p)
            vertices += struct.pack("<8f", *p, -math.cos(a), 0, math.sin(a), .5, v)
    for row in range(len(rows) - 1):
        for i in range(SIDES):
            a = row * (SIDES + 1) + i
            b = a + SIDES + 1
            idx += [a, a + 1, b, a + 1, b + 1, b]
    indices = struct.pack(f"<{len(idx)}H", *idx)
    n = len(pos)
    return dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name="surf0", mesh=0)],
        materials=[dict(name="mc/" + NAME, doubleSided=True)],
        meshes=[dict(primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2), indices=3, material=0, mode=4)])],
        accessors=[dict(bufferView=0, byteOffset=0, componentType=5126, count=n, type="VEC3", min=[min(p[k] for p in pos) for k in range(3)], max=[max(p[k] for p in pos) for k in range(3)]),
            dict(bufferView=0, byteOffset=12, componentType=5126, count=n, type="VEC3"), dict(bufferView=0, byteOffset=24, componentType=5126, count=n, type="VEC2"),
            dict(bufferView=1, byteOffset=0, componentType=5123, count=len(idx), type="SCALAR")],
        bufferViews=[dict(buffer=0, byteLength=len(vertices), byteOffset=0, byteStride=32, target=34962), dict(buffer=0, byteLength=len(indices), byteOffset=len(vertices), target=34963)],
        buffers=[dict(byteLength=len(vertices + indices), uri="data:application/octet-stream;base64," + base64.b64encode(vertices + indices).decode())])


for folder in ("model_export", "xmodel"):
    (RAW / folder).mkdir(parents=True, exist_ok=True)
for j in range(COUNT):
    file = f"model_export/{NAME}_{j}.gltf"
    (RAW / file).write_text(json.dumps(model(j)), encoding="utf-8")
    (RAW / "xmodel" / f"{NAME}_{j}.json").write_text(json.dumps({"$schema": "http://openassettools.dev/schema/xmodel.v1.json", "_game": "t6", "_type": "xmodel", "_version": 2, "flags": 0,
        "lightingOriginOffset": dict(x=0.0, y=0.0, z=0.5), "lightingOriginRange": 0.5, "lods": [dict(distance=100000.0, file=file)], "type": "rigid"}, indent=1), encoding="utf-8")
print(COUNT, "models of the wall")
