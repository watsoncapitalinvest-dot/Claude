#!/usr/bin/env python3
"""Build data/underworld.json and copy the art, from the Beneath Chinatown pack, the swim pack and the allies pack.

    python3 tools/build_underworld.py <path to Underworld> <path to Swim> <path to Allies> <path to Priority_1>

The rooms and their ledges come straight out of the pack's locations.json. The ORDER they are played in is
the script's (W. D. Richter, revised shooting script, October 1985), which John chose over the pack's strip
order. Everything the pack and the script do not say is written down below, so it can be overruled in one place.
New art drops in here: a new room is a PNG in under/ and one line in EXTRA_ROOMS and in a chapter's list.
"""
import json, os, shutil, sys

SRC, SWIM, ALLIES, ROUND2 = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')

# How big the figures are drawn underground, against their sheets. John: "the characters are too small" at 1.
FIGURE_SCALE = 1.5
FLOOR_Y = 470          # where feet rest on the open foreground lane painted along every strip
# Rooms that are played swimming. The pack: "A2 and D3 are the main submerged side views."
SWIM_ROOMS = {'A2': 70, 'D3': 150}

# The story is two descents in a fixed order. Room lists follow the script scene by scene, using the pack
# room that shows each scene. Scenes with no art yet (the two storerooms, the River of Ashes, the bath, the
# Great Arcade's escalator) are simply not there yet.
CHAPTERS = {
    'wing_kong': {
        'name': 'Beneath the Wing Kong', 'needs': '',
        'from_room': 'U12', 'from_mark': 2,          # script: in through the receiving department and down its stairs
        'rooms': ['N01', 'N02',                      # the Ho Tai storeroom, the dusty one and the lift behind its wall
                  'A2', 'A3', 'A4', 'N04',           # flooded out into the Upside-Down Hell, up to the grate, the River of Ashes
                  'B3', 'B1', 'B2', 'N05',           # wheeled down the passage, the Hall and its monitors, the Iron Basin
                  'C1', 'C2', 'C3', 'D1', 'C4',      # loose in the passages, the warehouse, the lift up
                  'N06', 'N07', 'D3', 'N08',         # detention, the bath, the pipe, the water room
                  'D4', 'E1', 'N02B', 'N01B', 'E2'], # up the pipe into the dusty storeroom, and out through receiving
        'party': [],
        'ends': {'room': 'U12', 'mark': 2}},
    'rescue': {
        'name': 'The second descent', 'needs': 'wing_kong',
        'from_room': 'U15', 'from_mark': 4,          # script: down the firepole in Egg's garage
        'rooms': ['G1', 'G2', 'G3', 'G4', 'H1', 'H2', 'H3', 'H4', 'I1', 'I2', 'I3', 'I4',
                  'J1', 'J2', 'J3', 'J4', 'K1', 'K2', 'K3', 'K4'],
        'party': ['Egg_Shen', 'Brown_Headband', 'Staff', 'Orange_Headband', 'Yellow_Wrap', 'Blue_Sash'],
        'ends': {'room': 'U16', 'mark': 3}},         # script: up into the Wing Kong and its fleet garage, where the truck is
}
# Rooms from the Round 2 pack, one PNG each. "B" keys are the same painting walked the other way on the way out.
LIFT = ['round2/Rooms/03_lift.png']
NEW_ROOMS = {
    'N01': {'title': 'Ho Tai storeroom', 'file': '01_ho_tai.png'},
    'N02': {'title': 'Dusty storeroom', 'file': '02_storeroom.png', 'open': '02_lift_revealed.png'},
    'N04': {'title': 'River of Ashes', 'file': '04_ashes.png'},
    'N05': {'title': 'Iron Basin', 'file': '05_basin.png'},
    'N06': {'title': 'Detention', 'file': '06_detention.png'},
    'N07': {'title': 'Communal bath', 'file': '07_bath.png'},
    'N08': {'title': 'Water room', 'file': '08_water.png'},
    'N02B': {'title': 'Dusty storeroom', 'file': '02_lift_revealed.png', 'west': True},
    'N01B': {'title': 'Ho Tai storeroom', 'file': '01_ho_tai.png', 'west': True},
}
# How each room is come into and left. John: "I don't like the turn arounds. There should be doors or canon
# elevation changes ... the elevator needs to be entered and exited with scenes inside."
# x is in the room's own pixels (0..768) and is MY READING OF THE PAINTING BY EYE. A room not listed is come
# into at its near end and left by walking out of its far end.
#   entry: at | swim | rope (slides down from the top) | lift (steps out of it)
#   exit:  door | lift | climb (ladder or rope, up and out of the top) | swim_up (the surface)
#   inside = the paintings shown while a lift is ridden; floods = the script's water comes up in it
#   sprite = an opening from the pack's Passages laid over the way out
DOORS = {
    'N01': {'entry': {'kind': 'at', 'x': 90, 'label': 'Stairs'}, 'exit': {'kind': 'door', 'x': 716, 'label': 'Door'}},
    'N02': {'exit': {'kind': 'lift', 'x': 700, 'label': 'Lift', 'going': 'down', 'floods': True,
                     'inside': ['round2/Rooms/03_lift.png', 'round2/Rooms/03_blackout.png']}},
    'A2': {'entry': {'kind': 'swim'}, 'exit': {'kind': 'swim_up', 'label': 'the surface'}},
    'A3': {'entry': {'kind': 'at', 'x': 300}, 'exit': {'kind': 'climb', 'x': 558, 'label': 'Ladder to the grate'}},
    'A4': {'exit': {'kind': 'door', 'x': 636, 'label': 'Door'}},
    'N05': {'exit': {'kind': 'door', 'x': 634, 'label': 'Iron door'}},
    'C1': {'exit': {'kind': 'door', 'x': 386, 'label': 'Green door'}},
    'C2': {'exit': {'kind': 'door', 'x': 664, 'label': 'Archway'}},
    'C3': {'exit': {'kind': 'door', 'x': 634, 'label': 'Barred arch'}},
    'C4': {'exit': {'kind': 'lift', 'x': 520, 'label': 'Lift', 'going': 'up', 'inside': LIFT}},
    'N07': {'exit': {'kind': 'door', 'x': 384, 'label': 'Dive into the pool'}},
    'D3': {'entry': {'kind': 'swim'}},
    'E1': {'exit': {'kind': 'climb', 'x': 400, 'label': 'Ladder'}},
    'N02B': {'entry': {'kind': 'at', 'x': 452}},
    'E2': {'exit': {'kind': 'lift', 'x': 422, 'label': 'Freight lift', 'going': 'up', 'inside': LIFT}},
    'G1': {'entry': {'kind': 'rope', 'x': 384, 'label': 'Firepole', 'sprite': 'pole'}},
    'I3': {'entry': {'kind': 'at', 'x': 200}, 'exit': {'kind': 'lift', 'x': 384, 'label': 'Lift', 'going': 'down'}},
    'I4': {'entry': {'kind': 'lift', 'x': 384}},
    'J2': {'exit': {'kind': 'door', 'x': 544, 'label': 'Stair door'}},
    'J4': {'exit': {'kind': 'door', 'x': 380, 'label': 'Dragon door'}},
    'K3': {'exit': {'kind': 'climb', 'x': 364, 'label': 'Rope'}},
    'K4': {'entry': {'kind': 'at', 'x': 386}},
}
# The men in the way, by the script: two Wing Kongs with Rain at the ashes; two knocked flying in the passage;
# three at the warehouse lift; the women who guard detention; seven through the storeroom door; security at the
# front. Second time down: Wing Kong warriors on the Spirit Path and a dozen at the wedding; a security squad
# on the way out. They come at most three at a time and one swings at a time.
# John: "the good guys are yellow, bad guys are red", so the pack's Red_Enemies are the Wing Kong fighters.
FOES = {
    'N04': ['hatchet', 'hatchet'], 'B3': ['hatchet', 'hatchet'], 'D1': ['hatchet', 'hatchet', 'hatchet'],
    'N06': ['detention', 'detention'], 'N02B': ['hatchet'] * 7, 'N01B': ['security', 'security'],
    'H4': ['Brawler', 'Staff'], 'I1': ['Striker', 'Wrap'],
    'I4': ['Sword', 'Brawler', 'Striker', 'Staff', 'Wrap', 'Brawler'], 'K2': ['security'] * 3,
}
# Hit points, damage, reach and speed are mine. The strips are the pack's.
G = 'round2/Guards/'
FOE_TYPES = {
    'hatchet': {'name': 'Hatchet man', 'hp': 3, 'speed': 110, 'art': {'kind': 'guard', 'dir': G + 'Hatchet'},
                'attacks': [{'strip': 'chop', 'reach': 62, 'damage': 1}]},
    'security': {'name': 'Security', 'hp': 2, 'speed': 100, 'art': {'kind': 'guard', 'dir': G + 'Security'},
                 'attacks': [{'strip': 'nightstick', 'reach': 60, 'damage': 1}]},
    'detention': {'name': 'Guard', 'hp': 3, 'speed': 120, 'art': {'kind': 'guard', 'dir': G + 'Detention'},
                  'attacks': [{'strip': 'bamboo', 'reach': 66, 'damage': 1}, {'strip': 'kick', 'reach': 60, 'damage': 1}]},
}
for n in ['Brawler', 'Staff', 'Striker', 'Wrap', 'Sword']:
    FOE_TYPES[n] = {'name': 'Wing Kong', 'hp': 4, 'speed': 115, 'art': {'kind': 'red', 'dir': 'round2/Red_Enemies/' + n},
                    'attacks': [{'strip': 'punch', 'reach': 56, 'damage': 1}, {'strip': 'special', 'reach': 72, 'damage': 2}]}
# Who is fought where, by the script: Thunder in the Iron Basin (he is shut in, not killed); Rain at the altar;
# Lo Pan in the Hall; Thunder bursting; Lightning in the shaft. Attack strips are the cast pack's.
# Hit points, damage, reach and speed are mine: the cast pack ships "no hitboxes or gameplay scripts".
# Hit points allow for the partner, and in the second descent for Egg and five fighters as well.
# high = the painted effect is at head height, so ducking avoids it.
BOSSES = [
    {'room': 'N05', 'id': 'thunder', 'name': 'Thunder', 'hp': 18, 'speed': 80,
     'attacks': [{'strip': 'curved_knives', 'reach': 78, 'damage': 2}]},
    {'room': 'J1', 'id': 'rain', 'name': 'Rain', 'hp': 30, 'speed': 95,
     'attacks': [{'strip': 'sword', 'reach': 84, 'damage': 2}, {'strip': 'rakes', 'reach': 72, 'damage': 1}]},
    {'room': 'J3', 'id': 'lo_pan_sorcerer', 'name': 'Lo Pan', 'hp': 40, 'speed': 70,
     'attacks': [{'strip': 'eye_beam', 'reach': 96, 'damage': 2, 'high': True}, {'strip': 'knife_throw', 'reach': 96, 'damage': 2}]},
    {'room': 'K1', 'id': 'thunder', 'name': 'Thunder', 'hp': 34, 'speed': 80, 'defeat_strip': 'burst',
     'attacks': [{'strip': 'curved_knives', 'reach': 78, 'damage': 2}]},
    {'room': 'K3', 'id': 'lightning', 'name': 'Lightning', 'hp': 30, 'speed': 100,
     'attacks': [{'strip': 'lightning_bolt', 'reach': 96, 'damage': 2, 'high': True}, {'strip': 'piercers', 'reach': 82, 'damage': 1}]},
]
# People who stand in a room and are not fought. Script: the old man receives them in the Hall, before the monitors.
PEOPLE = [{'room': 'B2', 'id': 'lo_pan_elder', 'name': 'David Lo Pan', 'x': 420, 'facing': -1}]
# The magic duel (Egg's beam against Lo Pan's, a knight each) plays behind the fight in this room. Script: the wedding.
DUEL_ROOM = 'J1'
# ---------------------------------------------------------------------------------------------

src = json.load(open(os.path.join(SRC, 'locations.json')))
RW, RH = src['room_size']
rooms = {}
for g in src['groups']:
    code = g['code']
    shutil.copy(os.path.join(SRC, g['file']), os.path.join(OUT, 'under/%s.png' % code))
    for sc in g['scenes']:
        west = g['flow'] == 'west'
        d = DOORS.get(sc['key'], {})
        rooms[sc['key']] = {
            'key': sc['key'], 'title': sc['title'], 'art': 'under/%s.png' % code, 'x': sc['rect'][0], 'west': west,
            'ledges': [[p[0], p[1], p[2]] for p in sc['platforms']],          # room pixels, as the pack gives them
            'swim_top': SWIM_ROOMS.get(sc['key'], 0),
            'entry': d.get('entry', {'kind': 'at'}), 'exit': d.get('exit', {'kind': 'edge'}),
            'duel': sc['key'] == DUEL_ROOM}
if os.path.isdir(os.path.join(OUT, 'round2')):
    shutil.rmtree(os.path.join(OUT, 'round2'))
shutil.copytree(ROUND2, os.path.join(OUT, 'round2'))       # the pack, unaltered
for key, n in NEW_ROOMS.items():
    d = DOORS.get(key, {})
    rooms[key] = {'key': key, 'title': n['title'], 'art': 'round2/Rooms/' + n['file'], 'x': 0, 'west': n.get('west', False),
                  'ledges': [], 'swim_top': 0, 'entry': d.get('entry', {'kind': 'at'}), 'exit': d.get('exit', {'kind': 'edge'}),
                  'duel': False}
    if 'open' in n:
        rooms[key]['art_open'] = 'round2/Rooms/' + n['open']      # shown once its way out is reached
for key in rooms:
    rooms[key]['foes'] = FOES.get(key, [])
assert all(k in rooms for k in FOES)
for t in FOE_TYPES.values():
    t['speed'] = round(t['speed'] * FIGURE_SCALE ** 0.5)
    for a in t['attacks']:
        a['reach'] = round(a['reach'] * FIGURE_SCALE)
on_route = [k for c in CHAPTERS.values() for k in c['rooms']]
assert len(on_route) == len(set(on_route)) and all(k in rooms for k in on_route)
assert all(k in rooms for k in DOORS)
for b in BOSSES:
    b['speed'] = round(b['speed'] * FIGURE_SCALE ** 0.5)
    for a in b['attacks']:
        a['reach'] = round(a['reach'] * FIGURE_SCALE)
    b['art'] = {'kind': 'cast'}
    assert b['room'] in on_route

shutil.copy(os.path.join(SWIM, 'Jack_Swim.png'), os.path.join(OUT, 'swim/Jack_Swim.png'))
shutil.copy(os.path.join(SWIM, 'swim.json'), os.path.join(OUT, 'swim/swim.json'))
# The allies pack, unaltered. The per-frame PNGs and the combined party sheets are left out: the sheets hold the same cells.
atlas = json.load(open(os.path.join(ALLIES, 'atlas.json')))
for name in atlas['characters'] + ['Duel']:
    os.makedirs(os.path.join(OUT, 'allies', name), exist_ok=True)
    for f in os.listdir(os.path.join(ALLIES, name)):
        if f.endswith('.png'):
            shutil.copy(os.path.join(ALLIES, name, f), os.path.join(OUT, 'allies', name, f))
for f in ['atlas.json', 'README.md']:
    shutil.copy(os.path.join(ALLIES, f), os.path.join(OUT, 'allies', f))

json.dump({'room': [RW, RH], 'floor_y': FLOOR_Y, 'figure_scale': FIGURE_SCALE, 'rooms': rooms, 'chapters': CHAPTERS,
           'bosses': BOSSES, 'foe_types': FOE_TYPES, 'people': PEOPLE},
          open(os.path.join(OUT, 'data/underworld.json'), 'w'), indent=1, ensure_ascii=False)
for cid, c in CHAPTERS.items():
    print(cid, ' '.join('%s[%s>%s]' % (k, rooms[k]['entry']['kind'], rooms[k]['exit']['kind']) for k in c['rooms']))
print('not played:', sorted(k for k in rooms if k not in on_route))
