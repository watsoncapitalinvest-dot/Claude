#!/usr/bin/env python3
"""Derive the upper world's walkable and drivable areas from the handoff artwork.

    python3 tools/build_upperworld.py /path/to/BTILC_Current

Reads map/Chinatown_Unmarked.svg, where every street, sidewalk and alley is a stroked
centre-line (tar, walk, pavers), and writes:

    masks/upper.png        2200 x 2000, one pixel per world unit. R = on foot, G = truck.
    data/upperworld.json   entrances (door and the sidewalk spot in front of it), start positions,
                           and how well the masks agree with the painted map.

Nothing here is drawn by hand except DOORS below: where along each building front the
door is, read off the facade art by eye. Those are the numbers to correct if a door is off.
"""
import json, re, sys, os, collections
import xml.etree.ElementTree as ET
from PIL import Image, ImageDraw

SRC = sys.argv[1] if len(sys.argv) > 1 else '.'
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
W, H = 2200, 2000
NS = '{http://www.w3.org/2000/svg}'

# location id -> fraction across the facade image where its door is (0 left, 1 right)
DOORS = {
    'U07': 0.50,  # Black Pool: gold double doors, centre
    'U11': 0.27,  # Wing Kong: left roll-up (loading)
    'U12': 0.88,  # Wing Kong: the RECEIVING door
    'U08': 0.50,  # White Tiger: pink doorway, centre
    'U15': 0.78,  # Egg's garage: red door right of the bus arch
    'U10': 0.56,  # Gracie's: top of the stoop
    'U04': 0.50,  # Funeral alley: double doors under the banner
    'X03': 0.50,  # SFO arrivals: sliding doors
    'X02': 0.35,  # Wholesale market: under the awning
    'U16': 0.38,  # Fleet garage: left roll-up
    'X04': 0.85,  # Airport parking: the ramp
    'X07': 0.50,  # Pier 7: centre doors
    'U06': 0.50,  # Tenement: steel door between the lanterns
}

# Where a door is not reached from the pavement below it: the point its own path arrives at.
APPROACH = {
    'X03': (792, 1745),  # SFO arrivals: the short paved path into its east side
}

def polylines(d):
    """Sub-paths of an M/H/V/L path as lists of points."""
    out, cur, x, y = [], None, 0.0, 0.0
    for cmd, args in re.findall(r'([MHVL])([^MHVL]*)', d):
        n = [float(v) for v in re.findall(r'-?\d+(?:\.\d+)?', args)]
        if cmd == 'M':
            x, y = n[0], n[1]; cur = [(x, y)]; out.append(cur)
            for i in range(2, len(n), 2): x, y = n[i], n[i + 1]; cur.append((x, y))
        elif cmd == 'L':
            for i in range(0, len(n), 2): x, y = n[i], n[i + 1]; cur.append((x, y))
        elif cmd == 'H':
            for v in n: x = v; cur.append((x, y))
        elif cmd == 'V':
            for v in n: y = v; cur.append((x, y))
    return out

svg = open(os.path.join(SRC, 'map/Chinatown_Unmarked.svg')).read()
assert not re.search(r'\bd="[^"]*[a-zCcSsQqTtAaZz]', re.sub(r'href="data:[^"]*"', '', svg[svg.find('stroke="url(#tar)"') - 400:svg.find('stroke="url(#tar)"') + 4000])), 'unexpected path command'
root = ET.fromstring(re.sub(r'(xlink:href|href)="data:[^"]{200,}"', 'href=""', svg))
strokes = collections.defaultdict(list)
for el in root:
    if el.tag == NS + 'path' and (el.get('stroke') or '').startswith('url(#'):
        strokes[el.get('stroke')[5:-1]].append((float(el.get('stroke-width')), polylines(el.get('d'))))
plaza = [tuple(float(el.get(k)) for k in ('x', 'y', 'width', 'height')) for el in root if el.tag == NS + 'rect' and el.get('fill') == 'url(#pavers)']
assert len(strokes['tar']) == len(strokes['walk']) and strokes['pavers'], 'the SVG no longer has the street layers this script reads'

def paint(kind, grow=0.0):
    im = Image.new('L', (W, H), 0); d = ImageDraw.Draw(im)
    for width, lines in strokes[kind]:
        w = int(round(width + grow))
        for pts in lines:
            d.line(pts, fill=255, width=w, joint='curve')
            for (x, y) in pts[1:-1]: d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)  # round joins
    return im

# The truck may run this far over the painted kerb on each side. John: "expand the roads a little wider."
# The painting is not changed; this is only how much of it the truck is allowed on.
ROAD_EXTRA = 5
drive = paint('tar', grow=ROAD_EXTRA * 2)
walk = paint('walk')
walk.paste(255, mask=paint('pavers'))
walk.paste(255, mask=drive)
dw = ImageDraw.Draw(walk)
for x, y, w, h in plaza: dw.rectangle([x, y, x + w, y + h], fill=255)

# Building fronts are solid, wherever they overlap a sidewalk.
B = lambda p: json.load(open(os.path.join(SRC, p)))
facades, locations = B('data/facades.json'), {l['id']: l for l in B('data/locations.json')}
for f in facades:
    x, y, w, h = f['front_world_xywh']
    dw.rectangle([x, y, x + w - 1, y + h - 1], fill=0)

wp, dp = walk.load(), drive.load()
def foot_ok(x, y, hx=5, hy=4):
    return all(0 <= int(x + a) < W and 0 <= int(y + b) < H and wp[int(x + a), int(y + b)] for a in (-hx, hx) for b in (-hy, hy))

# The spot on the sidewalk in front of each door: straight down from the doorstep, else the nearest.
entrances = []
for f in facades:
    x, y, w, h = f['front_world_xywh']
    for lid in f['ids']:
        dx, dy = x + DOORS[lid] * w, y + h
        # Prefer straight in front of the door; where a building is reached from the side
        # (the airport fronts), take the nearest paving to the doorstep instead.
        R = 150
        hit = [(px, py) for py in range(int(dy) - R, int(dy) + R) for px in range(int(dx) - R, int(dx) + R) if foot_ok(px, py)]
        assert hit, 'no paving within %d units of the door of %s' % (R, lid)
        tx_, ty_ = APPROACH.get(lid, (dx, dy + 6))
        best = min(hit, key=lambda p: (p[0] - tx_) ** 2 + (p[1] - ty_) ** 2)
        # Which way you push to go in: toward the nearest point of the building front.
        nx, ny = min(max(best[0], x), x + w) - best[0], min(max(best[1], y), y + h) - best[1]
        push = [0, -1] if nx == ny == 0 else ([(nx > 0) - (nx < 0), 0] if abs(nx) > abs(ny) else [0, (ny > 0) - (ny < 0)])
        L = locations[lid]
        entrances.append({'id': lid, 'name': L['name'], 'event': L['event'], 'scenes': L['scenes'],
                          'door': [round(dx, 1), round(dy, 1)], 'access': [round(best[0], 1), round(best[1], 1)], 'push': push,
                          'facade': f['file'], 'front': f['front_world_xywh']})

# Everything on foot must be one connected area, and so must the roads.
def flood(px, start):
    seen = bytearray(W * H); stack = [start]; seen[start[1] * W + start[0]] = 1; n = 0
    while stack:
        x, y = stack.pop(); n += 1
        for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= a < W and 0 <= b < H and not seen[b * W + a] and px[a, b]: seen[b * W + a] = 1; stack.append((a, b))
    return seen, n
first = lambda px: next((x, y) for y in range(H) for x in range(W) if px[x, y])
ws, wn = flood(wp, tuple(int(v) for v in entrances[0]['access'])); ds, dn = flood(dp, first(dp))
wt, dt = sum(walk.histogram()[1:]), sum(drive.histogram()[1:])
for e in entrances:
    ax, ay = int(e['access'][0]), int(e['access'][1])
    assert ws[ay * W + ax], e['id'] + ': its sidewalk is cut off from the rest'

# Start: on foot outside the wholesale market, the truck on the nearest stretch of road beside it.
mk = next(e for e in entrances if e['id'] == 'X02')
def truck_ok(x, y, d):
    hw, hl = (15, 30) if d in (0, 2) else (30, 15)
    return all(0 <= int(x + a) < W and 0 <= int(y + b) < H and dp[int(x + a), int(y + b)] for a in (-hw, 0, hw) for b in (-hl, 0, hl))
cands = [(x, y) for y in range(0, H, 2) for x in range(0, W, 2) if truck_ok(x, y, 0)]
tx, ty = min(cands, key=lambda p: (p[0] - mk['access'][0]) ** 2 + (p[1] - mk['access'][1]) ** 2)

# Check the masks against the painted map: what colour is actually under them?
art = Image.open(os.path.join(SRC, 'map/Chinatown_Unmarked.png')).convert('RGB').resize((W, H), Image.BOX).load()
near = lambda c, t, tol: all(abs(c[i] - t[i]) <= tol for i in range(3))
TAR, WALK, PAVE = (0x30, 0x32, 0x47), (0x8d, 0x84, 0x91), (0x43, 0x50, 0x61)
hits = collections.Counter(); tot = collections.Counter()
for y in range(0, H, 3):
    for x in range(0, W, 3):
        c = art[x, y]
        if dp[x, y]: tot['drive'] += 1; hits['drive'] += near(c, TAR, 26)
        elif wp[x, y]: tot['walk'] += 1; hits['walk'] += near(c, WALK, 44) or near(c, PAVE, 30) or near(c, (0x67, 0x61, 0x74), 30) or near(c, (0xd3, 0xbe, 0xaf), 40)
        else: tot['off'] += 1; hits['tar_off'] += near(c, TAR, 8)

mask = Image.merge('RGB', (walk, drive, Image.new('L', (W, H), 0)))
mask.save(os.path.join(OUT, 'masks/upper.png'), optimize=True)
out = {
    'world': [W, H], 'art_scale': 2,
    'jack': {'start': mk['access'], 'speed': 80, 'half': [5, 4], 'sprite_scale': 0.3},
    'truck': {'start': [tx, ty], 'dir': 0, 'speed': 150, 'half_width': 13, 'half_length': 28, 'sprite_scale': 0.5,
              'sheet': 'vehicle/Pork_Chop_Express_128.png', 'cell': 128},
    'entrances': entrances,
    'check': {
        'walk_connected': wn == wt, 'drive_connected': dn == dt,
        'walk_units': wt, 'drive_units': dt,
        'road_mask_on_painted_tarmac': round(hits['drive'] / tot['drive'], 3),
        'foot_mask_on_painted_paving': round(hits['walk'] / tot['walk'], 3),
        'painted_tarmac_outside_masks': round(hits['tar_off'] / tot['off'], 4),
    },
}
json.dump(out, open(os.path.join(OUT, 'data/upperworld.json'), 'w'), indent=1, ensure_ascii=False)
print(json.dumps(out['check'], indent=1))
for e in entrances: print(e['id'], e['name'], 'door', e['door'], 'access', e['access'], 'push', e['push'])
print('truck start', tx, ty)

# The painted map, cut in four so no texture is over 4096 px (some phone GPUs stop there).
Image.MAX_IMAGE_PIXELS = None
full = Image.open(os.path.join(SRC, 'map/Chinatown_Unmarked.png')).convert('RGB')
for r in range(2):
    for c in range(2):
        full.crop((c * full.width // 2, r * full.height // 2, (c + 1) * full.width // 2, (r + 1) * full.height // 2)).save(os.path.join(OUT, 'map/upper_%d_%d.png' % (r, c)), optimize=True)
