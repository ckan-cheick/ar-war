"""Rend toutes les images du jeu. Usage : blender -b --python render_all.py -- <job> <sortie> [threads] [apercu]"""
import sys, os, json
sys.path.insert(0, os.path.dirname(__file__))
from weapons import *
from bpy_extras.object_utils import world_to_camera_view

A = sys.argv[sys.argv.index('--') + 1:]
JOB, OUT = A[0], A[1]; TH = int(A[2]) if len(A) > 2 else 6; PREV = len(A) > 3 and A[3] == 'apercu'
os.makedirs(OUT, exist_ok=True)

HIP = dict(pistol=((5.2, 25.5, -7.6), (3, -4, 7)), rifle=((8.5, 24, -10.5), (3, -3, 5)), sniper=((8.5, 24, -12.5), (3, -3, 5)), smg=((7.6, 23, -10.0), (3, -4, 6)), shotgun=((8.5, 23, -10.8), (3, -3, 5)))
ADS_D = dict(pistol=30, rifle=17, sniper=9, smg=18, shotgun=17)
LH_TO_MAG = dict(pistol=(1.0, -3.5, -6.0), rifle=(.5, -14.5, -13.0), sniper=(.5, -13.0, -7.5), smg=(.5, -9.5, -15.0), shotgun=(.5, -16.0, -10.0))
TRAVEL = dict(pistol=4.0, rifle=5.0, sniper=8.0, smg=4.0, shotgun=7.0)


def sm(a, b, t):
    t = max(0, min(1, (t - a) / (b - a))); return t * t * (3 - 2 * t)


def pose(P, loc, rot, slide=0, mag=None, lh=None, lh_rot=(0, 0, 0)):
    R = P['root']; R.location = loc; R.rotation_euler = Euler([math.radians(a) for a in rot])
    P['slide'].location = (0, -slide, 0)
    if mag is None: P['mag'].location = (0, 0, 0)
    else: P['mag'].location = mag
    lh = lh or (0, 0, 0)
    if P['kind'] == 'shotgun': lh = (lh[0], lh[1] - slide, lh[2])  # la main tire la pompe
    P['LH'].location = lh; P['LH'].rotation_euler = Euler([math.radians(a) for a in lh_rot])


def L(a, b, t): return tuple(x + (y - x) * t for x, y in zip(a, b))


def frames(P):
    k = P['kind']; hl, hr = HIP[k]; s = P['sight']; al = (-s[0], ADS_D[k] - s[1], -s[2]); ar = (0, 0, 0); T = TRAVEL[k]
    F = {}
    F['hip_0'] = lambda: pose(P, hl, hr)
    for i, (b, r, sl) in enumerate(((1.0, 1.0, 1.0), (.75, .8, .55), (.3, .35, 0))):
        F[f'hip_f{i+1}'] = lambda b=b, r=r, sl=sl: pose(P, (hl[0], hl[1] - 2.4 * b, hl[2] + .5 * b), (hr[0] + 4.2 * r, hr[1] - 1.5 * r, hr[2] + .8 * r), 0 if k in ('sniper', 'shotgun') else T * sl)
    for i, t in enumerate((.28, .6, .86)):
        F[f'ads_t{i+1}'] = lambda t=t: pose(P, L(hl, al, t), L(hr, ar, t))
    if k != 'sniper':
        F['ads_0'] = lambda: pose(P, al, ar)
        for i, (b, sl) in enumerate(((1, 1), (.45, .3))):
            F[f'ads_f{i+1}'] = lambda b=b, sl=sl: pose(P, (al[0], al[1] - 2.0 * b, al[2] + .25 * b), (1.1 * b, 0, 0), 0 if k == 'shotgun' else T * sl)
    if k == 'shotgun':
        for i, sl in enumerate((.45, 1, .55, .08)):
            q = math.sin(math.pi * (i + .7) / 4.4)
            F[f'bolt_{i}'] = lambda sl=sl, q=q: pose(P, (hl[0] - .6 * q, hl[1] - 1.2 * q, hl[2] + 1.2 * q), (hr[0] + 5 * q, hr[1] - 7 * q, hr[2] + 3 * q), T * sl)
    if k == 'sniper':
        for i, sl in enumerate((.35, 1, .6, .1)):
            q = math.sin(math.pi * (i + .7) / 4.4)
            F[f'bolt_{i}'] = lambda sl=sl, q=q: pose(P, (hl[0] - 1.0 * q, hl[1] - 1.0 * q, hl[2] + 1.6 * q), (hr[0] + 5 * q, hr[1] + 16 * q, hr[2] + 4 * q), T * sl)
    N = 18; d = LH_TO_MAG[k]; ax = V(P['mag_axis']).normalized()
    big = k != 'pistol'
    rl = (hl[0] - (3.2 if big else 2.6), hl[1] + (4 if big else 4.5), hl[2] + (4.2 if big else 3.4)); rr = (hr[0] + (14 if big else 17), hr[1] + (24 if big else 30), hr[2] + (13 if big else 16))
    for i in range(N):
        t = (i + 1) / (N + 1)
        def f(t=t):
            u = sm(0, .16, t) * (1 - sm(.84, 1, t))
            jolt = math.exp(-((t - .60) / .028) ** 2)
            loc = L(hl, rl, u); rot = L(hr, rr, u); loc = (loc[0], loc[1], loc[2] + .9 * jolt); rot = (rot[0] + 3 * jolt, rot[1], rot[2])
            # chargeur : tombe, puis revient dans la main gauche
            drop = sm(.13, .27, t); back = sm(.36, .58, t)
            if t < .34: mag = tuple(ax * (34 * drop ** 1.6))
            else:
                q = 1 - back; mag = (-7 * q, -5 * q, (-30 if big else -24) * q)
            go = sm(.12, .30, t); hold = L((-9, -9, -26), d, sm(.36, .58, t)); home = sm(.66, .84, t)
            lh = L((0, 0, 0), (d[0] - 9, d[1] - 9, d[2] - 26), go) if t < .34 else L((d[0] - 9 * (1 - back), d[1] - 9 * (1 - back), d[2] - 26 * (1 - back)), (0, 0, 0), home)
            lr = L((0, 0, 0), (-8, 0, 6), go * (1 - home))
            sl = 0
            if k == 'pistol': sl = T * (sm(.0, .05, t)) * (1 - sm(.70, .74, t))
            elif k == 'shotgun': sl = T * sm(.82, .87, t) * (1 - sm(.89, .95, t))
            elif k in ('rifle', 'smg'): sl = T * (sm(.0, .05, t)) * (1 - sm(.72, .77, t))
            else: sl = T * sm(.66, .72, t) * (1 - sm(.76, .82, t))
            pose(P, loc, rot, sl, mag, lh, lr)
        F[f'rel_{i:02d}'] = f
    return F


def weapon_job(k):
    reset(); M = std_mats(); P = BUILD[k](M); world(1.0); sun((35, 25, 15), 3.6); cam = camera((0, 0, 0), (0, 100, 0), 50, (2000, 900))
    setup_render(12 if PREV else 32, threads=TH); s = bpy.context.scene; meta = {}
    for name, f in frames(P).items():
        if PREV and name not in ('ads_0', 'hip_f1', 'ads_t2', 'bolt_1') and not (name.startswith('rel') and int(name[4:]) % 3 == 1): continue
        f(); s.render.resolution_percentage = 40 if PREV else (72 if name.startswith(('rel', 'bolt', 'ads_t')) else 100)
        bpy.context.view_layer.update(); m = {}
        for key in ('muzzle', 'sight'):
            c = world_to_camera_view(s, cam, P['root'].matrix_world @ V(P[key])); m[key] = [round((c.x - .5) * 2000 / 900, 4), round(.5 - c.y, 4)]
        meta[name] = m; path = os.path.join(OUT, f'{k}_{name}.png')
        if not (os.path.exists(path) and not PREV): render(path)
        json.dump(meta, open(os.path.join(OUT, k + '.json'), 'w'))


def side_job():
    for k in A[4:] or ('pistol', 'rifle', 'sniper', 'smg', 'shotgun'):
        reset(); M = std_mats(); P = BUILD[k](M, hands=False); world(.55); sun((50, 0, -115), 4); sun((60, 0, 60), 3, color=(1, .75, .5))
        if k == 'pistol': camera((-62, 46, 16), (0, 8.4, -4.9), 24, (1400, 700))
        elif k == 'smg': camera((-125, 88, 34), (0, 8, -7.5), 16, (1400, 800))
        elif k == 'shotgun': camera((-150, 105, 40), (0, 20, -2.5), 13.5, (1400, 560))
        elif k == 'rifle': camera((-150, 105, 40), (0, 17, -4.5), 27, (1400, 560))
        else: camera((-165, 120, 45), (0, 28, -1.5), 30, (1400, 560))
        setup_render(48, threads=TH); render(os.path.join(OUT, f'side_{k}.png'))


# ------------------------------------------------------------------ drones
def drone(M, kind):
    r = empty('drone'); heavy = kind == 'heavy'; scout = kind == 'scout'
    body = M['steel'] if heavy else M['polymer']; acc = M['orange'] if scout else M['fde'] if not heavy else M['guard']
    k = 1.25 if heavy else .72 if scout else 1.0
    extrude('b', [(-13 * k, -1), (-11 * k, 3.2), (-3, 5.0), (7 * k, 4.2), (14 * k, .8), (13 * k, -2.6), (4, -4.4), (-9 * k, -3.6)], 11 * k, body, r, bevel=2.0 * k, seg=5)
    extrude('b2', [(-9 * k, 3), (-6, 6.4), (4, 6.2), (9 * k, 2.6)], 6.4 * k, acc, r, bevel=1.1 * k, seg=4)
    for i in range(5): box('v', (5.2 * k, .5, .5), (0, -8 * k + i * 1.4, 5.2 - (4 - i) * .3), M['rubber'], r, .1)
    red = mat('eye', (1, .05, .02), 0, .3, emission=(1, .03, .01) if not scout else (1, .35, .02), emis_strength=5.5)
    tube('er', 2.5 * k, 1.75 * k, 1.6, (0, 13.4 * k, -.5), M['bright'], r); cyl('eye', 1.6 * k, .5, (0, 13.6 * k, -.5), red, r)
    cyl('l', .5, .4, (3.2 * k, 12.2 * k, .5), M['bright'], r); cyl('l', .5, .4, (-3.2 * k, 12.2 * k, .5), M['bright'], r)
    disc = glass('disc', (.03, .03, .035), .22); R = (10.5 if not scout else 7.5) * (1.12 if heavy else 1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = V((sx * (17 if not scout else 12) * (k if heavy else 1), sy * (14 if not scout else 10) * (k if heavy else 1), 3.2)); a = V((sx * 4 * k, sy * 5 * k, 1)); d = c - a
            arm = box('arm', (2.2 * k, d.length, 1.5 * k), (a + c) / 2, body, r, .5); arm.rotation_mode = 'QUATERNION'; arm.rotation_quaternion = d.to_track_quat('Y', 'Z')
            cyl('mot', 1.9 * k, 4.2, c + V((0, 0, .2)), M['steel'], r, axis='Z', bevel=.4); cyl('cap', 1.0, 1.0, c + V((0, 0, 2.7)), M['orange'], r, axis='Z', bevel=.3)
            cyl('disc', R * .93, .08, c + V((0, 0, 2.6)), disc, r, axis='Z', bevel=0)
            for b in range(2):
                bl = box('bl', (R * .9, 1.2, .14), c + V((math.cos(b * math.pi + sx + sy) * R * .45, math.sin(b * math.pi + sx + sy) * R * .45, 2.6)), M['rubber'], r, .05); bl.rotation_euler = (math.radians(8), 0, b * math.pi + sx + sy)
            if not scout:
                g = tube('duct', R, R * .94, 2.6, c + V((0, 0, 2.2)), acc if not heavy else body, r, .2); g.rotation_euler = (math.radians(90), 0, 0)
            cyl('nav', .45, .5, c + V((0, sy * 1.6, -2.2)), red if sy > 0 else M['tritium'], r, axis='Z')
    if scout:
        cyl('charge', 2.3, 9, (0, 1, -5.2), M['orange'], r, bevel=.7); tube('cb', 2.45, 2.2, 1.2, (0, 3, -5.2), M['steel'], r); tube('cb', 2.45, 2.2, 1.2, (0, -1, -5.2), M['steel'], r)
    else:
        for sx in ((-3.4, 3.4) if heavy else (0,)):
            box('gm', (2.6, 9, 3.0), (sx, 1, -5.6), M['steel'], r, .5); cyl('gb', .75, 15, (sx, 11, -5.8), M['steel'], r); tube('gt', 1.15, .6, 4.2, (sx, 18, -5.8), M['bright'], r)
            box('ga', (3.0, 4.4, 4.2), (sx, -3.5, -6.0), M['fde'], r, .5)
        for sx in (-1, 1):
            extrude('sk', [(-9, -9.6), (8, -9.6), (9.5, -8.6), (9.5, -8.0), (8, -8.8), (-9, -8.8)], .8, M['steel'], r, bevel=.15, x=sx * 8.5)
            for y in (-5, 5): box('skl', (.7, .7, 7), (sx * 7.4, y, -5.8), M['steel'], r, .15, rot=(0, sx * -18, 0))
    return r


def drones_job():
    for kind in ('scout', 'striker', 'heavy'):
        reset(); M = std_mats(); r = drone(M, kind); world(1.0); sun((35, 25, 15), 3.6); camera((0, -230, -26), (0, 0, 0), 17, (640, 480)); setup_render(12 if PREV else 32, threads=TH)
        for i in range(9):
            if PREV and i not in (0, 2, 5): continue
            # i=0 : face au joueur ; i=8 : de dos
            r.rotation_euler = (0, 0, math.radians(180 - i * 22.5)); render(os.path.join(OUT, f'drone_{kind}_{i}.png'))


def props_job():
    reset(); M = std_mats(); world(1.0); sun((35, 25, 15), 3.6); cam = camera((0, -95, 78), (0, 0, 5), 24, (512, 512)); setup_render(40, threads=TH)
    g = empty('ammo'); green = mat('green', (.05, .062, .034), .2, .55, bump=.15, bump_scale=9, wear=.6, wear_color=(.30, .30, .29))
    box('c', (32, 17, 13), (0, 0, 6.5), green, g, .8); box('lid', (33, 18, 3.2), (0, 0, 14), green, g, .7)
    for x in (-10, 10): box('lt', (3, 1.2, 5), (x, -9, 12.5), M['steel'], g, .3)
    box('lab', (12, .3, 5), (0, -8.6, 6), M['orange'], g, .1); box('h', (12, 1.4, 1), (0, 0, 17.2), M['steel'], g, .3)
    for i in range(5): cyl('r', .8, 6, (-4 + i * 2, -8.9, 6), M['brass'], g, axis='Z', bevel=.2)
    g.rotation_euler = (0, 0, math.radians(24)); render(os.path.join(OUT, 'prop_ammo.png'))
    for o in list(bpy.data.objects):
        if o.type in ('MESH', 'EMPTY'): bpy.data.objects.remove(o)
    g = empty('med'); w = mat('medw', (.62, .62, .60), 0, .45, bump=.1, wear=.1); red = mat('red', (.02, .30, .07), 0, .4)
    box('c', (30, 20, 11), (0, 0, 5.5), w, g, 1.6); box('b', (30.4, 20.4, 1), (0, 0, 7), M['guard'], g, .2); box('x1', (10, 3.2, .5), (0, 0, 11.1), red, g, .1); box('x2', (3.2, 3.4, .5), (0, 3.3, 11.1), red, g, .1); box('x3', (3.2, 3.4, .5), (0, -3.3, 11.1), red, g, .1); box('h', (10, 1.6, 2.4), (0, -11, 7), M['guard'], g, .5)
    g.rotation_euler = (0, 0, math.radians(20)); render(os.path.join(OUT, 'prop_med.png'))
    for o in list(bpy.data.objects):
        if o.type in ('MESH', 'EMPTY'): bpy.data.objects.remove(o)
    g = empty('gren'); cyl('b', 4.0, 9.5, (0, 0, 0), green, g, axis='Z', bevel=1.2)
    for z in (-2.6, 0, 2.6): t = tube('r', 4.15, 3.9, .7, (0, 0, z), M['steel'], g); t.rotation_euler = (math.radians(90), 0, 0)
    cyl('n', 1.7, 3, (0, 0, 6), M['steel'], g, axis='Z', bevel=.3); lv = extrude('lv', [(1.4, 7.6), (3.2, 7.2), (5.0, 4.6), (5.0, -3), (4.5, -3), (4.4, 4.2), (2.9, 6.4), (1.4, 6.8)], 1.6, M['bright'], g, bevel=.15); lv.rotation_euler = (0, 0, math.radians(-90))
    ring = tube('ri', 2.1, 1.75, .35, (-3.4, 0, 7), M['bright'], g); g.rotation_euler = (math.radians(8), math.radians(20), math.radians(15))
    cam.location = (0, -60, 18); cam.rotation_euler = (V((0, 0, 1)) - cam.location).to_track_quat('-Z', 'Y').to_euler(); cam.data.angle = math.radians(18); render(os.path.join(OUT, 'prop_grenade.png'))


def nades_job():
    """Grenade aveuglante et grenade fumigene."""
    for kind in ('flash', 'smoke'):
        reset(); M = std_mats(); world(1.0); sun((35, 25, 15), 3.6); camera((0, -60, 18), (0, 0, 1), 18, (512, 512)); setup_render(12 if PREV else 40, threads=TH); g = empty('nade')
        if kind == 'flash':
            body = mat('fb', (.20, .21, .215), .55, .38, bump=.06, wear=.5); band = mat('fbb', (.05, .22, .55), 0, .4, wear=.2)
            b = cyl('b', 3.1, 11.5, (0, 0, -.6), body, g, axis='Z', bevel=.25, seg=96)
            cut(b, [cyl('c', .85, 12, (0, 0, z), None, g, axis='X', bevel=0, rot=(0, 0, a)) for z in (-3.6, -.6, 2.4) for a in (30, 90, 150)])
            cyl('core', 2.1, 10.5, (0, 0, -.6), M['rubber'], g, axis='Z'); cyl('t', 3.35, 1.3, (0, 0, 5.4), band, g, axis='Z', bevel=.3, seg=6); cyl('t2', 3.35, 1.3, (0, 0, -6.6), M['steel'], g, axis='Z', bevel=.3, seg=6)
        else:
            body = mat('sm', (.085, .095, .075), .15, .55, bump=.12, bump_scale=9, wear=.45, wear_color=(.32, .32, .31)); band = mat('smb', (.62, .62, .60), 0, .45, wear=.2)
            cyl('b', 3.7, 13.0, (0, 0, -1), body, g, axis='Z', bevel=.7); cyl('w', 3.76, 3.2, (0, 0, -.6), band, g, axis='Z', bevel=.1)
            for a in range(6): cyl('h', .42, .5, (2.4 * math.cos(a * math.pi / 3), 2.4 * math.sin(a * math.pi / 3), 5.5), M['orange'], g, axis='Z')
        cyl('n', 1.5, 2.6, (0, 0, 6.8), M['steel'], g, axis='Z', bevel=.3)
        lv = extrude('lv', [(1.2, 8.4), (3.0, 8.0), (4.6, 5.4), (4.6, -3), (4.1, -3), (4.0, 5.0), (2.7, 7.2), (1.2, 7.6)], 1.5, M['bright'], g, bevel=.15); lv.rotation_euler = (0, 0, math.radians(-90))
        tube('ri', 2.0, 1.65, .35, (-3.2, 0, 7.8), M['bright'], g)
        g.rotation_euler = (math.radians(8), math.radians(20), math.radians(15)); render(os.path.join(OUT, f'prop_{kind}.png'))


def gear_job():
    """Gilet pare-balles et balles perforantes, a ramasser en partie."""
    def studio():
        reset(); M = std_mats(); world(1.0); sun((35, 25, 15), 3.6); camera((0, -110, 46), (0, 0, 13), 24, (512, 512)); setup_render(12 if PREV else 40, threads=TH); return M
    M = studio(); g = empty('vest')
    cloth = mat('cloth', (.115, .092, .058), 0, .85, bump=.5, bump_scale=14, wrinkle=.35, sheen=.3); dark = mat('strap', (.03, .031, .03), 0, .8, bump=.5, bump_scale=16)
    pts = [(-13, 0), (13, 0), (14, 3), (13.5, 15), (10.5, 20), (9.2, 27), (4.8, 27.5), (3.6, 23.5), (-3.6, 23.5), (-4.8, 27.5), (-9.2, 27), (-10.5, 20), (-13.5, 15), (-14, 3)]
    for y, w in ((-4.2, 4.0), (5.0, 3.4)):
        o = extrude('panel', pts, w, cloth, g, bevel=1.1, seg=5); o.rotation_euler = (0, 0, math.radians(90)); o.location = (0, y, 0)
    for sx in (-1, 1):
        box('side', (2.2, 9, 11), (sx * 13.2, .4, 7), dark, g, .8)
        box('pad', (4.6, 12, 1.8), (sx * 7, .4, 27.4), dark, g, .8); box('buckle', (3.4, .8, 2.6), (sx * 7, -6.6, 22.6), M['steel'], g, .3)
    for z in (12.6, 15.2, 17.8): box('molle', (22, .5, 1.1), (0, -6.4, z), dark, g, .15)
    for x in (-8, 0, 8):
        box('pouch', (7, 3.2, 10), (x, -7.6, 5.6), cloth, g, .9); box('flap', (7.3, 3.6, 3.4), (x, -7.7, 9.6), dark, g, .8); box('pull', (1.2, .5, 2.4), (x, -9.7, 7.4), M['orange'], g, .15)
    box('patch', (8, .5, 3.4), (0, -6.7, 20.6), M['steel'], g, .2)
    g.rotation_euler = (math.radians(-6), 0, math.radians(20)); render(os.path.join(OUT, 'prop_armor.png'))

    M = studio(); g = empty('ap'); black = mat('case', (.018, .019, .021), .3, .45, bump=.12, bump_scale=9, wear=.6); red = mat('band', (.42, .018, .012), 0, .45, wear=.15); tip = mat('tip', (.5, .02, .012), .4, .3)
    box('c', (30, 14, 11), (0, 0, 5.5), black, g, .9); box('band', (30.3, 14.3, 2.4), (0, 0, 6.2), red, g, .3); box('tray', (27, 11, 1), (0, 0, 11.2), M['rubber'], g, .3)
    for x in (-11.5, 11.5): box('lt', (2.6, 1.2, 4.4), (x, -7.4, 8.6), M['steel'], g, .3)
    for j, y in enumerate((-2.8, 2.8)):
        for i in range(6):
            x = -10 + i * 4
            cyl('case', 1.45, 8, (x, y, 15), M['brass'], g, axis='Z', bevel=.15); cyl('neck', 1.4, 1.6, (x, y, 19.8), M['brass'], g, axis='Z', r2=.95, bevel=.05); cyl('tip', .95, 4.6, (x, y, 22.8), tip, g, axis='Z', r2=.12, bevel=.05)
    g.rotation_euler = (0, 0, math.radians(22)); render(os.path.join(OUT, 'prop_ap.png'))


def hero_job():
    """Fond du menu et icone : le fusil dans une lumiere de studio rasante."""
    reset(); M = std_mats(); P = rifle(M, hands=True); s = bpy.context.scene
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs['Color'].default_value = (.010, .012, .015, 1)
    def area(loc, tgt, size, e, col):
        d = bpy.data.lights.new('a', 'AREA'); d.size = size; d.energy = e; d.color = col; o = bpy.data.objects.new('a', d); s.collection.objects.link(o); o.location = loc; o.rotation_euler = (V(tgt) - V(loc)).to_track_quat('-Z', 'Y').to_euler()
    area((-60, 90, 70), (0, 25, 0), 60, 190000, (.72, .86, 1)); area((90, -10, 40), (0, 25, 0), 40, 330000, (1, .42, .12)); area((-90, -30, -10), (0, 10, 0), 50, 34000, (.6, .75, 1)); area((0, 140, 10), (0, 40, 0), 30, 160000, (1, .5, .2))
    P['root'].rotation_euler = (math.radians(6), math.radians(-6), 0)
    wall = box('wall', (900, 4, 600), (0, 0, 0), mat('wall', (.05, .052, .056), 0, .8, bump=.6, bump_scale=.6), None, 0); wall.location = (170, -60, 0); wall.rotation_euler = (0, 0, math.radians(118))
    camera((-88, 62, 9), (16, 18, -1), 36, (1920, 960)); setup_render(64, transparent=False, threads=TH); render(os.path.join(OUT, 'hero.png'))
    camera((-52, 66, 10), (0, 27, -3), 40, (640, 640)); wall.hide_render = True; render(os.path.join(OUT, 'icon.png'))


def room_job():
    """Hangar en 360 : decor de secours quand la camera n'est pas disponible."""
    reset(); s = bpy.context.scene; M = std_mats()
    con = mat('concrete', (.30, .295, .28), 0, .8, bump=.7, bump_scale=.05, col_var=.5); fl = mat('floor', (.17, .17, .165), 0, .45, bump=.4, bump_scale=.04, col_var=.5, rough_var=.25)
    for nm in (con, fl):
        for n in nm.node_tree.nodes:
            if n.type == 'TEX_NOISE' and n.inputs['Scale'].default_value == .45: n.inputs['Scale'].default_value = .006
            if n.type == 'BUMP': n.inputs['Distance'].default_value = 3
    brick = mat('brick', (.3, .1, .06), 0, .85); nt = brick.node_tree; tb = nt.nodes.new('ShaderNodeTexBrick'); co = nt.nodes.new('ShaderNodeTexCoord'); mp = nt.nodes.new('ShaderNodeMapping'); mp.inputs['Rotation'].default_value = (math.radians(90), 0, 0)
    tb.inputs['Scale'].default_value = .035; tb.inputs['Color1'].default_value = (.26, .085, .05, 1); tb.inputs['Color2'].default_value = (.17, .06, .04, 1); tb.inputs['Mortar'].default_value = (.3, .28, .25, 1)
    nt.links.new(co.outputs['Object'], mp.inputs[0]); nt.links.new(mp.outputs[0], tb.inputs['Vector']); nt.links.new(tb.outputs['Color'], nt.nodes['Principled BSDF'].inputs['Base Color'])
    box('fl', (1600, 1600, 10), (0, 0, -155), fl, None, 0); box('ce', (1600, 1600, 10), (0, 0, 420), con, None, 0)
    box('w1', (1600, 10, 600), (0, 620, 130), brick, None, 0)
    box('w3', (1600, 10, 600), (0, -620, 130), con, None, 0); box('w4', (10, 1600, 600), (700, 0, 130), con, None, 0)
    for y in range(-600, 700, 200): box('w2', (12, 90, 600), (-700, y, 130), con, None, 2)
    box('w2b', (12, 1600, 150), (-700, 0, -75), con, None, 0); box('w2c', (12, 1600, 100), (-700, 0, 370), con, None, 0)
    for x in (-380, 60, 480):
        for y in (-330, 360): box('p', (48, 48, 600), (x, y, 130), con, None, 3)
    for x in range(-600, 700, 200): box('bm', (22, 1500, 34), (x, 0, 395), M['steel'], None, 1)
    wood = mat('wood', (.24, .14, .07), 0, .75, bump=.4, bump_scale=.3)
    for x, y, z, a, S in ((230, 420, -105, 12, 90), (320, 470, -105, -5, 90), (260, 450, -18, 25, 80), (-250, 460, -110, 40, 80), (420, -210, -105, 18, 95), (-300, -380, -110, 8, 80), (-215, -420, -110, 30, 80)): box('crate', (S, S, S * .95), (x, y, z), wood, None, 2, rot=(0, 0, a))
    blue = mat('blue', (.03, .12, .24), .3, .4, wear=.4)
    for x, y in ((-140, 500), (-95, 530), (560, 260), (600, 200), (520, -420)): cyl('bar', 29, 88, (x, y, -106), blue, None, axis='Z', bevel=2)
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs['Color'].default_value = (.75, .87, 1, 1); w.node_tree.nodes['Background'].inputs['Strength'].default_value = 3.0
    sun((0, -58, 14), 9, angle=1.5, color=(1, .84, .62))
    for x, y in ((0, 0), (420, 250), (-300, 250), (350, -350)):
        d = bpy.data.lights.new('a', 'AREA'); d.size = 160; d.energy = 1.1e6; o = bpy.data.objects.new('a', d); s.collection.objects.link(o); o.location = (x, y, 370)
    cam = camera((0, 0, 0), (0, 100, 0), 50, (3072, 1536)); cam.data.type = 'PANO'; cam.data.panorama_type = 'EQUIRECTANGULAR'
    setup_render(48, transparent=False, threads=TH); s.view_settings.look = 'AgX - Medium High Contrast'; s.render.resolution_percentage = 30 if PREV else 100; render(os.path.join(OUT, 'room.png'))


{'side': side_job, 'drones': drones_job, 'props': props_job, 'gear': gear_job, 'nades': nades_job, 'hero': hero_job, 'room': room_job}.get(JOB, lambda: weapon_job(JOB))()
print('JOB OK', JOB)
