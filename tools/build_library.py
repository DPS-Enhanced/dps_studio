#!/usr/bin/env python3
"""Builds html/library.json: every placeable model Studio offers, sorted into themes.

Run on hv (never on the VM). Inputs:
  1. the game's spawnable object list (ObjectList.ini, one model name per line)
  2. a list of every streamed .ydr path on the live tree (find ... -name '*.ydr' under /stream/)
Output: {"groups": [{"key", "label", "items": [[model, source], ...]}], "count": n}
The game client later drops any name it cannot spawn, so a stale entry never shows.

To add a few new packs without a full rebuild:
  build_library.py --add html/library.json <ydr path list> <pack> [<pack> ...]
To add single models, one per line as "model source d" (d: dressing a room, -: these rules decide):
  build_library.py --names html/library.json <list>
"""
import json, os, re, sys, collections

THEMES = [  # (key, label, words) first match wins; words are matched inside the model name
    ('lighting', 'Lighting', ['chandel', 'lamp', 'light', 'pendant', 'ceiling', 'lantern', 'candle', 'neon', 'bulb', 'sconce', 'spotl', 'floodl', 'torch', 'fairyl', 'strobe', 'led_', 'glow']),
    ('seating', 'Seating', ['sofa', 'couch', 'chair', 'stool', 'seat', 'bench', 'armch', 'recliner', 'ottoman', 'pouf', 'beanbag']),
    ('tables', 'Tables and desks', ['table', 'desk', 'counter', 'podium', 'lectern']),
    ('beds', 'Beds', ['bed', 'mattress', 'bunk', 'cot_', 'crib']),
    ('storage', 'Storage and shelves', ['shelf', 'shelv', 'cabinet', 'drawer', 'wardrobe', 'locker', 'rack', 'dresser', 'cupboard', 'bookcase', 'safe', 'crate', 'box', 'chest', 'trunk', 'bin_', 'basket']),
    ('kitchen', 'Kitchen and food', ['fridge', 'oven', 'cooker', 'microwave', 'sink', 'kettle', 'toaster', 'kitchen', 'coffee', 'dish', 'plate', 'cup', 'mug', 'pan_', 'pot_', 'food', 'pizza', 'burger', 'fruit', 'bread', 'cake', 'donut', 'cereal', 'can_', 'soda', 'cutlery', 'fork', 'knife', 'spoon', 'blender', 'grill', 'bbq']),
    ('bathroom', 'Bathroom', ['toilet', 'shower', 'bath', 'towel', 'basin', 'soap', 'loo', 'urinal', 'tooth']),
    ('bar', 'Bar and club', ['bar_', 'bottle', 'glass', 'beer', 'wine', 'whisk', 'vodka', 'champ', 'cocktail', 'shot_', 'dj_', 'club', 'decks', 'pool_table', 'poker', 'casino', 'slot', 'dart', 'jukebox', 'keg', 'booze']),
    ('electronics', 'Electronics', ['tv', 'monitor', 'screen', 'laptop', 'computer', 'pc_', 'phone', 'speaker', 'radio', 'console', 'keyboard', 'printer', 'projector', 'camera', 'cctv', 'server', 'router', 'tablet', 'arcade', 'game']),
    ('office', 'Office', ['office', 'file', 'folder', 'paper', 'whiteboard', 'board', 'binder', 'clipboard', 'stapler', 'pen_', 'notepad', 'book']),
    ('decor', 'Decor and art', ['art', 'paint', 'picture', 'frame', 'poster', 'statue', 'vase', 'sculpt', 'clock', 'mirror', 'trophy', 'rug', 'carpet', 'mat_', 'curtain', 'blind', 'cushion', 'pillow', 'ornament', 'decor', 'photo', 'canvas', 'banner', 'flag', 'mural', 'bust', 'figure', 'doll', 'toy', 'teddy']),
    ('plants', 'Plants and garden', ['plant', 'flower', 'tree', 'bush', 'fern', 'palm', 'cactus', 'hedge', 'grass', 'shrub', 'ivy', 'garden', 'planter', 'weed_pot']),
    ('gym', 'Gym and sport', ['gym', 'weight', 'dumbbell', 'barbell', 'treadmill', 'punch', 'yoga', 'bike_ex', 'golf', 'tennis', 'basket', 'ball']),
    ('crime', 'Crime and work', ['drug', 'weed', 'coke', 'meth', 'cash', 'money', 'gold', 'bag', 'tool', 'drill', 'saw', 'hammer', 'wrench', 'ladder', 'barrel', 'gas', 'fuel', 'tyre', 'tire', 'engine', 'car_part', 'workbench', 'weld', 'lab_', 'scale', 'press']),
    ('street', 'Street and outdoor', ['barrier', 'cone', 'fence', 'sign', 'bollard', 'umbrella', 'parasol', 'tent', 'bench', 'post', 'pole', 'hydrant', 'dumpster', 'skip', 'rubbish', 'trash', 'litter', 'pallet', 'road', 'traffic', 'wall', 'gate', 'door', 'window']),
]
NOISE = re.compile(r'(^|_)(s?lod\d*|lod_|slod|proxy|shadow|occl|col|emissive|dec|decal|decals|ovly|overlay|detail|reflect|refl|mirror_proxy|milo|ref)(_|\d|$)')
NOISE2 = re.compile(r'(proxy|occluder|_l\d$|_lod\d*$|lod$)')

STREAM = ('stream', 'stream_enhanced')   # the second is where GTAV Enhanced files live

BAD = ('doorframe', 'windowframe', 'flight', 'lighthouse', 'highlight', 'slight', 'sled', 'partic', 'party', 'cart', 'start', 'dart_', 'depart', 'smart', 'heart', 'quart')

def theme_of(name):
    """Match on word starts inside the name: 'prop_sofa_01' and 'apa_mp_h_stn_sofacorn' are seating,
    'prop_cart' is not art. Words of 3 letters or less must be a whole token."""
    toks = [t for t in re.split(r'[_0-9]+', name) if t]
    for key, label, words in THEMES:
        for w in words:
            w = w.strip('_')
            for t in toks:
                if len(w) <= 3:
                    hit = t == w or t == w + 's'
                else:
                    hit = t.startswith(w) or (len(w) >= 5 and w in t)
                if hit and not any(b in t for b in BAD):
                    return key
    return None

# Decorate = pieces for dressing a room. Build = pieces for building the world (barriers,
# crates, signs, trees, industry, map parts). Studio's Place tab opens on Decorate.
DECOR_THEMES = {'lighting', 'seating', 'tables', 'beds', 'storage', 'kitchen', 'bathroom', 'bar', 'electronics', 'office', 'decor', 'plants', 'gym'}
INTERIOR_SETS = re.compile(r'^(apa_mp_h_|apa_prop_|ex_mp_h_|ex_prop_|ex_office|bkr_prop_clubhouse|bkr_prop_biker_(ceiling|pendant|chair|bar|table|sofa|lamp|jukebox|pool|dart|tv|laptop)|imp_prop_impexp_(sofa|table|chair|coffee|lamp|tv|desk|shelf|rack|art|plant)|sf_mp_h_|sf_prop_sf_|ch_prop_ch_|vw_prop_|h4_prop_h4_|xm3_prop_|m2[345]_\d_prop_|v_res_|v_ret_|v_club_|v_corp_|v_med_|v_ilev_|hei_heist_|hei_prop_hei_|ba_prop_|gr_prop_gr_|tr_prop_|reh_prop_|sum_prop_|prop_)')
NOT_DECOR = re.compile(r'(mesh|wall|floor|shell|detail|frame|window|door|stair|pipe|cable|wire|beam|pillar|shadow|roof|plinth|debris|rubble|trim|skirting|decal|'
                       r'truck|carrier|dock|race|runway|street|traffic|road|flood|construct|work_|mine|farm|military|heli|plane|boat|ship|snow|target|'
                       r'trolly|trolley|pallet|skip|dumpster|barrier|cone|fence|tree|bush|grass|hedge|weed_|crate|drum|barrel|tyre|tire|engine|'
                       r'_cr$|_ld_|_cs_|prologue|test|dummy|proxy|rail|redlight|phonebox|police|flag_|arena|acid|abattoir|ballistic|inflate|trailr|trailer)')

# Furniture packs whose folder name does not say "prop".
FURNITURE_PACKS = {'prompt_youtool', 'lunaticstudio_promo001', 'murm_dec_pack', 'ac_sth_pack', 'BohoBathroom', 'Coffee', 'quixotic_daybeds', 'quix_coffin_v1'}

# Pieces whose name does not say what they are: the first match gives the theme.
NAMED = [
    (re.compile(r'^4bit_kah_(birch|beech)tree|^4bit_kah_(acacia|aquilegia|bluebells|rhododendron|archwith|panelwith|birdhouse|borderfence)'), 'plants'),
    (re.compile(r'^4bit_kah_(berries|boxberries|bread|candy|cheeseboard|grapes?|vegetables)_?'), 'kitchen'),
    (re.compile(r'^4bit_kah_(rugpicnic|basket|picnicbasket|axe)'), 'decor'),
    (re.compile(r'^boho_bathroom_([1-3]|2[5-7]|[4-6])$'), 'decor'),
    (re.compile(r'^(bar|beachcoffee|coffebag|ground[2-4]?)$'), 'bar'),
    (re.compile(r'^quix_daybed_'), 'seating'),
    (re.compile(r'^ls_quasar_lsea'), 'seating'),
    (re.compile(r'^ls_quasar_(ctal|endt)'), 'tables'),
    (re.compile(r'^ls_quasar_ster'), 'electronics'),
    (re.compile(r'^gcom_dec_pack_wall$'), 'storage'),
    (re.compile(r'^mp_b_lit_'), 'lighting'),
    (re.compile(r'^mp_b_stn_|^mp_b_din_chair'), 'seating'),
    (re.compile(r'^mp_b_(tab|din)_'), 'tables'),
    (re.compile(r'^mp_b_bed_double'), 'beds'),
    (re.compile(r'^mp_b_(str|bed)_'), 'storage'),
    (re.compile(r'^mp_b_acc_plant'), 'plants'),
    (re.compile(r'^mp_b_acc_|_acc_dec_'), 'decor'),
    (re.compile(r'^m26_1_prop_m61_(painting|photoref|oegg|artbook|artpalette|art_|blankcanvas)'), 'decor'),
    (re.compile(r'^kawaiispace_(gamingstation|station)'), 'tables'),
]

def named_theme(n):
    return next((t for rx, t in NAMED if rx.search(n)), None)

def use_of(n, src, theme):
    if theme not in DECOR_THEMES:
        return 'build'
    if src in FURNITURE_PACKS or named_theme(n):
        return 'decorate'
    if NOT_DECOR.search(n):
        return 'build'
    if src == 'Game':
        return 'decorate' if INTERIOR_SETS.match(n) else 'build'
    return 'decorate' if 'prop' in src.lower() else 'build'

def main(objlist, ydrlist, out, root='/opt/fivem/server-data/resources/'):
    items = {}   # model -> (source, is_map)
    for l in open(objlist, encoding='utf-8', errors='ignore'):
        n = l.strip().lower()
        if re.fullmatch(r'[a-z0-9_]+', n) and not NOISE.search(n) and not NOISE2.search(n):
            items.setdefault(n, ('Game', False))
    for l in open(ydrlist, encoding='utf-8', errors='ignore'):
        p = l.strip()
        if not p.startswith(root):
            continue
        parts = p[len(root):].split('/')
        i = next((k for k, s in enumerate(parts) if s in STREAM), None)
        if i is None:
            continue
        res = parts[i - 1]
        is_map = parts[0] == '[maps]'
        n = os.path.splitext(parts[-1])[0].lower()
        if not re.fullmatch(r'[a-z0-9_]+', n) or NOISE.search(n) or NOISE2.search(n) or 'shell' in n:
            continue
        if n not in items or items[n][0] == 'Game':
            items[n] = (res, is_map) if n not in items else items[n]
    groups = collections.OrderedDict((k, {'key': k, 'label': lab, 'items': []}) for k, lab, _ in THEMES)
    groups['other'] = {'key': 'other', 'label': 'Other props', 'items': []}
    groups['mappieces'] = {'key': 'mappieces', 'label': 'Map pieces', 'items': []}
    for n in sorted(items):
        src, is_map = items[n]
        t = named_theme(n) or theme_of(n)
        if t == 'lighting' and src not in FURNITURE_PACKS and src != 'Game' and 'prop' not in src.lower():
            # light parts cut from a map's interior only switch on inside their own room;
            # placed loose they flicker as the camera turns, so they are not offered as lamps
            t = 'mappieces'
        if t is None:
            t = 'mappieces' if is_map else 'other'
        groups[t]['items'].append([n, src, 'd' if use_of(n, src, t) == 'decorate' else 'b'])
    data = {'groups': [g for g in groups.values() if g['items']], 'count': len(items)}
    with open(out, 'w') as f:
        json.dump(data, f, separators=(',', ':'))
    for g in data['groups']:
        d = sum(1 for i in g['items'] if i[2] == 'd')
        print(f"{g['label']:<22} decorate {d:<6} build {len(g['items']) - d}")
    print('total', len(items), 'bytes', os.path.getsize(out))

def add_names(library, listfile):
    """Puts single models in the library. A model that is already there stays as it is."""
    with open(library, encoding='utf-8') as f:
        data = json.load(f)
    groups = {g['key']: g for g in data['groups']}
    have = {i[0].lower() for g in data['groups'] for i in g['items']}
    added = 0
    for l in open(listfile, encoding='utf-8'):
        n, src, use = l.split()
        if n in have:
            continue
        have.add(n)
        t = named_theme(n) or theme_of(n) or ('decor' if use == 'd' else 'other')
        groups[t]['items'].append([n, src, 'd' if use == 'd' or use_of(n, src, t) == 'decorate' else 'b'])
        added += 1
    for g in data['groups']:
        g['items'].sort()
    data['count'] = sum(len(g['items']) for g in data['groups'])
    with open(library, 'w') as f:
        json.dump(data, f, separators=(',', ':'))
    print('added', added, 'total', data['count'])

def add(library, ydrlist, *packs):
    """Puts every model of the named packs in the library. A model that is already there moves to
    where these rules place it. Every other entry stays as it is."""
    with open(library, encoding='utf-8') as f:
        data = json.load(f)
    new = {}
    for l in open(ydrlist, encoding='utf-8', errors='ignore'):
        parts = l.strip().split('/')
        i = next((k for k, s in enumerate(parts) if s in STREAM), None)
        if i and parts[i - 1] in packs and parts[-1].lower().endswith('.ydr'):
            new[os.path.splitext(parts[-1])[0].lower()] = parts[i - 1]
    groups = {g['key']: g for g in data['groups']}
    for g in data['groups']:
        g['items'] = [i for i in g['items'] if i[0] not in new]
    for n, src in new.items():
        t = named_theme(n) or theme_of(n) or 'decor'
        groups[t]['items'].append([n, src, 'd' if use_of(n, src, t) == 'decorate' else 'b'])
        print(f'{src:<24} {n:<44} {groups[t]["label"]}')
    for g in data['groups']:
        g['items'].sort()
    data['count'] = sum(len(g['items']) for g in data['groups'])
    with open(library, 'w') as f:
        json.dump(data, f, separators=(',', ':'))
    print('added or moved', len(new), 'total', data['count'])

if __name__ == '__main__':
    if sys.argv[1:2] == ['--add']:
        add(*sys.argv[2:])
    elif sys.argv[1:2] == ['--names']:
        add_names(*sys.argv[2:])
    else:
        main(*sys.argv[1:4])
