"""Builds the 3D models of the mod from scratch: armor plate and medical case. Also the material
and the image of the red wall of the zone, whose models come from tools/make_wall.py.

Geometry and textures come from this file; nothing is taken from the game. Writes to
mod/raw: model_export/<name>_lod<n>.gltf, xmodel/<name>.json, materials/mc/<name>.json
and images/<name>_<c|n|s>.iwi (color, normal, specular with the gloss in the alpha).

Building the mod does not need this: its results are in the repository. Needs Windows
(Bahnschrift font), Pillow and OpenAssetTools in tools/oat/bin (see README.md).
Usage: python build_models.py

Units are the game's (1 = 1 inch). Outlines are in x, z and the thickness in y; the front
looks at -y.
"""
import base64
import json
import math
import random
import struct
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

RAW = Path(__file__).resolve().parents[1] / "raw"
CONVERTER = Path(__file__).resolve().parents[2] / "tools" / "oat" / "bin" / "ImageConverter.exe"
S = 2               # textures are drawn this much larger and averaged
SIZE = 512          # of the images in the mod
LODS = (300, 800, 2500)     # up to which distance each level of detail shows
DETAIL = 0          # level being built: 0 is the finest


def font(name, size):
    return ImageFont.truetype("C:/Windows/Fonts/" + name, int(size * S))


# ---------- geometry ----------
class Mesh:
    def __init__(s): s.v = []; s.i = []
    def vert(s, p, n, t, uv, sg=1): s.v.append((*p, *n, *t, sg, *uv)); return len(s.v) - 1
def rounded(pts, r, seg=4):
    seg = max(1, seg - 1 - DETAIL)
    out = []; n = len(pts)
    for k in range(n):
        a, b, c = pts[k - 1], pts[k], pts[(k + 1) % n]; rr = r[k] if isinstance(r, (list, tuple)) else r
        u = (a[0] - b[0], a[1] - b[1]); v = (c[0] - b[0], c[1] - b[1]); lu = math.hypot(*u); lv = math.hypot(*v)
        rr = min(rr, lu * .45, lv * .45); p0 = (b[0] + u[0] / lu * rr, b[1] + u[1] / lu * rr); p1 = (b[0] + v[0] / lv * rr, b[1] + v[1] / lv * rr)
        for q in range(seg + 1):
            t = q / seg; out.append(tuple((1 - t) ** 2 * p0[j] + 2 * t * (1 - t) * b[j] + t * t * p1[j] for j in (0, 1)))
    return out
box = lambda x0, z0, x1, z1: [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]     # counter-clockwise seen from the front
def norms(o):
    r = []
    for k in range(len(o)):
        a, c = o[k - 1], o[(k + 1) % len(o)]; d = (c[0] - a[0], c[1] - a[1]); l = math.hypot(*d) or 1; r.append((d[1] / l, -d[0] / l))
    return r
def slab(m, o, y0, y1, bev, front, back, side, bend=lambda x, z: 0, bseg=3, grid=1):
    """Bevelled slab. front/back/side: (u0,v0,u1,v1, x0,z0,x1,z1) texture rectangle and the area that it covers."""
    bseg = max(1, bseg - DETAIL); grid = max(3, grid // (1 + DETAIL)) if grid > 1 else 1
    ns = norms(o); n = len(o); cx = sum(p[0] for p in o) / n; cz = sum(p[1] for p in o) / n
    def uv(R, x, z, flip=0):
        fx = (x - R[4]) / (R[6] - R[4]); fx = 1 - fx if flip else fx
        return R[0] + (R[2] - R[0]) * fx, R[3] - (R[3] - R[1]) * (z - R[5]) / (R[7] - R[5])
    sl = lambda x: (bend(x + .01, 0) - bend(x - .01, 0)) / .02
    def nb(nx, ny, nz, x):           # normal after y += bend(x)
        nx -= sl(x) * ny; l = math.sqrt(nx * nx + ny * ny + nz * nz); return nx / l, ny / l, nz / l
    for sgn, y, R in ((-1, y0, front), (1, y1, back)):
        rings = []
        for q in range(bseg + 1):
            a = q / bseg * math.pi / 2; ins = bev * (1 - math.sin(a)); yy = y - sgn * bev * (1 - math.cos(a)); ring = []
            for (x, z), (nx, nz) in zip(o, ns):
                X, Z = x - nx * ins, z - nz * ins
                ring.append(m.vert((X, yy + bend(X, Z), Z), nb(nx * math.sin(a), sgn * math.cos(a), nz * math.sin(a), X), (-sgn, 0, 0), uv(R, X, Z, sgn > 0), 1))
            rings.append(ring)
        # flat face: rows cut across x, so that a bent face stays smooth
        inner = rings[0]
        if grid == 1:
            c = m.vert((cx, y + bend(cx, cz), cz), nb(0, sgn, 0, cx), (-sgn, 0, 0), uv(R, cx, cz, sgn > 0))
            for k in range(n):
                a, b = inner[k], inner[(k + 1) % n]; m.i += [c, a, b] if sgn < 0 else [c, b, a]
        else:
            fo = [(m.v[k][0], m.v[k][2]) for k in inner]; xs = [p[0] for p in fo]; x0, x1 = min(xs), max(xs)
            cuts = sorted(set([round(x0 + (x1 - x0) * j / grid, 4) for j in range(grid + 1)] + [round(x, 4) for x in xs])); prev = None
            for X in cuts:
                zs = []
                for k in range(n):
                    (ax, az), (bx, bz) = fo[k], fo[(k + 1) % n]
                    if min(ax, bx) - 1e-3 <= X <= max(ax, bx) + 1e-3: zs += [az, bz] if abs(ax - bx) < 1e-6 else [az + (bz - az) * min(1, max(0, (X - ax) / (bx - ax)))]
                row = [m.vert((X, y + bend(X, Z), Z), nb(0, sgn, 0, X), (-sgn, 0, 0), uv(R, X, Z, sgn > 0)) for Z in (min(zs), max(zs))]
                if prev:
                    a, b = prev; c, d = row; m.i += [a, c, d, a, d, b] if sgn < 0 else [a, d, c, a, b, d]
                prev = row
        for q in range(bseg):
            for k in range(n):
                a, b, c, d = rings[q][k], rings[q][(k + 1) % n], rings[q + 1][(k + 1) % n], rings[q + 1][k]
                m.i += [a, c, b, a, d, c] if sgn < 0 else [a, b, c, a, c, d]
    # side wall
    L = 0; f = []; b = []; per = sum(math.dist(o[k], o[(k + 1) % n]) for k in range(n))
    for k in range(n + 1):
        x, z = o[k % n]; nx, nz = ns[k % n]; u = side[0] + (side[2] - side[0]) * (L / per * side[4]) % 1e9
        for lst, y, v in ((f, y0 + bev, side[1]), (b, y1 - bev, side[3])): lst.append(m.vert((x, y + bend(x, z), z), nb(nx, 0, nz, x), (-nz, 0, nx), (u, v)))
        L += math.dist(o[k % n], o[(k + 1) % n])
    for k in range(n): m.i += [f[k], b[k], b[k + 1], f[k], b[k + 1], f[k + 1]]

# ---------- textures ----------
class Tex:
    """Colour + height + gloss, drawn at double size. Wear follows the edges of the height."""
    def __init__(s, w, h): s.w, s.h = w, h; z = (w * S, h * S); s.c = Image.new('RGB', z, (60, 60, 60)); s.z = Image.new('L', z, 128); s.g = Image.new('L', z, 90)
    def shape(s, kind, xy, col=None, z=None, g=None, blur=0, **k):
        xy = [tuple(q * S for q in p) for p in xy] if isinstance(xy[0], (list, tuple)) else [q * S for q in xy]
        if 'radius' in k: k['radius'] *= S
        if 'width' in k: k['width'] = max(1, int(k['width'] * S))
        mask = Image.new('L', s.c.size, 0); getattr(ImageDraw.Draw(mask), kind)(xy, fill=255, **k)
        if blur: mask = mask.filter(ImageFilter.GaussianBlur(blur * S))
        for im, v in ((s.c, col), (s.z, z), (s.g, g)):
            if v is not None: im.paste(v, None, mask)
    def text(s, xy, t, f, col, g=None, anchor='mm', z=None, worn=.0):
        mask = Image.new('L', s.c.size, 0); ImageDraw.Draw(mask).text((xy[0] * S, xy[1] * S), t, font=f, fill=255, anchor=anchor)
        if worn: mask = ImageChops.multiply(mask, noise(s.c.size, 9).point(lambda v: 255 if v > 255 * worn else 40))
        s.c.paste(col, None, mask)
        if g: s.g.paste(g, None, mask)
        if z: s.z.paste(z, None, mask)
def noise(size, cell, sigma=70):
    a = Image.effect_noise((max(2, size[0] // cell), max(2, size[1] // cell)), sigma); return a.resize(size, Image.BICUBIC)
def finish(t, name, wearcol, wear=1.0, dirt=(52, 46, 36), strength=5, fabric=None):
    size = t.c.size; grain = noise(size, 1, 26); z = Image.blend(t.z, grain, .035)
    if fabric: z = Image.composite(ImageChops.add(z, fabric[1], 1, -128), z, fabric[0])
    # worn edges: where the height is above its blurred surroundings, broken by noise
    hi = ImageChops.subtract(t.z, t.z.filter(ImageFilter.GaussianBlur(5 * S))).filter(ImageFilter.GaussianBlur(.6 * S))
    br = Image.blend(noise(size, 7), noise(size, 40), .55)
    m = ImageChops.multiply(hi.point(lambda v: min(255, int(v * 9 * wear))), br.point(lambda v: 0 if v < 118 else min(255, (v - 118) * 9)))
    # scratches and chips
    sc = Image.new('L', size, 0); d = ImageDraw.Draw(sc)
    for _ in range(int(150 * wear)):
        x, y = random.uniform(0, size[0]), random.uniform(0, size[1]); a = random.gauss(.5, .5); l = random.expovariate(1 / 26) * S
        d.line((x, y, x + l * math.cos(a), y + l * math.sin(a)), fill=random.randint(30, 150), width=random.choice((1, 1, 1, 2)))
    m = ImageChops.lighter(m, ImageChops.multiply(sc, br.point(lambda v: 40 if v < 125 else 255)))
    # dirt and shading in the recesses
    lo = ImageChops.subtract(t.z.filter(ImageFilter.GaussianBlur(7 * S)), t.z).point(lambda v: min(255, v * 7)).filter(ImageFilter.GaussianBlur(1.2 * S))
    c = Image.composite(Image.new('RGB', size, (14, 14, 13)), t.c, lo.point(lambda v: int(v * .8)))
    big = Image.blend(noise(size, 90), noise(size, 18), .35)
    c = Image.composite(Image.new('RGB', size, dirt), c, big.point(lambda v: max(0, min(120, int((v - 122) * 1.8)))))
    c = Image.composite(Image.new('RGB', size, wearcol), c, m)
    c = ImageChops.overlay(c, Image.merge('RGB', [Image.blend(Image.new('L', size, 128), noise(size, 3), .16)] * 3))
    g = Image.composite(Image.new('L', size, 175), t.g, m); g = Image.composite(Image.new('L', size, 25), g, big.point(lambda v: max(0, min(150, int((v - 118) * 2)))))
    k = lambda q: z.filter(ImageFilter.GaussianBlur(.7)).filter(ImageFilter.Kernel((3, 3), q, scale=8 / strength, offset=128))
    nx = k((1, 0, -1, 2, 0, -2, 1, 0, -1)); ny = k((-1, -2, -1, 0, 0, 0, 1, 2, 1))
    small = lambda im: im.resize((SIZE, SIZE), Image.LANCZOS)
    # The game's normal maps point green down. Specular: the brighter, the more like metal
    nx, ny, g = small(nx), small(ny.point(lambda v: 255 - v)), small(g)
    spec = g.point(lambda v: int(26 + v * .3 + max(0, v - 150) * 1.1))
    save_image(name + '_c', small(c), 'DXT1')
    save_image(name + '_n', Image.merge('RGB', (nx, ny, Image.new('L', nx.size))), 'BC5')
    save_image(name + '_s', Image.merge('RGBA', (spec, spec, spec, g)), 'DXT5')
def save_plain(name, image, kind):
    """One .iwi of any shape, without smaller copies"""
    with tempfile.TemporaryDirectory() as folder:
        dds = Path(folder) / (name + '.dds'); image.save(dds, pixel_format=kind)
        subprocess.run([str(CONVERTER), '--t6', str(dds)], check=True, stdout=subprocess.DEVNULL)
        (RAW / 'images' / (name + '.iwi')).write_bytes(dds.with_suffix('.iwi').read_bytes())
def save_image(name, image, kind):
    """One .iwi with all its smaller copies (Pillow writes a .dds without them)"""
    with tempfile.TemporaryDirectory() as folder:
        dds = Path(folder) / (name + '.dds'); data = b''; size = image.size[0]; levels = 0
        while size:
            image.resize((size, size), Image.BOX).save(dds, pixel_format=kind); b = dds.read_bytes()
            skip = 148 if b[84:88] == b'DX10' else 128
            head = b[:skip] if not levels else head; data += b[skip:]; levels += 1; size //= 2
        flags, = struct.unpack_from('<I', head, 8); caps, = struct.unpack_from('<I', head, 108)
        head = bytearray(head); struct.pack_into('<I', head, 8, flags | 0x20000); struct.pack_into('<I', head, 28, levels); struct.pack_into('<I', head, 108, caps | 0x400008)
        if skip == 148: struct.pack_into('<I', head, 128, 83)       # BC5: the converter wants its exact kind
        dds.write_bytes(bytes(head) + data)
        subprocess.run([str(CONVERTER), '--t6', str(dds)], check=True, stdout=subprocess.DEVNULL)
        (RAW / 'images' / (name + '.iwi')).write_bytes(dds.with_suffix('.iwi').read_bytes())
def bolt(t, x, y, r=9):
    t.shape('ellipse', (x - r - 2, y - r - 2, x + r + 2, y + r + 2), z=70, blur=.8); t.shape('ellipse', (x - r, y - r, x + r, y + r), (92, 95, 96), 175, 150, blur=.5)
    t.shape('polygon', [(x + r * .5 * math.cos(a * math.pi / 3 + .3), y + r * .5 * math.sin(a * math.pi / 3 + .3)) for a in range(6)], (22, 23, 24), 60, 40)
def weave(size, p=5):                # nylon weave, for webbing
    im = Image.new('L', (p * S * 2, p * S * 2), 128); d = ImageDraw.Draw(im); q = p * S; d.rectangle((0, 0, q - 1, q - 1), fill=158); d.rectangle((q, q, 2 * q, 2 * q), fill=158); d.rectangle((q, 0, 2 * q, q - 1), fill=100); d.rectangle((0, q, q - 1, 2 * q), fill=100)
    out = Image.new('L', size)
    for x in range(0, size[0], 2 * q):
        for y in range(0, size[1], 2 * q): out.paste(im, (x, y))
    return out.filter(ImageFilter.GaussianBlur(1.2 * S / 2))

# ===== armor plate =====
def armor_texture():
    t = Tex(1024, 1024); W, HH = 8.6, 21.0
    # texture: front 0-512 x 0-624, back 512-1024 x 0-624, inner plate 0-420 x 640-1024, webbing 440-1024 x 640-760, rim 440-1024 x 780-840
    body = (47, 51, 54); F = (0, 0, .5, 624 / 1024, -W, 0, W, HH); B = (.5, 0, 1, 624 / 1024, -W, 0, W, HH)
    X = lambda x: (x + W) / (2 * W) * 512; Z = lambda z: 624 - z / HH * 624
    t.shape('rectangle', (0, 0, 1024, 640), body, 128, 70)
    # front: recess around the raised centre, side grooves, bolts, marks
    out = lambda k, o=0: [(X(x) + o, Z(z)) for x, z in [(-W + k, k), (W - k, k), (W - k, 14.6 - k * .2), (4.9 - k * .35, HH - k), (-4.9 + k * .35, HH - k), (-W + k, 14.6 - k * .2)]]
    t.shape('polygon', out(.55), (54, 58, 61), 142, 80, blur=.8); t.shape('polygon', out(.95), body, 132, 72, blur=.8)
    for z in (3.2, 9.9, 13.6):
        for sx in (-1, 1): bolt(t, X(sx * 7.35), Z(z))
    for sx in (-1, 1): bolt(t, X(sx * 3.9), Z(19.2))
    t.text((X(0), Z(19.15)), 'BALLISTIC INSERT', font('bahnschrift.ttf', 15), (150, 153, 150), 60, worn=.42)
    t.text((X(0), Z(1.55)), 'LEVEL IV   SIZE M   03/25', font('bahnschrift.ttf', 13), (150, 153, 150), 60, worn=.42)
    # back: foam pads
    for x0, y0, x1, y1 in ((.1, .08, .9, .3), (.1, .34, .47, .66), (.53, .34, .9, .66), (.1, .7, .9, .92)):
        r = (512 + x0 * 512, y0 * 624, 512 + x1 * 512, y1 * 624); t.shape('rounded_rectangle', r, (30, 32, 33), 165, 20, blur=3, radius=14)
        for q in range(int(r[1]) + 14, int(r[3]) - 6, 13): t.shape('rectangle', (r[0] + 12, q, r[2] - 12, q + 3), z=135, blur=.9)
    # inner plate: blue-grey composite with an embossed frame, stripes and stencil
    P = (0, 640 / 1024, 420 / 1024, 1, -6.3, 3.0, 6.3, 16.9); PX = lambda x: (x + 6.3) / 12.6 * 420; PZ = lambda z: 1024 - (z - 3) / 13.9 * 384
    t.shape('rectangle', (0, 640, 424, 1024), (62, 76, 86), 128, 110)
    poly = lambda k: [(PX(x), PZ(z)) for x, z in [(-6.3 + k, 3 + k), (6.3 - k, 3 + k), (6.3 - k, 13.1 - .3 * k), (3.6 - .4 * k, 16.9 - k), (-3.6 + .4 * k, 16.9 - k), (-6.3 + k, 13.1 - .3 * k)]]
    t.shape('polygon', poly(.75), (46, 58, 67), 96, 85, blur=.8); t.shape('polygon', poly(1.0), (64, 80, 91), 122, 120, blur=.8)
    for k in range(3):                                          # chevrons pressed into the surface
        z = 6.1 + k * 1.25; pts = [(PX(-4.3), PZ(z + 1.5)), (PX(0), PZ(z)), (PX(4.3), PZ(z + 1.5)), (PX(4.3), PZ(z + .95)), (PX(0), PZ(z - .55)), (PX(-4.3), PZ(z + .95))]
        t.shape('polygon', pts, (44, 56, 65), 84, 90, blur=.7)
    t.shape('rectangle', (PX(-4.3), PZ(14.1), PX(4.3), PZ(11.7)), (38, 43, 47), 112, 60, blur=.4)
    t.text((PX(0), PZ(12.9)), 'ARMOR', font('bahnschrift.ttf', 46), (196, 202, 202), 80, worn=.36)
    t.shape('rectangle', (PX(-4.3), PZ(11.25), PX(4.3), PZ(10.95)), (78, 142, 172), 134, 170)
    # webbing and rim
    t.shape('rectangle', (436, 636, 1024, 764), (62, 60, 50), 128, 18)
    for y in (650, 748):
        for x in range(440, 1024, 14): t.shape('rectangle', (x, y, x + 8, y + 3), (112, 107, 88), 165, 20)
    t.shape('rectangle', (436, 776, 1024, 1024), (31, 33, 34), 128, 45)
    for x in range(440, 1024, 12): t.shape('rectangle', (x, 776, x + 4, 846), z=108, blur=.6)
    mask = Image.new('L', t.c.size, 0); ImageDraw.Draw(mask).rectangle((436 * S, 636 * S, 1024 * S, 764 * S), fill=255)
    finish(t, 'br_armor_plate', (128, 132, 132), 1.0, strength=4, fabric=(mask, weave(t.c.size, 4)))


def armor_model():
    m = Mesh(); W, HH = 8.6, 21.0
    F = (0, 0, .5, 624 / 1024, -W, 0, W, HH); B = (.5, 0, 1, 624 / 1024, -W, 0, W, HH); P = (0, 640 / 1024, 420 / 1024, 1, -6.3, 3.0, 6.3, 16.9)
    bend = lambda x, z: .019 * x * x                            # curved around the chest
    rim = (440 / 1024, 780 / 1024, 1000 / 1024, 842 / 1024, 1); dark = (460 / 1024, 870 / 1024, 1000 / 1024, 1000 / 1024)
    o = rounded([(-W, 0), (W, 0), (W, 14.6), (4.9, HH), (-4.9, HH), (-W, 14.6)], [1.5, 1.5, 1.8, 1.4, 1.4, 1.8], 5)
    slab(m, o, -1.0, 1.0, .42, F, B, rim, bend, 3, 14)
    o = rounded([(-6.3, 3), (6.3, 3), (6.3, 13.1), (3.6, 16.9), (-3.6, 16.9), (-6.3, 13.1)], .7, 3)
    slab(m, o, -1.62, -.8, .3, P, P, rim, bend, 3, 10)
    web = lambda x0, z0, x1, z1: (440 / 1024, 640 / 1024, 1010 / 1024, 760 / 1024, x0, z0, x1, z1)
    o = rounded(box(-W - .18, 4.0, W + .18, 5.75), .12, 1); slab(m, o, -1.86, 1.25, .1, web(-W, 4.0, W, 5.75), web(-W, 4.0, W, 5.75), (450 / 1024, 648 / 1024, 470 / 1024, 752 / 1024, 1), bend, 1, 14)
    K = (*dark, -3, 3, 3, 8)                                    # side-release buckle
    o = rounded([(-2.1, 3.75), (1.2, 3.75), (1.2, 6.0), (-2.1, 6.0)], .35, 3); slab(m, o, -2.55, -1.7, .2, K, K, rim, bend)
    for z in (4.05, 5.3) if DETAIL < 2 else (): slab(m, rounded(box(1.05, z, 2.5, z + .42), .18, 3), -2.42, -1.75, .14, K, K, rim, bend)
    for x in (-3.0, 2.75) if DETAIL < 2 else (): slab(m, rounded(box(x, 3.72, x + .42, 6.03), .15, 2), -2.2, -1.7, .12, K, K, rim, bend)
    # carry handle of webbing at the top
    for a, b in (((-2.6, 20.4), (-2.1, 22.1)), ((2.1, 22.1), (2.6, 20.4))):
        q = [(a[0] - .22, a[1]), (a[0] + .22, a[1]), (b[0] + .22, b[1]), (b[0] - .22, b[1])]; slab(m, q, -.75, .75, .1, web(-3, 20, 3, 22), web(-3, 20, 3, 22), (450 / 1024, 648 / 1024, 520 / 1024, 752 / 1024, 1), bseg=1)
    slab(m, rounded(box(-2.32, 21.95, 2.32, 22.45), .2, 3), -.75, .75, .1, web(-3, 20, 3, 23), web(-3, 20, 3, 23), (450 / 1024, 648 / 1024, 1000 / 1024, 752 / 1024, 1), bseg=1)
    return m

# ===== medical case =====
def medkit_texture():
    t = Tex(1024, 1024); W, HH = 11.0, 14.6
    # front 0-1024 x 0-680 (22 x 14.6), back shares it without the emblem: 0-1024 x 680-..., sides below
    shell = (143, 143, 132); X = lambda x: (x + W) / (2 * W) * 660; Z = lambda z: 438 - z / HH * 438
    F = (0, 0, 660 / 1024, 438 / 1024, -W, 0, W, HH); B = (0, 440 / 1024, 660 / 1024, 878 / 1024, -W, 0, W, HH)
    t.shape('rectangle', (0, 0, 664, 880), shell, 128, 105)
    for oy in (0, 440):
        r = lambda x0, z0, x1, z1: (X(x0), Z(z1) + oy, X(x1), Z(z0) + oy)
        t.shape('rounded_rectangle', r(-9.6, 1.1, 9.6, 13.4), (130, 130, 120), 100, 95, blur=1, radius=22); t.shape('rounded_rectangle', r(-9.25, 1.45, 9.25, 13.05), shell, 126, 108, blur=1, radius=18)
        for sx in (-1, 1):                                       # ribs at both sides
            for z in (3.0, 4.7, 6.4, 8.1, 9.8): x0, x1 = sorted((sx * 5.2, sx * 8.5)); t.shape('rounded_rectangle', r(x0, z, x1, z + .95), None, 172, None, blur=1.2, radius=9)
    r = lambda x0, z0, x1, z1: (X(x0), Z(z1), X(x1), Z(z0))
    t.shape('rectangle', r(-9.25, 11.35, 9.25, 12.35), (44, 88, 62), 126, 120)
    t.text((X(-8.7), Z(11.85)), 'MEDICAL', font('bahnschrift.ttf', 21), (190, 193, 184), 90, 'lm', worn=.33)
    t.text((X(8.7), Z(11.85)), 'FIELD KIT  MK-2', font('bahnschrift.ttf', 14), (190, 193, 184), 90, 'rm', worn=.33)
    t.text((X(6.85), Z(2.25)), 'STERILE CONTENTS', font('bahnschrift.ttf', 10), (70, 74, 70), 60, worn=.3)
    for k in range(9): t.shape('polygon', [(X(-8.5 + k * .4), Z(2.0)), (X(-8.3 + k * .4), Z(2.0)), (X(-8.1 + k * .4), Z(2.6)), (X(-8.3 + k * .4), Z(2.6))], (60, 64, 60))
    t.text((330, 440 + 219), 'MEDICAL', font('bahnschrift.ttf', 40), (44, 88, 62), 90, worn=.36)
    # emblem disc 670-1010 x 0-340
    t.shape('rectangle', (664, 0, 1024, 350), (34, 70, 50), 128, 120); t.shape('ellipse', (684, 14, 996, 326), (44, 88, 62), 120, 125, blur=.8)
    for a in ((800, 62, 880, 278), (732, 130, 948, 210)): t.shape('rounded_rectangle', a, (196, 198, 188), 176, 120, blur=.9, radius=7)
    for a in ((804, 66, 876, 274), (736, 134, 944, 206)): t.shape('rounded_rectangle', a, (196, 198, 188), 178, 120, radius=5)
    # side of the shell, rubber, metal
    t.shape('rectangle', (664, 352, 1024, 520), shell, 128, 105)
    for y in (385, 420, 455): t.shape('rectangle', (664, y, 1024, y + 14), None, 100, None, blur=1.2)
    t.shape('rectangle', (664, 524, 1024, 740), (36, 38, 38), 128, 35)
    for k in range(-12, 26): t.shape('line', [(664 + k * 24, 740), (664 + k * 24 + 200, 524)], None, 150, None, width=6, blur=.6)
    t.shape('rectangle', (664, 744, 1024, 880), (112, 115, 114), 128, 185)
    t.shape('rectangle', (0, 880, 1024, 1024), (33, 35, 35), 128, 50)
    finish(t, 'br_medkit_case', (108, 108, 101), .85, dirt=(92, 82, 62), strength=4)


def medkit_model():
    m = Mesh(); W, HH = 11.0, 14.6
    F = (0, 0, 660 / 1024, 438 / 1024, -W, 0, W, HH); B = (0, 440 / 1024, 660 / 1024, 878 / 1024, -W, 0, W, HH)
    q = 1024; side = (668 / q, 356 / q, 1020 / q, 516 / q, 4); rub = (668 / q, 530 / q, 1020 / q, 735 / q); rubs = (*rub, 1); met = (670 / q, 750 / q, 1018 / q, 874 / q); blk = (10 / q, 890 / q, 1000 / q, 1010 / q)
    o = rounded(box(-W, 0, W, HH), 1.7, 5)
    slab(m, o, -4.2, -.22, .75, F, F, side, bseg=3); slab(m, o, .22, 4.2, .75, B, B, side, bseg=3)
    slab(m, rounded(box(-W + .28, .28, W - .28, HH - .28), 1.5, 4), -.4, .4, .05, (*blk, -W, 0, W, HH), (*blk, -W, 0, W, HH), (*blk, 1), bseg=1)
    N = (24, 14, 8)[DETAIL]; c = [(4.0 * math.cos(a * math.tau / N), 6.55 + 4.0 * math.sin(a * math.tau / N)) for a in range(N)]
    E = (684 / q, 14 / q, 996 / q, 326 / q, -4, 2.55, 4, 10.55); slab(m, c, -4.55, -3.9, .2, E, E, blk + (1,), bseg=2)
    for sx in (-1, 1):                                           # rubber corner guards, both shells
        for zz in (0, 1):
            pts = [(-W - .28, -.28), (-W + 3.4, -.28), (-W + 3.4, .75), (-W + 1.9, .95), (-W + .95, 1.9), (-W + .75, 3.4), (-W - .28, 3.4)]
            g = [(x * (1 if sx < 0 else -1), z if not zz else HH - z) for x, z in pts]; g = g if (sx < 0) ^ zz else g[::-1]
            ro = rounded(g, [1.8, .3, .3, .5, .5, .3, .3] if (sx < 0) ^ zz else [.3, .3, .5, .5, .3, .3, 1.8], 2); R = (*rub, -W, 0, -W + 6, 6) if sx < 0 else (*rub, W - 6, 0, W, 6)
            R = (R[0], R[1], R[2], R[3], R[4], HH - 6 if zz else 0, R[6], HH if zz else 6)
            for y0, y1 in ((-4.5, -.5), (.5, 4.5)): slab(m, ro, y0, y1, .3, R, R, rubs, bseg=1)
    for x in (-6.4, 6.4) if DETAIL < 2 else ():                                        # latches over the seam, at the top
        M_ = (*met, x - 1.5, 11, x + 1.5, 16)
        slab(m, rounded(box(x - 1.3, HH - .2, x + 1.3, HH + .28), .12, 2), -2.0, 2.0, .1, M_, M_, (*met, 1), bseg=1)
        slab(m, rounded(box(x - .95, HH + .1, x + .95, HH + .62), .2, 3), -1.55, 1.2, .14, M_, M_, (*met, 1), bseg=2)
        slab(m, rounded(box(x - 1.2, HH + .1, x + 1.2, HH + .5), .16, 2), -2.35, -1.5, .14, (*blk, x - 2, 14, x + 2, 16), (*blk, x - 2, 14, x + 2, 16), (*blk, 1), bseg=1)
    D = (*blk, -4, 14, 4, 18); G = (*rub, -4, 14, 4, 18)          # handle: two posts and a rubber grip
    for sx in (-1, 1):
        slab(m, rounded(box(sx * 3.4 - .65, HH - .2, sx * 3.4 + .65, HH + .7), .3, 3), -1.0, 1.0, .18, D, D, (*blk, 1), bseg=2)
        g = [(sx * 3.4 - .3, HH + .3), (sx * 3.4 + .3, HH + .3), (sx * 3.05 + .3, HH + 2.2), (sx * 3.05 - .3, HH + 2.2)]; slab(m, rounded(g, .12, 2), -.5, .5, .15, D, D, (*blk, 1), bseg=2)
    slab(m, rounded(box(-3.35, HH + 1.75, 3.35, HH + 2.75), .45, 4), -.62, .62, .3, G, G, rubs, bseg=3)
    return m

def gltf(m, scale, down):
    """The mesh as glTF, which is Y up: the game's (x, y, z) is (x, z, -y) there"""
    out = b''; pos = []
    for x, y, z, nx, ny, nz, *_, u, v in m.v:
        p = (x * scale, z * scale - down, -y * scale); pos.append(p); out += struct.pack('<8f', *p, nx, nz, -ny, u, v)
    idx = []
    for k in range(0, len(m.i), 3):
        a, b, c = m.i[k:k + 3]; A, B, C = (m.v[q][:3] for q in (a, b, c)); u = [B[q] - A[q] for q in range(3)]; w = [C[q] - A[q] for q in range(3)]
        n = (u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0])
        if math.hypot(*n) < 1e-7: continue
        s = sum(n[j] * (m.v[a][3 + j] + m.v[b][3 + j] + m.v[c][3 + j]) for j in range(3))
        idx += [a, b, c] if s > 0 else [a, c, b]        # the outside is the side the normals point to
    ib = struct.pack(f'<{len(idx)}H', *idx); n = len(pos)
    return dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(name='surf0', mesh=0)],
        accessors=[dict(bufferView=0, byteOffset=0, componentType=5126, count=n, type='VEC3', min=[min(p[k] for p in pos) for k in range(3)], max=[max(p[k] for p in pos) for k in range(3)]),
            dict(bufferView=0, byteOffset=12, componentType=5126, count=n, type='VEC3'), dict(bufferView=0, byteOffset=24, componentType=5126, count=n, type='VEC2'),
            dict(bufferView=1, componentType=5123, count=len(idx), type='SCALAR')],
        bufferViews=[dict(buffer=0, byteLength=len(out), byteOffset=0, byteStride=32, target=34962), dict(buffer=0, byteLength=len(ib), byteOffset=len(out), target=34963)],
        buffers=[dict(byteLength=len(out + ib), uri='data:application/octet-stream;base64,' + base64.b64encode(out + ib).decode())])


def material(name):
    """Opaque, lit, with color, normal and specular maps: the technique set of the game's small equipment"""
    state = dict(alphaTest='disabled', blendOpAlpha='disabled', blendOpRgb='disabled', colorWriteAlpha=False, colorWriteRgb=False, cullFace='back', depthTest='less_equal', depthWrite=True,
        dstBlendAlpha='zero', dstBlendRgb='zero', polygonOffset='offset0', polymodeLine=False, srcBlendAlpha='one', srcBlendRgb='one')
    states = [dict(state, stencilFront=dict(fail='keep', func='equal', **{'pass': 'keep'}, zfail='keep')), dict(state, polygonOffset='offsetShadowmap'), dict(state, colorWriteAlpha=True, colorWriteRgb=True),
        dict(state, colorWriteRgb=True, depthWrite=False, polygonOffset='offset2', polymodeLine=True), dict(state, colorWriteAlpha=True, colorWriteRgb=True, blendOpRgb='add', dstBlendRgb='one')]
    sampler = dict(clampU=False, clampV=False, clampW=False, filter='aniso4x', mipMap='linear')
    maps = [dict(image=name + end, isMatureContent=False, name=kind, samplerState=sampler, semantic=kind) for end, kind in (('_s', 'specularMap'), ('_n', 'normalMap'), ('_c', 'colorMap'))]
    # The technique set comes with common_mp and wants a detail map too: a plain gray one changes nothing
    maps.append(dict(image='br_model_flat', isMatureContent=False, name='colorDetailMap', samplerState=sampler, semantic='color10Map'))
    return {'$schema': 'http://openassettools.dev/schema/material.v1.json', '_game': 't6', '_type': 'material', '_version': 1, 'cameraRegion': 'litOpaque',
        'constants': [dict(literal=[8.0, 8.0, 1.0, 0.0], name='colorDetailScale'), dict(literal=[1.0, 1.0, 1.0, 1.0], name='occlusionAmount')], 'contents': 1, 'gameFlags': ['10', 'CASTS_SHADOW'], 'layeredSurfaceTypes': 536870912, 'sortKey': 4,
        'stateBits': states, 'stateBitsEntry': [0, 1, 2, -1] + [2] * 22 + [-1] * 6 + [3, -1, 2, 4], 'stateFlags': 121, 'surfaceFlags': 0, 'surfaceTypeBits': 0,
        'techniqueSet': 'mc_lit_sm_r0c0n0s0_7j414q0z', 'textureAtlas': dict(columns=1, rows=1), 'textures': maps}


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True); path.write_text(json.dumps(data, indent=1) + "\n", encoding="utf-8", newline="\n")


save_image('br_model_flat', Image.new('RGB', (8, 8), (128, 128, 128)), 'DXT1')

# Items stand 8 units over the floor (br_newitem), so the models go down almost that much
for name, texture, model, scale in (('br_armor_plate', armor_texture, armor_model, .9), ('br_medkit_case', medkit_texture, medkit_model, .85)):
    texture()
    write(RAW / 'materials' / 'mc' / (name + '.json'), material(name))
    lods = []
    for DETAIL, distance in enumerate(LODS):
        mesh = gltf(model(), scale, 7.5); mesh['materials'] = [dict(name='mc/' + name)]
        mesh['meshes'] = [dict(primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, TEXCOORD_0=2), indices=3, material=0, mode=4)])]
        file = f'model_export/{name}_lod{DETAIL}.gltf'; write(RAW / file, mesh); lods.append(dict(distance=float(distance), file=file))
        print(name, 'lod', DETAIL, mesh['accessors'][3]['count'] // 3, 'triangles')
    write(RAW / 'xmodel' / (name + '.json'), {'$schema': 'http://openassettools.dev/schema/xmodel.v1.json', '_game': 't6', '_type': 'xmodel', '_version': 2, 'flags': 0,
        'lightingOriginOffset': dict(x=0.0, y=0.0, z=0.5), 'lightingOriginRange': 0.5, 'lods': lods, 'type': 'rigid'})


def wall_material(name):
    """Transparent, unlit and seen from both sides; it does not hide what is drawn after it"""
    state = dict(alphaTest='disabled', blendOpAlpha='disabled', blendOpRgb='disabled', colorWriteAlpha=False, colorWriteRgb=True, cullFace='none', depthTest='less_equal', depthWrite=False,
        dstBlendAlpha='zero', dstBlendRgb='zero', polygonOffset='offset2', polymodeLine=True, srcBlendAlpha='one', srcBlendRgb='one')
    states = [dict(state, alphaTest='gt0', blendOpAlpha='add', blendOpRgb='add', colorWriteAlpha=True, dstBlendAlpha='one', dstBlendRgb='invsrcalpha', polygonOffset='offset0', polymodeLine=False,
        srcBlendAlpha='invdestalpha', srcBlendRgb='srcalpha'), state, dict(state, blendOpRgb='add', colorWriteAlpha=True, dstBlendRgb='one', polygonOffset='offset0', polymodeLine=False)]
    # Clamped upwards, or the clear end of the image would show at the bottom of the wall
    sampler = dict(clampU=False, clampV=True, clampW=True, filter='linear', mipMap='disabled')
    return {'$schema': 'http://openassettools.dev/schema/material.v1.json', '_game': 't6', '_type': 'material', '_version': 1, 'cameraRegion': 'emissiveTrans',
        'constants': [dict(literal=[1.0, 0.0, 0.0, 1.0], name='scaleRGB')], 'contents': 1, 'gameFlags': [], 'layeredSurfaceTypes': 536870912, 'sortKey': 40,
        'stateBits': states, 'stateBitsEntry': [-1, -1, 0, 0] + [-1] * 28 + [1, -1, -1, 2], 'stateFlags': 21, 'surfaceFlags': 0, 'surfaceTypeBits': 0,
        'techniqueSet': 'mc_unlit_blend_588ewzff', 'textureAtlas': dict(columns=1, rows=1),
        'textures': [dict(image=name, isMatureContent=False, name='colorMap', semantic='colorMap', samplerState=sampler)]}


# The red of the zone on the minimap, plain: 62% opaque, and it fades out at the top
wall = Image.new('RGBA', (8, 256))
for y in range(256):
    t = min(1, y / 250); wall.paste((209, 41, 33, round(255 * .62 * t * t * (3 - 2 * t))), (0, y, 8, y + 1))
save_plain('br_zone_wall', wall, 'DXT5')
write(RAW / 'materials' / 'mc' / 'br_zone_wall.json', wall_material('br_zone_wall'))
