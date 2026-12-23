"""Draw BR loot and spawn points over a radar image of the map, with ffmpeg.

Usage: python draw_map.py <map dump log> <radar frame png> <out png> [S cx cy]

The dump comes from `br_dumpmap 1` (lines "BR;map;..."). The radar frame is
a screenshot of the in-game map view (killstreak location selector); S is the
side in pixels of the minimap square on that screenshot and cx, cy its centre.
Needs ffmpeg on PATH.
"""
import os, re, shutil, subprocess, sys, tempfile

dump, frame, out = sys.argv[1:4]
S, CX, CY = (float(a) for a in sys.argv[4:7]) if len(sys.argv) > 6 else (1100, 1280, 720)

corners, spawns, loot, drops = [], [], [], []
for line in open(dump, encoding='utf-8-sig'):
    m = re.search(r'map;(corner|spawn|loot|deploy);\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)', line)
    if m:
        p = tuple(float(v) for v in m.groups()[1:])
        {'corner': corners, 'spawn': spawns, 'loot': loot, 'deploy': drops}[m[1]].append(p)

# Same maths as maps\mp\_compass::setupminimap with north yaw 0 (+x is up,
# +y is left) and the required aspect ratio 1 (square)
nx, sx = max(c[0] for c in corners), min(c[0] for c in corners)
wy, ey = max(c[1] for c in corners), min(c[1] for c in corners)
side = max(nx - sx, wy - ey)
px, py = (side - (nx - sx)) / 2, (side - (wy - ey)) / 2
nx, wy = nx + px, wy + py

x0, y0 = int(CX - S / 2), int(CY - S / 2)
def to_px(p):
    return (CX + ((wy - p[1]) / side - 0.5) * S - x0,
            CY + ((nx - p[0]) / side - 0.5) * S - y0)

spawnset = {(round(p[0]), round(p[1])) for p in spawns}
extra = [p for p in loot if (round(p[0]), round(p[1])) not in spawnset]

f = [f'crop={int(S)}:{int(S)}:{x0}:{y0}']
def box(x, y, r, col):
    f.append(f'drawbox=x={x - r - 2:.0f}:y={y - r - 2:.0f}:w={2 * r + 4}:h={2 * r + 4}:color=black:t=fill')
    f.append(f'drawbox=x={x - r:.0f}:y={y - r:.0f}:w={2 * r}:h={2 * r}:color={col}:t=fill')
for p in drops:
    x, y = to_px(p)
    f.append(f'drawbox=x={x - 4:.0f}:y={y - 4:.0f}:w=8:h=8:color=0x50FF50@0.9:t=fill')
for p in extra:
    box(*to_px(p), 5, '0xFFBE28')
for p in spawns:
    box(*to_px(p), 7, '0x3CC8FF')

tmp = tempfile.mkdtemp()
texts = [('0x3CC8FF', f'Map spawn = loot + landing ({len(spawns)})'),
         ('0xFFBE28', f'Extra loot point, random ({len(extra)})')]
if drops:
    texts.append(('0x50FF50', f'Players and supply drops can land here ({len(drops)})'))
f.append(f'drawbox=x=6:y=6:w=560:h={16 + 34 * len(texts)}:color=black@0.8:t=fill')
for i, (col, text) in enumerate(texts):
    y = 16 + 34 * i
    f.append(f'drawbox=x=18:y={y + 2}:w=20:h=20:color={col}:t=fill')
    open(os.path.join(tmp, f't{i}.txt'), 'w', encoding='utf-8').write(text)
    f.append(f"drawtext=fontfile=font.ttf:textfile=t{i}.txt:x=48:y={y}:fontsize=22:fontcolor=white")
# ffmpeg runs in the temp folder so the font and text paths need no escaping
shutil.copy(os.path.join(os.environ.get('WINDIR', 'C:/Windows'), 'Fonts', 'arialbd.ttf'), os.path.join(tmp, 'font.ttf'))
open(os.path.join(tmp, 'filter.txt'), 'w', encoding='utf-8').write(',\n'.join(f))
subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', os.path.abspath(frame), '-/filter_complex', 'filter.txt',
                os.path.abspath(out)], check=True, cwd=tmp)
print('spawns', len(spawns), 'extra loot', len(extra), 'loot total', len(loot))
