"""Rend le salon clair du haut de page du site. Usage : blender -b --python web_room.py -- <sortie> <large|haut> <largeur px> <echantillons>"""
import bpy, sys, math, random
from mathutils import Vector
OUT, KIND, W, SPP = sys.argv[sys.argv.index('--') + 1:]; W = int(W); SPP = int(SPP); random.seed(4)
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; D = bpy.data


def mat(name, c, rough=.8, bump=0, scale=300, metal=0):
    m = D.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    if bump:
        t = n.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value = scale; t.inputs['Detail'].default_value = 6
        g = n.new('ShaderNodeTexCoord'); k = n.new('ShaderNodeBump'); k.inputs['Strength'].default_value = bump; k.inputs['Distance'].default_value = .004
        l = m.node_tree.links; l.new(g.outputs['Object'], t.inputs['Vector']); l.new(t.outputs['Fac'], k.inputs['Height']); l.new(k.outputs['Normal'], b.inputs['Normal'])
    return m


WALL = mat('mur', (.80, .82, .835), .9, .12, 60); FLOOR = mat('sol', (.62, .635, .65), .42, .05, 14); FAB = mat('tissu', (.60, .62, .64), .95, .9, 420)
CUSH = mat('coussin', (.76, .775, .79), .95, .8, 380); DARK = mat('sombre', (.045, .05, .056), .5); WHITE = mat('blanc', (.86, .87, .88), .5); RUG = mat('tapis', (.74, .755, .77), 1, 1, 200)
WOOD = mat('meuble', (.70, .715, .73), .55, .15, 40); LEAF = mat('feuille', (.33, .37, .37), .6); GLOW = mat('abat', (.9, .9, .9), .7)


def box(name, c, s, m, r=.03, seg=4, puff=0, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=c, rotation=rot); o = bpy.context.object; o.name = name; o.scale = s; bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if puff:
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.subdivide(number_cuts=14); bpy.ops.object.mode_set(mode='OBJECT')
        hx, hy, hz = (v / 2 for v in s)
        for v in o.data.vertices:
            a, b, d = v.co.x / hx, v.co.y / hy, v.co.z / hz
            k = [(1 - b * b) * (1 - d * d), (1 - a * a) * (1 - d * d), (1 - a * a) * (1 - b * b)]
            v.co += Vector((math.copysign(k[0], a) if abs(a) > .99 else 0, math.copysign(k[1], b) if abs(b) > .99 else 0, math.copysign(k[2], d) if abs(d) > .99 else 0)) * puff
    b = o.modifiers.new('b', 'BEVEL'); b.width = r; b.segments = seg; b.limit_method = 'ANGLE'; b.angle_limit = .9
    if puff: o.modifiers.new('s', 'SUBSURF').render_levels = 1
    bpy.ops.object.shade_smooth(); o.data.materials.append(m); return o


def cyl(c, r, h, m, r2=None, v=64):
    bpy.ops.mesh.primitive_cone_add(vertices=v, radius1=r, radius2=r if r2 is None else r2, depth=h, location=c); o = bpy.context.object; b = o.modifiers.new('b', 'BEVEL'); b.width = .006; b.segments = 3; b.limit_method = 'ANGLE'
    bpy.ops.object.shade_smooth(); o.data.materials.append(m); return o


# --- piece
box('sol', (0, 1, -.05), (14, 12, .1), FLOOR, .001); box('mur', (0, 5.1, 2.5), (14, .2, 5.4), WALL, .001); box('plinthe', (0, 4.985, .07), (14, .03, .14), WHITE, .006)
box('plafond', (0, 1, 4), (14, 12, .1), WALL, .001)
X = 4.35  # mur de droite, perce d'une grande fenetre
for c, s in [((X, 4.75, 2.5), (.2, .7, 5.4)), ((X, -2.2, 2.5), (.2, 6.6, 5.4)), ((X, 2.75, .2), (.2, 3.3, .5)), ((X, 2.75, 4.1), (.2, 3.3, 2)),]: box('m', c, s, WALL, .001)
for y in (1.1, 2.2, 3.3, 4.4): box('montant', (X, y, 1.8), (.07, .05, 2.8), WHITE, .004)
box('traverse', (X, 2.75, 2.2), (.06, 3.3, .04), WHITE, .004)


def curtain(y0, y1):
    n = 90; vs = []; fs = []
    for i in range(n + 1):
        t = i / n; y = y0 + (y1 - y0) * t; x = X - .2 + .045 * math.sin(t * math.pi * 13) + .012 * math.sin(t * 57)
        vs += [(x, y, .02), (x + .012 * math.sin(t * 31), y, 1.8), (x, y, 3.45)]
    for i in range(n): a = i * 3; fs += [(a, a + 3, a + 4, a + 1), (a + 1, a + 4, a + 5, a + 2)]
    m = D.meshes.new('rideau'); m.from_pydata(vs, [], fs); o = D.objects.new('rideau', m); S.collection.objects.link(o); m.materials.append(WHITE)
    for p in m.polygons: p.use_smooth = True
    o.modifiers.new('s', 'SOLIDIFY').thickness = .008


curtain(4.0, 4.9); curtain(.6, 1.35)

# --- canape
sx, sy = 1.38, 4.05; L = 2.65
box('assise', (sx, sy, .27), (L, .98, .22), FAB, .05); box('dossier', (sx, sy + .40, .56), (L, .22, .62), FAB, .08, 6, .015)
for k in (-1, 1): box('bras', (sx + k * (L / 2 - .1), sy, .44), (.22, .98, .5), FAB, .08, 6, .012)
for k in (-1, 0, 1):
    box('coussin', (sx + k * .745, sy - .06, .45), (.735, .82, .17), FAB, .05, 5, .035)
    box('dos', (sx + k * .745, sy + .23, .70), (.72, .2, .46), FAB, .07, 5, .05, (-.2, 0, .02 * k))
box('deco', (sx - .82, sy + .02, .72), (.46, .13, .44), CUSH, .05, 5, .06, (-.35, .1, .25)); box('deco2', (sx + .88, sy + .02, .71), (.44, .12, .42), DARK, .05, 5, .055, (-.38, -.08, -.2))
for a in (-1, 1):
    for b in (-1, 1): cyl((sx + a * 1.2, sy + b * .4, .08), .022, .16, DARK, .016)
# --- table, tapis, lampe, cadres, meuble bas, plante
box('tapis', (sx - .1, 2.75, .012), (3.7, 2.3, .024), RUG, .01)
cyl((sx - .15, 2.7, .36), .52, .045, WHITE); cyl((sx - .15, 2.7, .17), .055, .34, DARK); cyl((sx - .15, 2.7, .03), .26, .018, DARK)
box('livre', (sx - .3, 2.7, .40), (.3, .22, .032), WOOD, .004, rot=(0, 0, .3)); box('livre2', (sx - .3, 2.7, .43), (.26, .19, .026), DARK, .004, rot=(0, 0, .12)); cyl((sx + .08, 2.62, .455), .05, .14, CUSH, .035)
lx = 3.15; cyl((lx, 4.45, .012), .17, .024, DARK); cyl((lx, 4.45, .85), .011, 1.7, DARK); cyl((lx, 4.45, 1.80), .24, .34, GLOW, .17)
for cx, w, h in ((1.02, .74, 1.0), (1.92, .74, 1.0)):
    box('cadre', (cx, 4.985, 1.98), (w, .03, h), DARK, .004); box('passe', (cx, 4.968, 1.98), (w - .035, .012, h - .035), WHITE, .002)
bpy.ops.mesh.primitive_circle_add(vertices=80, radius=.2, fill_type='NGON', location=(1.02, 4.958, 2.03), rotation=(math.pi / 2, 0, 0)); bpy.context.object.data.materials.append(FAB)
box('trait', (1.92, 4.958, 1.9), (.4, .004, .4), DARK, .001, rot=(0, math.pi / 4, 0)); box('trait2', (1.92, 4.955, 1.9), (.32, .004, .32), WHITE, .001, rot=(0, math.pi / 4, 0))
px, py = -.55, 4.5; cyl((px, py, .2), .17, .4, WHITE, .21)
for i in range(26):
    a = i * 2.4; r = random.uniform(.18, .5); h = random.uniform(.75, 1.45); w = random.uniform(.07, .11); pts = []
    for j in range(9):
        t = j / 8; q = Vector((math.cos(a) * r * t ** 1.5, math.sin(a) * r * t ** 1.5 * .7, .38 + (h - .38) * t - .25 * r * t ** 3)); side = Vector((-math.sin(a), math.cos(a), 0)) * w * math.sin(math.pi * min(1, t * .93 + .05)) ** .8
        pts += [q - side, q + side]
    m = D.meshes.new('f'); m.from_pydata([p + Vector((px, py, 0)) for p in pts], [], [(2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2) for j in range(8)]); o = D.objects.new('f', m); S.collection.objects.link(o); m.materials.append(LEAF)
    for p in m.polygons: p.use_smooth = True

# En hauteur, le texte occupe le mur : pas de cadres.
if KIND == 'haut':
    for o in [o for o in D.objects if o.name.startswith(('cadre', 'passe', 'trait', 'Circle'))]: D.objects.remove(o)

# --- lumiere : soleil par la fenetre, grand ciel, appoint derriere la camera
def light(kind, loc, rot, e, size=1, c=(1, 1, 1)):
    l = D.lights.new('l', kind); l.energy = e; l.color = c
    if kind == 'AREA': l.shape = 'RECTANGLE'; l.size, l.size_y = size
    else: l.angle = math.radians(1.6)
    o = D.objects.new('l', l); o.location = loc; o.rotation_euler = rot; S.collection.objects.link(o); return o


sun = light('SUN', (0, 0, 0), (0, 0, 0), 3.1, c=(1, .93, .84)); sun.rotation_euler = Vector((-1, .5, -.27)).to_track_quat('-Z', 'Y').to_euler()
light('AREA', (X + .4, 2.75, 1.9), (0, math.pi / 2, 0), 120, (2.9, 3.3), (.93, .97, 1)); light('AREA', (-1.5, -3.2, 3.2), (math.radians(68), 0, 0), 150, (6, 1.5))
w = D.worlds.new('w'); S.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.9, .95, 1, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .5

cam = D.cameras.new('c'); co = D.objects.new('c', cam); S.collection.objects.link(co); S.camera = co
if KIND == 'large': co.location = (0, -1.5, 1.42); cam.lens = 30; H = round(W * 9 / 16)
else: co.location = (1.3, -1.9, 1.5); cam.sensor_fit = 'VERTICAL'; cam.sensor_height = 24; cam.lens = 33; H = round(W * 19 / 10)
co.rotation_euler = (math.pi / 2, 0, 0)
S.render.engine = 'CYCLES'; S.cycles.samples = SPP; S.cycles.use_denoising = True; S.cycles.max_bounces = 7; S.render.resolution_x = W; S.render.resolution_y = H; S.render.threads_mode = 'FIXED'; S.render.threads = 6
S.view_settings.view_transform = 'Standard'; S.view_settings.exposure = .05; S.render.filepath = OUT; S.render.image_settings.file_format = 'PNG'
bpy.ops.render.render(write_still=True)
