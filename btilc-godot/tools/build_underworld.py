#!/usr/bin/env python3
"""Build data/underworld.json and copy the strips, from the Beneath Chinatown pack.

    python3 tools/build_underworld.py <path to Underworld> <path to Swim>

Rooms, their order, the direction each strip is read in, the two routes and every ledge come
straight out of the pack's locations.json. What the pack does not say is written down below,
each with its reason, so it can be overruled in one place.
"""
import json, os, shutil, sys

SRC, SWIM = sys.argv[1], sys.argv[2]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')

# --- not in the pack: the programmer's calls -------------------------------------------------
# How big Jack and the cast are drawn underground, against their sheets. John: "the characters are too small" at 1.
# Reach and walking speed below are written for the sheet's own size and are multiplied by this.
FIGURE_SCALE = 1.5
FLOOR_Y = 470          # where feet rest on the open foreground lane painted along every strip
# Rooms that are played swimming. The pack: "A2 and D3 are the main submerged side views."
# top = how high the swimmer's waist may go, in strip pixels.
SWIM_ROOMS = {'A2': 70, 'D3': 150}
# The two routes, as START_HERE.md gives them. E3-E4 (a separate abduction branch) and all of F
# (cutaways that "do not establish adjoining rooms") are on neither route, so they are not playable.
ROUTES = {
    'wing_kong': {'name': 'Beneath the Wing Kong', 'from_room': 'U11', 'from_mark': 3,
                  'strips': ['A', 'B', 'C', 'D', 'E'], 'last_room': 'E2',
                  'ends': {'room': 'U12', 'mark': 2}},   # "E2 -> U12 receiving"; arriving by the freight lift is my pick
    'egg': {'name': 'The second descent', 'from_room': 'U15', 'from_mark': 4,
            'strips': ['G', 'H', 'I', 'J', 'K'], 'last_room': 'K4',
            'ends': {'street': 'U06'}},                  # "K -> street ... exact surface destination is inferred": the alley by U06 is my pick
}
# Who is fought where. The rooms are the pack's own: K1 "Corridor where Thunder swells", J1 "Wedding hall
# battle", J3 "Golden hall knife duel", K3 the rope shaft. Which attack strips each uses is the cast pack's
# atlas. Hit points, damage and reach are mine: the cast pack ships "no hitboxes or gameplay scripts".
# high = the painted effect is at head height, so ducking avoids it.
BOSSES = [
    {'room': 'J1', 'id': 'rain', 'name': 'Rain', 'hp': 10, 'speed': 95,
     'attacks': [{'strip': 'sword', 'reach': 84, 'damage': 2}, {'strip': 'rakes', 'reach': 72, 'damage': 1}]},
    {'room': 'J3', 'id': 'lo_pan_sorcerer', 'name': 'Lo Pan', 'hp': 14, 'speed': 70,
     'attacks': [{'strip': 'eye_beam', 'reach': 96, 'damage': 2, 'high': True}, {'strip': 'knife_throw', 'reach': 96, 'damage': 2}]},
    {'room': 'K1', 'id': 'thunder', 'name': 'Thunder', 'hp': 12, 'speed': 80, 'defeat_strip': 'burst',
     'attacks': [{'strip': 'curved_knives', 'reach': 78, 'damage': 2}]},
    {'room': 'K3', 'id': 'lightning', 'name': 'Lightning', 'hp': 10, 'speed': 100,
     'attacks': [{'strip': 'lightning_bolt', 'reach': 96, 'damage': 2, 'high': True}, {'strip': 'piercers', 'reach': 82, 'damage': 1}]},
]
# ---------------------------------------------------------------------------------------------

src = json.load(open(os.path.join(SRC, 'locations.json')))
RW, RH = src['room_size']
strips = {}
room_strip = {}
for g in src['groups']:
    code = g['code']
    shutil.copy(os.path.join(SRC, g['file']), os.path.join(OUT, 'under/%s.png' % code))
    rooms = []
    for sc in sorted(g['scenes'], key=lambda s: int(s['key'][1:])):
        x0 = sc['rect'][0]
        rooms.append({'key': sc['key'], 'title': sc['title'], 'x': x0,
                      'ledges': [[x0 + p[0], p[1], p[2]] for p in sc['platforms']],
                      'swim_top': SWIM_ROOMS.get(sc['key'], 0)})
        room_strip[sc['key']] = code
    strips[code] = {'title': g['title'], 'note': g['note'], 'art': 'under/%s.png' % code,
                    'west': g['flow'] == 'west', 'rooms': rooms, 'span': [0, src['strip_size'][0]]}

for rid, r in ROUTES.items():
    assert src['groups'][[g['code'] for g in src['groups']].index(r['strips'][0])]['endpoints'][0] == r['from_room']
    # a route stops at its last room even if the strip goes on (E3-E4 are a separate branch)
    last = strips[room_strip[r['last_room']]]
    keys = [q['key'] for q in last['rooms']]
    on = [q for q in last['rooms'] if keys.index(q['key']) <= keys.index(r['last_room'])]
    last['span'] = [min(q['x'] for q in on), max(q['x'] for q in on) + RW]
for b in BOSSES:
    b['speed'] = round(b['speed'] * FIGURE_SCALE ** 0.5)
    for a in b['attacks']:
        a['reach'] = round(a['reach'] * FIGURE_SCALE)
    b['strip_code'] = room_strip[b['room']]
    assert any(b['strip_code'] in r['strips'] for r in ROUTES.values())

shutil.copy(os.path.join(SWIM, 'Jack_Swim.png'), os.path.join(OUT, 'swim/Jack_Swim.png'))
shutil.copy(os.path.join(SWIM, 'swim.json'), os.path.join(OUT, 'swim/swim.json'))
json.dump({'room': [RW, RH], 'floor_y': FLOOR_Y, 'figure_scale': FIGURE_SCALE, 'strips': strips, 'routes': ROUTES, 'bosses': BOSSES},
          open(os.path.join(OUT, 'data/underworld.json'), 'w'), indent=1, ensure_ascii=False)
for rid, r in ROUTES.items():
    print(rid, ' -> '.join(q['key'] for c in r['strips'] for q in (strips[c]['rooms'][::1]) if strips[c]['span'][0] <= q['x'] < strips[c]['span'][1]))
print('not on a route:', [q['key'] for c, s in strips.items() for q in s['rooms'] if not any(c in r['strips'] for r in ROUTES.values()) or not (s['span'][0] <= q['x'] < s['span'][1])])
