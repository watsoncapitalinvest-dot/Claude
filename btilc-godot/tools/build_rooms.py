#!/usr/bin/env python3
"""Build the walkable mask and data for each top-down room.

    python3 tools/build_rooms.py <path to the Interiors folder>

The interiors pack says its markers are not collision, and supplies none. So where Jack can
walk in each room is READ OFF THE PAINTING BY EYE and written down here: W is floor, B is
something standing on it. Rectangles are (left, top, right, bottom) in the room's own pixels;
('e', cx, cy, rx, ry) is an ellipse. Anything the door cannot reach is dropped.
Writes rooms/<id>.png (the art, copied), masks/rooms/<id>.png and data/rooms.json.
"""
import json, os, shutil, sys
from PIL import Image, ImageDraw, ImageFilter

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
FOOT = (7, 5)  # half size of Jack's feet in a room, in room pixels

# Markers that lead underground one day. They are named on screen and do nothing yet.
FUTURE = {('U11', 3), ('U15', 4), ('U08', 4)}

ROOMS = {
 'X02': dict(W=[(20,135,750,470),(342,465,428,505)], B=[
    (488,20,750,150),(18,135,92,330),(95,150,245,230),(95,230,265,315),(195,120,250,150),(30,330,190,445),
    (205,360,268,425),(30,440,195,475),(350,172,488,280),(355,280,490,358),(385,368,512,448),(438,68,492,140),
    (545,160,700,252),(685,225,750,310),(555,258,692,318),(560,320,750,390),(562,385,668,448),(600,420,750,475),(718,150,750,470)]),
 'X03': dict(W=[(20,135,750,472),(345,468,428,505)], B=[
    ('e',155,278,99,142),('e',615,278,99,142),(333,208,442,250),(333,292,442,335),(333,376,442,420),
    (58,448,250,480),(530,448,712,480),(20,390,70,475),(700,390,750,475),(20,145,68,232),(702,145,750,232),
    (318,138,346,166),(434,138,462,166)]),
 'X04': dict(W=[(15,142,750,470),(345,465,430,505),(335,95,480,142),(160,118,212,142)], B=[
    (268,60,302,178),(518,60,552,178),(260,195,292,326),(513,195,547,326),(260,352,292,470),(513,352,547,470),
    (0,268,24,322),(744,268,768,322),(62,160,238,228),(48,242,212,302),(30,312,208,372),(25,382,218,450),
    (568,150,718,228),(572,242,738,302),(578,312,738,372),(598,385,712,448)]),
 'U06': dict(W=[(20,250,750,470),(345,465,425,505),(138,236,184,252)], B=[
    (264,328,306,390),(455,328,504,390),(20,240,76,335),(115,250,166,305),(60,320,120,375),(25,370,145,475),
    (140,395,190,475),(560,240,745,286),(645,285,750,475)]),
 'U07': dict(W=[(215,140,580,468),(350,462,436,505),(20,140,216,470),(580,140,750,392)], B=[
    ('e',298,182,46,40),('e',298,270,46,40),('e',298,364,46,40),('e',495,182,46,40),('e',495,270,46,40),('e',495,364,46,40),
    (222,395,270,470),(522,395,570,470),(225,100,265,152),(525,100,565,152),
    (198,120,218,162),(198,232,218,268),(198,432,218,470),(570,120,590,162),(570,232,590,268),(570,432,590,470),
    (100,210,178,345),(18,318,150,372),(20,130,100,215),(98,388,200,452),
    (598,245,662,345),(600,150,655,226),(688,130,752,400),(585,268,600,392)]),
 'U08': dict(W=[(130,190,585,472),(338,465,418,505),(20,250,112,465),(600,200,750,470),(112,236,130,296),(585,236,600,296)], B=[
    (172,200,250,252),(172,276,250,332),(472,200,550,252),(472,276,550,332),('e',360,245,50,38),
    (290,395,430,455),(228,395,268,450),(450,395,490,450),(125,400,220,475),(493,400,585,475),
    (18,270,55,350),(22,385,62,470),(625,160,725,255),(715,280,752,330),(603,335,748,440)]),
 'U10': dict(W=[(20,152,600,470),(330,465,440,505),(598,205,626,250),(625,180,750,435)], B=[
    (450,60,595,170),(412,100,450,170),(280,90,322,152),(218,115,268,152),(105,150,145,215),(138,165,308,238),
    (305,165,340,215),(165,248,280,312),(108,272,160,322),(290,272,345,322),(400,235,548,305),(445,178,495,235),
    (420,305,528,345),(22,250,70,300),(22,300,75,345),(22,340,70,385),(22,395,65,440),(60,395,105,465),
    ('e',178,410,55,48),(575,420,608,475),(672,170,752,295),(705,295,752,375)]),
 'U11': dict(W=[(20,182,750,470),(340,465,415,505),(612,150,750,330)], B=[
    (18,60,170,320),(30,320,80,375),(685,320,740,375),(85,385,140,445),(628,385,685,445),(92,340,208,390),
    (552,340,668,390),(135,400,195,440),(575,400,635,440),(210,290,245,365),(505,290,545,365),
    (590,60,612,238),(655,180,752,235),(640,240,752,300),(612,150,650,200),(612,268,752,335)]),
 'U12': dict(W=[(20,142,750,470),(282,462,395,505)], B=[
    (545,175,752,196),(545,175,560,330),(545,386,752,412),(628,305,748,350),(565,195,752,300),
    (18,80,62,252),(75,198,218,308),(18,295,105,470),(105,355,190,470),(418,368,512,445),(440,445,510,465),
    (500,200,548,330),(512,425,752,475),(655,65,752,176)]),
 'U15': dict(W=[(30,137,750,470),(335,465,415,505),(360,100,425,138)], B=[
    (100,65,230,430),(28,140,62,465),(270,95,310,166),(455,60,752,172),(492,172,615,218),(405,198,462,352),
    (515,240,640,348),(695,170,752,405),(635,385,752,465)]),
 'U16': dict(W=[(20,174,750,462),(295,455,480,505),(575,150,612,176)], B=[
    (18,130,72,255),(118,90,178,186),(178,115,295,190),(75,212,140,292),(20,265,92,365),(18,375,98,465),
    (665,100,752,345),(628,138,672,245),(612,210,640,250),(685,295,745,405),(660,425,752,465),
    (245,425,268,470),(500,425,523,470)]),
 'X07': dict(W=[(20,202,750,470),(305,465,385,505),(300,70,392,205)], B=[
    (18,195,170,240),(190,180,250,215),(420,178,478,215),(515,60,752,262),(18,250,205,335),(18,330,70,470),
    (25,375,100,435),(95,385,130,430),(18,430,150,475),(595,315,648,372),(510,370,600,430),(588,405,665,475),(655,300,752,475)]),
}


def shape(d, s, fill):
    if s[0] == 'e':
        _, cx, cy, rx, ry = s
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=fill)
    else:
        d.rectangle([s[0], s[1], s[2] - 1, s[3] - 1], fill=fill)


def foot_ok(px, w, h, x, y):
    for dx in (-FOOT[0], FOOT[0]):
        for dy in (-FOOT[1], FOOT[1]):
            qx, qy = int(x + dx), int(y + dy)
            if not (0 <= qx < w and 0 <= qy < h and px[qx, qy]):
                return False
    return True


src = json.load(open(os.path.join(SRC, 'interiors.json')))
W, H = src['size_px']
out = {}
for room in src['rooms']:
    rid = room['id']
    assert rid in ROOMS, 'no floor has been read for %s' % rid
    im = Image.new('L', (W, H), 0); d = ImageDraw.Draw(im)
    for s in ROOMS[rid]['W']: shape(d, s, 255)
    for s in ROOMS[rid]['B']: shape(d, s, 0)
    px = im.load()
    m1 = [m for m in room['marks'] if m['number'] == 1][0]
    # Jack comes in just inside the threshold.
    cands = [(x, y) for y in range(m1['y'] - 60, m1['y'] - 14) for x in range(m1['x'] - 40, m1['x'] + 41) if foot_ok(px, W, H, x, y)]
    assert cands, '%s: nowhere to stand inside the threshold' % rid
    ex, ey = min(cands, key=lambda p: (p[0] - m1['x']) ** 2 + (p[1] - (m1['y'] - 30)) ** 2)
    # Keep only what his feet can reach from there.
    seen = bytearray(W * H); stack = [(ex, ey)]; seen[ey * W + ex] = 1
    while stack:
        x, y = stack.pop()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < W and 0 <= ny < H and not seen[ny * W + nx] and foot_ok(px, W, H, nx, ny):
                seen[ny * W + nx] = 1; stack.append((nx, ny))
    centres = Image.frombytes('L', (W, H), bytes(b * 255 for b in seen))
    # the mask is where the feet box may be, so grow the reachable centres back out by the box
    full = Image.composite(im, Image.new('L', (W, H), 0), centres.filter(ImageFilter.MaxFilter(2 * max(FOOT) + 1)))
    Image.merge('RGB', (full, full, full)).save(os.path.join(OUT, 'masks/rooms/%s.png' % rid))
    shutil.copy(os.path.join(SRC, room['files']['clean']), os.path.join(OUT, 'rooms/%s.png' % rid))
    cpx = centres.load()
    marks = []
    for m in room['marks']:
        if m['number'] == 1: continue
        # how near his feet can get to the thing the marker is painted on
        best = min(((x - m['x']) ** 2 + (y - m['y']) ** 2) for y in range(0, H, 2) for x in range(0, W, 2) if cpx[x, y]) ** 0.5
        marks.append({'number': m['number'], 'label': m['label'], 'x': m['x'], 'y': m['y'],
                      'future': (rid, m['number']) in FUTURE, 'nearest_floor': round(best)})
    out[rid] = {'name': room['name'], 'story': room['story'], 'scenes': room['scene_group'],
                'art': 'rooms/%s.png' % rid, 'mask': 'masks/rooms/%s.png' % rid,
                'threshold': {'label': m1['label'], 'x': m1['x'], 'y': m1['y']}, 'entry': [ex, ey], 'marks': marks,
                'floor_px': sum(seen)}
    print(rid, room['name'], 'entry', (ex, ey), 'floor', sum(seen), 'marks', [(m['label'], m['nearest_floor']) for m in marks])

json.dump({'size': [W, H], 'foot_half': list(FOOT), 'speed': 120, 'sprite_scale': 0.75, 'rooms': out},
          open(os.path.join(OUT, 'data/rooms.json'), 'w'), indent=1, ensure_ascii=False)
