"""Armes fictives d'AR WAR, modelisees par code. Chaque constructeur renvoie un dict de pieces animables."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from arlib import *


def shifted(fs, d):
    d = V(d); return [[V(p) + d for p in f] for f in fs]


def grip_hand(parent, M, o=(0, 0, 0), elbow=(7, -36, -19)):
    """Main droite serree sur une poignee, index sur la detente."""
    O = V(o)
    idx = [(2.9, .6, -3.0), (3.0, 4.9, -3.0), (1.9, 7.1, -3.7), (.3, 7.2, -4.0)]
    mid = [(3.1, -.2, -5.0), (3.3, 4.9, -5.6), (1.2, 6.6, -5.9), (-1.7, 5.6, -6.0)]
    rng = [(3.1, -.9, -7.0), (3.2, 4.0, -7.7), (1.2, 5.7, -8.0), (-1.7, 4.7, -8.1)]
    pky = [(2.9, -1.7, -8.8), (2.9, 2.9, -9.6), (1.1, 4.5, -9.9), (-1.4, 3.7, -10.0)]
    th = [(.3, -3.2, -4.4), (-2.2, -.6, -3.2), (-2.75, 2.9, -2.7), (-2.6, 5.4, -2.6)]
    return hand('RH', parent, M, O + V((2.4, -7.2, -8.2)), O + V(elbow), shifted([idx, mid, rng, pky], O), shifted([th], O)[0])


def support_hand(parent, M):
    """Main gauche en soutien autour de la main droite (pistolet)."""
    f = [[(-4.2, 3.0, -5.0), (-3.4, 8.0, -5.3), (-.6, 9.3, -5.4), (2.6, 8.0, -5.4)],
         [(-4.5, 2.2, -6.9), (-3.6, 7.3, -7.4), (-.6, 8.4, -7.5), (2.8, 7.0, -7.5)],
         [(-4.4, 1.2, -8.8), (-3.4, 6.0, -9.4), (-.5, 7.2, -9.5), (2.7, 5.8, -9.5)],
         [(-4.0, .1, -10.4), (-3.0, 4.6, -11.1), (-.4, 5.8, -11.2), (2.2, 4.8, -11.1)]]
    th = [(-3.4, -.8, -5.6), (-3.8, 2.6, -4.0), (-3.5, 6.2, -3.4), (-2.9, 9.0, -3.1)]
    return hand('LH', parent, M, (-5.4, -5.2, -9.6), (-17, -33, -23), f, th)


def fore_hand(parent, M, y=30, z=-3.2, hw=2.6, elbow=(-19, -6, -21)):
    """Main gauche sous le garde-main (fusils), pouce sur le cote gauche."""
    f = [[(-2.0, y + 3.6, z - 2.7), (hw + .6, y + 4.6, z - 2.2), (hw + 1.1, y + 4.7, z + .6), (hw + .2, y + 4.6, z + 2.5)],
         [(-2.0, y + 1.5, z - 2.9), (hw + .7, y + 2.4, z - 2.4), (hw + 1.2, y + 2.5, z + .6), (hw + .3, y + 2.5, z + 2.6)],
         [(-2.0, y - .6, z - 2.9), (hw + .6, y + .2, z - 2.4), (hw + 1.1, y + .3, z + .4), (hw + .2, y + .3, z + 2.3)],
         [(-1.9, y - 2.6, z - 2.7), (hw + .3, y - 1.9, z - 2.3), (hw + .8, y - 1.8, z + .2), (hw, y - 1.8, z + 1.9)]]
    th = [(-3.4, y - 1.8, z - 2.2), (-hw - 1.5, y + 1.2, z - .2), (-hw - 1.3, y + 4.4, z + 1.2), (-hw - .9, y + 6.8, z + 1.9)]
    return hand('LH', parent, M, (-5.0, y - 6.5, z - 5.4), (elbow[0], y - 6.5 + elbow[1] - 22, z + elbow[2]), f, th, plate_dir=(-.6, -.2, -1))


# ------------------------------------------------------------------ pistolet
def pistol(M, hands=True):
    root = empty('root'); slide = empty('slide', root); mag = empty('mag', root)
    # glissiere
    prof = [(0, -1.15), (0, 1.0), (.35, 1.55), (17.9, 1.55), (18.7, .9), (18.7, -1.15)]
    s = extrude('sl', prof, 2.7, M['steel'], slide, bevel=.42, seg=4)
    cs = []
    for i in range(7):
        for sx in (-1, 1): cs.append(box('c', (.34, .30, 2.3), (sx * 1.38, .75 + i * .62, .15), None, slide, 0, rot=(-12, 0, 0)))
    for i in range(5):
        for sx in (-1, 1): cs.append(box('c', (.30, .30, 1.9), (sx * 1.38, 14.2 + i * .62, .2), None, slide, 0, rot=(-12, 0, 0)))
    cs.append(box('port', (2.4, 4.6, 1.8), (.75, 8.6, 1.3), None, slide, 0))
    for i in range(3): cs.append(box('win', (4, 1.7, .55), (0, 11.9 + i * 2.2 - 0, .95), None, slide, 0) if i == 9 else box('win', (.5, .5, .5), (0, 200, 0), None, slide, 0))
    cut(s, cs)
    cyl('barrel', .78, 18.2, (0, 9.9, .25), M['bright'], root); tube('crown', .8, .46, .8, (0, 19.0, .25), M['bright'], root)
    cyl('bore', .45, .3, (0, 19.1, .25), M['rubber'], root)
    box('chamber', (1.75, 4.5, 1.5), (0, 8.6, .55), M['bright'], root, .15)
    box('back', (1.9, .16, 1.9), (0, -.05, -.05), M['polymer'], slide, .2)
    # viseur point rouge compact sur la glissiere
    fr = extrude('opt', [(2.1, 1.5), (2.1, 2.2), (5.0, 2.2), (6.0, 2.2), (6.0, 1.5)], 2.5, M['polymer'], slide, bevel=.15)
    win = box('optw', (2.75, .75, 2.5), (0, 5.4, 3.15), M['polymer'], slide, .32, seg=5)
    cut(win, [box('c', (2.2, 3, 1.85), (0, 5.4, 3.2), None, slide, 0)])
    win.modifiers['bev'].width = .16
    box('lens', (2.2, .1, 1.85), (0, 5.45, 3.2), glass('lens', (.35, .6, .75), .10), slide, .02)
    box('btn', (.35, .8, .5), (-1.32, 3.6, 1.9), M['rubber'], slide, .1)
    # visee mecanique
    r = box('rs', (2.1, .75, .85), (0, .95, 1.85), M['steel'], slide, .08); cut(r, [box('c', (.62, 2, 1), (0, .95, 2.15), None, slide, 0)])
    for sx in (-.68, .68): cyl('dot', .16, .1, (sx, .55, 1.95), M['tritium'], slide, bevel=0)
    # carcasse
    f = extrude('frame', [(-.6, -1.25), (18.0, -1.25), (18.0, -2.9), (11.2, -3.1), (6.1, -3.2), (5.6, -4.0), (3.9, -11.6), (-2.0, -11.9), (-.4, -5.4), (-1.3, -3.4), (-1.7, -1.9)],
                2.6, M['polymer'], root, bevel=.55, seg=5)
    for i in range(3): box('rs', (2.0, .5, .3), (0, 13.6 + i * 1.3, -3.0), M['polymer'], root, .06)
    lt = extrude('lamp', [(11.6, -3.1), (11.9, -5.2), (18.6, -5.2), (19.2, -4.4), (19.2, -3.1)], 2.4, M['polymer'], root, bevel=.3)
    tube('lampr', 1.12, .85, 1.0, (0, 19.4, -4.1), M['steel'], root); cyl('lampg', .86, .1, (0, 19.5, -4.1), M['bright'], root)
    guard = [(5.4, -3.0), (5.2, -5.9), (6.2, -6.6), (9.9, -6.4), (11.0, -5.2), (11.4, -3.0), (10.6, -3.0), (10.3, -5.0), (9.5, -5.7), (6.5, -5.8), (6.0, -5.2), (6.1, -3.0)]
    extrude('tg', guard, 1.25, M['polymer'], root, bevel=.2)
    extrude('trig', [(7.0, -2.8), (6.9, -4.0), (7.6, -5.5), (8.1, -5.4), (7.7, -4.0), (8.1, -2.8)], .75, M['orange'], root, bevel=.15)
    for sx in (-1, 1):
        extrude('gp', [(4.6, -4.4), (3.4, -10.8), (-1.2, -11.1), (0.1, -5.4)], .3, M['rubber'], root, bevel=.12, x=sx * 1.36)
    box('rel', (.5, 2.4, .5), (-1.4, 9.4, -1.75), M['steel'], root, .15); box('rel2', (.45, 1.1, 1.0), (-1.4, 5.0, -4.6), M['orange'], root, .15)
    # chargeur
    m = extrude('magb', [(3.4, -3.5), (1.9, -12.0), (-1.5, -12.2), (.2, -3.8)], 1.9, M['steel'], mag, bevel=.2)
    extrude('magp', [(2.6, -11.8), (2.5, -13.0), (-2.4, -13.1), (-2.1, -11.9)], 2.7, M['orange'], mag, bevel=.25)
    for i in range(3): cyl('rnd', .48, 2.6, (0, 1.9, -3.2 - i * .9), M['brass'], mag, bevel=.1)
    P = dict(root=root, slide=slide, mag=mag, kind='pistol', sight=(0, 5.4, 3.2), muzzle=(0, 19.4, .25), mag_axis=(0, -.18, -1))
    if hands: P['RH'] = grip_hand(root, M); P['LH'] = support_hand(root, M)
    return P


# ------------------------------------------------------------------ fusils
def red_dot(M, parent, y, z):
    box('rdb', (2.9, 6.2, 1.1), (0, y, z + .55), M['polymer'], parent, .2)
    w = extrude('rdh', [(y - 2.9, z + 1.0), (y - 2.9, z + 2.2), (y - 1.4, z + 5.2), (y + 2.6, z + 5.2), (y + 3.1, z + 4.6), (y + 3.1, z + 1.0)], 4.1, M['polymer'], parent, bevel=.35, seg=4)
    cut(w, [box('c', (3.15, 20, 3.1), (0, y, z + 3.2), None, parent, 0)]); w.modifiers['bev'].width = .16
    for yy in (y - 1.3, y + 2.6): box('gl', (3.15, .1, 3.1), (0, yy, z + 3.2), glass('gl', (.35, .6, .75), .07), parent, .02)
    cyl('kn', .75, .7, (2.35, y + .3, z + 1.7), M['steel'], parent, axis='X')
    for i in range(2): box('bt', (.3, .9, .6), (-2.1, y - .6 + i * 1.6, z + 1.6), M['orange' if i else 'rubber'], parent, .12)
    return (0, y, z + 3.2)


def rifle_core(M, acc, sniper=False):
    root = empty('root'); slide = empty('slide', root); mag = empty('mag', root)
    # boitier superieur
    up = extrude('upper', [(-1.5, -.9), (-1.5, 1.5), (-.6, 2.15), (17.8, 2.15), (18.6, 1.5), (18.6, -.9)], 3.5, M['steel'] if sniper else M['polymer'], root, bevel=.45, seg=4)
    cut(up, [box('c', (1.6, 6.2, 1.6), (1.6, 9.2, .5), None, root, 0)])
    box('boltc', (1.0, 5.9, 1.3), (1.0, 9.2, .5), M['bright'], slide, .15)
    low = extrude('lower', [(-1.5, -.9), (18.2, -.9), (18.2, -4.4), (10.9, -4.9), (10.4, -3.6), (5.4, -3.4), (4.6, -4.4), (-1.0, -3.8), (-1.9, -2.6)], 2.9, acc, root, bevel=.4, seg=4)
    extrude('well', [(10.7, -3.2), (10.6, -6.6), (18.3, -5.9), (18.4, -3.2)], 3.3, acc, root, bevel=.35, seg=4)
    extrude('grip', [(5.3, -3.2), (4.7, -5.0), (2.9, -11.4), (-2.4, -11.6), (-.5, -5.2), (-1.3, -3.4)], 2.7, M['rubber'], root, bevel=.7, seg=5)
    extrude('tg', [(5.0, -3.3), (5.0, -6.2), (6.0, -6.7), (9.9, -6.7), (10.8, -6.0), (10.8, -4.4), (10.2, -4.4), (10.1, -5.7), (9.6, -6.05), (6.2, -6.05), (5.7, -5.6), (5.7, -3.3)], 1.2, M['polymer'], root, bevel=.16)
    extrude('trig', [(7.0, -3.0), (6.9, -4.2), (7.6, -5.6), (8.1, -5.5), (7.7, -4.2), (8.1, -3.0)], .75, M['orange'], root, bevel=.15)
    for y, z in ((1.0, -2.4), (9.6, -1.9), (17.0, -2.6)):
        for sx in (-1, 1): cyl('pin', .36, .2, (sx * 1.5, y, z), M['steel'], root, axis='X', bevel=.05)
    box('sel', (.4, 1.9, .55), (-1.65, 3.0, -1.9), M['steel'], root, .15, rot=(25, 0, 0)); box('boltrel', (.4, 1.2, 1.7), (-1.65, 12.4, -1.8), M['steel'], root, .15)
    # tube et crosse (sous la camera)
    cyl('buf', 1.5, 12, (0, -7, .3), M['steel'], root)
    extrude('stock', [(-9, 1.6), (-24, 1.9), (-24.6, -8.6), (-22.6, -8.8), (-18.0, -3.4), (-9, -2.2)], 3.1, M['polymer'], root, bevel=.7, seg=4)
    return root, slide, mag


def rifle(M, hands=True):
    acc = M['polymer']; root, slide, mag = rifle_core(M, acc)
    rail('rl', -1.2, 45, 2.35, 2.1, M['steel'], root)
    box('ch', (3.7, 1.2, .6), (0, -1.7, 1.75), M['steel'], slide, .2)
    # garde-main ajoure
    hg = extrude('hg', [(18.6, -2.5), (18.6, 1.6), (19.0, 2.1), (45.2, 2.1), (45.8, 1.5), (45.8, -2.0), (45.0, -2.5)], 4.0, M['fde'], root, bevel=.75, seg=4)
    cs = []
    for i in range(5):
        for sx in (-1, 1): cs.append(box('c', (1.2, 3.6, 1.1), (sx * 2.1, 21.8 + i * 5.0, -.1), None, root, 0))
    cut(hg, cs)
    box('inner', (2.7, 26.5, 2.7), (0, 32, -.2), M['rubber'], root, .3)
    cyl('brl', .85, 12, (0, 50.5, -.1), M['steel'], root); cyl('gb', 1.15, 2.4, (0, 48, -.1), M['steel'], root)
    mb = cyl('mz', 1.25, 5.4, (0, 57.6, -.1), M['steel'], root, bevel=.12)
    cut(mb, [box('c', (4, .7, 1.1), (0, 56.2 + i * 1.3, .15), None, root, 0) for i in range(3)])
    # chargeur courbe
    prof = [(11.2, -3.6), (17.9, -3.6), (18.3, -8.0), (19.4, -12.6), (21.2, -17.2), (15.2, -19.2), (13.2, -14.2), (11.8, -9.0)]
    mg = extrude('mg', prof, 2.35, M['fde'], mag, bevel=.35, seg=4)
    for k in range(4):
        t = k / 4; box('rib', (2.6, 5.2, .35), (0, 15.2 + t * 2.4, -7.6 - t * 9), M['fde'], mag, .1, rot=(-8 - 12 * t, 0, 0))
    box('mb', (2.8, 7.0, .9), (0, 18.3, -18.4), M['orange'], mag, .3, rot=(-18, 0, 0))
    for i in range(3): cyl('rnd', .5, 4.8, (0, 14.4, -3.5 - i * .8), M['brass'], mag, bevel=.1)
    s = red_dot(M, root, 8.6, 2.75)
    # visee avant repliee + lampe
    box('fs', (1.8, 2.4, .7), (0, 42.6, 3.2), M['polymer'], root, .2)
    cyl('lamp', 1.15, 7.5, (2.9, 41.0, 1.6), M['polymer'], root); tube('lampr', 1.35, 1.0, 1.4, (2.9, 45.0, 1.6), M['steel'], root)
    P = dict(root=root, slide=slide, mag=mag, kind='rifle', sight=s, muzzle=(0, 60.4, -.1), mag_axis=(0, -.12, -1))
    if hands:
        P['RH'] = grip_hand(root, M, (0, 0, -.6), elbow=(12, -34, -22)); P['LH'] = fore_hand(root, M, 31, -1.6, 2.1)
    return P


def sniper(M, hands=True):
    root, slide, mag = rifle_core(M, M['fde'], True)
    rail('rl', -1.2, 24, 2.35, 2.1, M['steel'], root)
    hg = extrude('hg', [(18.6, -3.0), (18.6, 1.0), (19.2, 1.5), (44.2, 1.0), (45, .4), (45, -1.8), (44, -2.6)], 4.2, M['fde'], root, bevel=.8, seg=4)
    cut(hg, [box('c', (1.2, 5.2, .9), (sx * 2.2, 23.5 + i * 7.2, -.6), None, root, 0) for i in range(3) for sx in (-1, 1)])
    brl = cyl('brl', 1.15, 46, (0, 58, .4), M['steel'], root, r2=.9)
    for k in range(6):
        a = k * math.pi / 3; cut(brl, [cyl('c', .22, 34, (1.18 * math.cos(a), 62, .4 + 1.18 * math.sin(a)), None, root, bevel=0)])
    mb = box('mz', (3.2, 6.2, 2.3), (0, 83, .4), M['steel'], root, .35); cut(mb, [box('c', (5, .9, 1.3), (0, 81.4 + i * 1.6, .4), None, root, 0) for i in range(3)])
    # culasse a levier
    cyl('bs', .95, 7, (0, -2.0, .6), M['bright'], slide); cyl('bh', .42, 5.2, (3.2, 1.6, -.6), M['bright'], slide, axis='X', rot=(0, 28, 0)); cyl('bk', .95, 2.2, (5.9, 1.6, -2.0), M['rubber'], slide, axis='X', rot=(0, 28, 0), bevel=.3)
    # lunette
    z = 6.2
    cyl('sc', 1.7, 24, (0, 9, z), M['polymer'], root); cyl('sco', 2.0, 5, (0, 21.5, z), M['polymer'], root, r2=3.0); tube('scf', 3.05, 2.7, 6.5, (0, 27, z), M['polymer'], root)
    cyl('scl', 2.72, .2, (0, 29.2, z), glass('scl', (.25, .15, .5), .75), root)
    cyl('sce', 2.4, 6.5, (0, -4.2, z), M['polymer'], root); tube('scr', 2.65, 2.0, 1.2, (0, -7.4, z), M['rubber'], root, .2); cyl('sceg', 2.02, .2, (0, -7.3, z), glass('sceg', (.05, .08, .14), .95), root)
    for y in (-.6, 1.0): tube('knurl', 2.0, 1.6, .9, (0, y, z), M['rubber'], root, .12, 24)
    cyl('t1', 1.25, 2.4, (0, 9.4, z + 2.5), M['polymer'], root, axis='Z', bevel=.15); cyl('t1o', 1.28, .35, (0, 9.4, z + 1.9), M['orange'], root, axis='Z'); cyl('t2', 1.2, 2.2, (2.5, 9.4, z), M['polymer'], root, axis='X', bevel=.15)
    for y in (3.6, 15.4):
        box('mt', (2.4, 2.2, 2.4), (0, y, 3.9), M['steel'], root, .2); tube('mr', 2.2, 1.7, 2.2, (0, y, z), M['steel'], root, .15)
    extrude('mgp', [(11.2, -3.6), (17.9, -3.6), (18.3, -11.2), (11.6, -11.6)], 2.35, M['polymer'], mag, bevel=.3); box('mb', (2.8, 7.4, .9), (0, 15.0, -11.6), M['orange'], mag, .3, rot=(3, 0, 0))
    for i in range(3): cyl('rnd', .55, 5.6, (0, 14.4, -3.5 - i * .8), M['brass'], mag, bevel=.1)
    P = dict(root=root, slide=slide, mag=mag, kind='sniper', sight=(0, -7.4, z), muzzle=(0, 86.4, .4), mag_axis=(0, -.04, -1))
    if hands:
        P['RH'] = grip_hand(root, M, (0, 0, -.6), elbow=(12, -34, -22)); P['LH'] = fore_hand(root, M, 29, -2.0, 2.2)
    return P


def smg(M, hands=True):
    """Pistolet-mitrailleur : court, garde-main perfore, chargeur droit et fin."""
    root, slide, mag = rifle_core(M, M['polymer'], True)
    rail('rl', -1.2, 27, 2.35, 2.1, M['steel'], root)
    box('ch', (3.7, 1.2, .6), (0, -1.7, 1.75), M['steel'], slide, .2)
    hg = cyl('hg', 2.35, 13.6, (0, 25.4, -.2), M['steel'], root, bevel=.3)
    cs = []
    for i in range(4):
        for k in range(6):
            a = k * math.pi / 3 + (i % 2) * math.pi / 6; cs.append(cyl('c', .62, 3, (2.3 * math.cos(a), 21.2 + i * 2.9, -.2 + 2.3 * math.sin(a)), None, root, axis='X', bevel=0, rot=(0, -math.degrees(a), 0)))
    cut(hg, cs)
    cyl('inner', 1.35, 13, (0, 25.4, -.2), M['rubber'], root); tube('ring', 2.5, 1.0, 1.1, (0, 32.4, -.2), M['orange'], root, .15)
    cyl('brl', .8, 6, (0, 35.4, -.2), M['steel'], root)
    mb = cyl('mz', 1.35, 5.6, (0, 40.4, -.2), M['steel'], root, bevel=.15); cut(mb, [box('c', (4, .6, 1.0), (0, 39.2 + i * 1.25, .1), None, root, 0) for i in range(3)])
    # chargeur droit, etroit
    extrude('mg', [(12.0, -3.6), (16.9, -3.6), (18.4, -20.5), (13.7, -21.0)], 2.0, M['steel'], mag, bevel=.3, seg=4)
    for k in range(5): box('win', (2.15, .5, 1.0), (0, 14.9 + k * .27, -8.6 - k * 2.2), M['brass'], mag, .12, rot=(-5, 0, 0))
    box('mb', (2.6, 5.6, 1.0), (0, 16.1, -20.9), M['orange'], mag, .3, rot=(-6, 0, 0))
    for i in range(3): cyl('rnd', .48, 2.8, (0, 14.4, -3.5 - i * .8), M['brass'], mag, bevel=.1)
    s = red_dot(M, root, 8.6, 2.75)
    P = dict(root=root, slide=slide, mag=mag, kind='smg', sight=s, muzzle=(0, 43.4, -.2), mag_axis=(0, -.08, -1))
    if hands:
        P['RH'] = grip_hand(root, M, (0, 0, -.6), elbow=(12, -34, -22)); P['LH'] = fore_hand(root, M, 26, -1.9, 2.3)
    return P


def shotgun(M, hands=True):
    """Fusil a pompe a chargeur : canon et tube superposes, pompe en bois qui coulisse avec la main gauche."""
    wood = mat('wood', (.155, .058, .020), 0, .42, bump=.18, bump_scale=5, wear=.15, wear_color=(.32, .17, .08), col_var=.45, coat=.35)
    root, slide, mag = rifle_core(M, M['steel'], True)
    rail('rl', -1.2, 17, 2.35, 2.1, M['steel'], root)
    cyl('brl', 1.22, 46, (0, 41, .75), M['steel'], root, bevel=.12); cyl('bore', .92, .3, (0, 64.0, .75), M['rubber'], root); tube('crown', 1.24, .92, .6, (0, 63.9, .75), M['bright'], root)
    # bouclier thermique ajoure
    sh = extrude('shield', [(19.2, 1.4), (19.2, 2.15), (44, 2.15), (44.6, 1.6), (44.6, 1.4)], 2.9, M['steel'], root, bevel=.3, seg=4)
    cut(sh, [box('c', (.75, 2.2, 3), (sx * .72, 22 + i * 3.4, 2), None, root, 0) for i in range(7) for sx in (-1, 1)])
    cyl('tube', 1.12, 37, (0, 36.5, -1.75), M['steel'], root); cyl('cap', 1.3, 2.2, (0, 55.6, -1.75), M['steel'], root, bevel=.3); box('band', (1.2, 1.5, 4.6), (0, 51.5, -.5), M['steel'], root, .3)
    cyl('bead', .32, .5, (0, 62.6, 2.2), M['orange'], root, axis='Z', bevel=.1)
    # pompe
    pump = extrude('pump', [(25.2, -3.7), (25.0, -.6), (25.8, .1), (40.4, .1), (41.4, -.8), (41.0, -3.5), (39.8, -4.1), (26.4, -4.2)], 4.3, wood, slide, bevel=.95, seg=6)
    cut(pump, [box('c', (.5, .62, 2.7), (sx * 2.2, 28 + i * 1.35, -2.0), None, slide, 0) for i in range(8) for sx in (-1, 1)])
    for sx in (-1, 1): box('bar', (.28, 12, .8), (sx * 1.35, 20.5, -1.7), M['bright'], slide, .08)
    # chargeur large
    extrude('mg', [(11.0, -3.6), (18.0, -3.6), (18.7, -14.8), (11.9, -15.3)], 2.75, M['polymer'], mag, bevel=.4, seg=4)
    for k in range(3): box('rib', (3.0, 5.6, .4), (0, 15.0 + k * .2, -7.4 - k * 2.4), M['polymer'], mag, .12, rot=(-3, 0, 0))
    box('mb', (3.2, 7.6, 1.0), (0, 15.3, -15.1), M['orange'], mag, .3, rot=(-4, 0, 0))
    red = mat('hull', (.42, .02, .015), 0, .4)
    for i in range(2): cyl('rnd', .95, 4.6, (0, 14.9, -3.3 - i * 1.7), red, mag, bevel=.1); cyl('rndb', .98, 1.2, (0, 12.4, -3.3 - i * 1.7), M['brass'], mag, bevel=.1)
    s = red_dot(M, root, 8.6, 2.75)
    P = dict(root=root, slide=slide, mag=mag, kind='shotgun', sight=s, muzzle=(0, 64.6, .75), mag_axis=(0, -.06, -1))
    if hands:
        P['RH'] = grip_hand(root, M, (0, 0, -.6), elbow=(12, -34, -22)); P['LH'] = fore_hand(root, M, 33, -2.2, 2.35)
    return P


BUILD = dict(pistol=pistol, rifle=rifle, sniper=sniper, smg=smg, shotgun=shotgun)
