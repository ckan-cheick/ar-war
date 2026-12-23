"""AR WAR - bibliotheque de modelisation procedurale (Blender 5.x, Cycles).

Unites : 1 unite Blender = 1 cm. Axes de l'arme : X droite, Y vers le canon, Z haut.
"""
import bpy, bmesh, math
from mathutils import Vector, Matrix, Euler, noise

V = Vector


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------- materiaux
def mat(name, color, metallic=0.0, rough=0.5, bump=0.0, bump_scale=8.0, wear=0.0, wear_color=(0.55, 0.55, 0.57),
        rough_var=0.12, coat=0.0, emission=None, emis_strength=0.0, col_var=0.25, sheen=0.0, wrinkle=0.0):
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    n, l = nt.nodes, nt.links
    b = n.get('Principled BSDF')
    co = n.new('ShaderNodeTexCoord')
    b.inputs['Metallic'].default_value = metallic
    b.inputs['Coat Weight'].default_value = coat
    b.inputs['Sheen Weight'].default_value = sheen
    # variation de teinte et de rugosite : rien n'est jamais uniforme dans la vraie vie
    n1 = n.new('ShaderNodeTexNoise'); n1.inputs['Scale'].default_value = 0.45; n1.inputs['Detail'].default_value = 8
    l.new(co.outputs['Object'], n1.inputs['Vector'])
    r = n.new('ShaderNodeMapRange'); r.inputs['From Min'].default_value = .3; r.inputs['From Max'].default_value = .7
    r.inputs['To Min'].default_value = max(0.03, rough - rough_var); r.inputs['To Max'].default_value = min(1, rough + rough_var)
    l.new(n1.outputs['Fac'], r.inputs['Value']); l.new(r.outputs['Result'], b.inputs['Roughness'])
    c = V(color[:3])
    mixc = n.new('ShaderNodeMix'); mixc.data_type = 'RGBA'
    mixc.inputs['A'].default_value = (*(c * (1 - col_var)), 1); mixc.inputs['B'].default_value = (*(c * (1 + col_var)), 1)
    l.new(n1.outputs['Fac'], mixc.inputs['Factor'])
    out = mixc.outputs['Result']
    if wear > 0:  # aretes usees : le metal brut apparait sur les angles
        g = n.new('ShaderNodeNewGeometry')
        n2 = n.new('ShaderNodeTexNoise'); n2.inputs['Scale'].default_value = 1.7; n2.inputs['Detail'].default_value = 10
        l.new(co.outputs['Object'], n2.inputs['Vector'])
        bev = n.new('ShaderNodeBevel'); bev.samples = 4; bev.inputs['Radius'].default_value = 0.09
        dot = n.new('ShaderNodeVectorMath'); dot.operation = 'DOT_PRODUCT'
        l.new(bev.outputs['Normal'], dot.inputs[0]); l.new(g.outputs['Normal'], dot.inputs[1])
        e = n.new('ShaderNodeMapRange'); e.inputs['From Min'].default_value = .995; e.inputs['From Max'].default_value = .86
        l.new(dot.outputs['Value'], e.inputs['Value'])
        nr = n.new('ShaderNodeMapRange'); nr.inputs['From Min'].default_value = .42; nr.inputs['From Max'].default_value = .62
        l.new(n2.outputs['Fac'], nr.inputs['Value'])
        mu = n.new('ShaderNodeMath'); mu.operation = 'MULTIPLY'
        l.new(e.outputs['Result'], mu.inputs[0]); l.new(nr.outputs['Result'], mu.inputs[1])
        mu2 = n.new('ShaderNodeMath'); mu2.operation = 'MULTIPLY'; mu2.inputs[1].default_value = wear; mu2.use_clamp = True
        l.new(mu.outputs[0], mu2.inputs[0])
        mw = n.new('ShaderNodeMix'); mw.data_type = 'RGBA'; mw.inputs['B'].default_value = (*wear_color, 1)
        l.new(out, mw.inputs['A']); l.new(mu2.outputs[0], mw.inputs['Factor'])
        out = mw.outputs['Result']
        mm = n.new('ShaderNodeMapRange'); mm.inputs['To Min'].default_value = metallic; mm.inputs['To Max'].default_value = 1
        l.new(mu2.outputs[0], mm.inputs['Value']); l.new(mm.outputs['Result'], b.inputs['Metallic'])
    l.new(out, b.inputs['Base Color'])
    last = None
    if wrinkle > 0:
        w = n.new('ShaderNodeTexNoise'); w.inputs['Scale'].default_value = 0.75; w.inputs['Detail'].default_value = 5
        w.inputs['Distortion'].default_value = 1.6
        l.new(co.outputs['Object'], w.inputs['Vector'])
        bw = n.new('ShaderNodeBump'); bw.inputs['Strength'].default_value = wrinkle; bw.inputs['Distance'].default_value = 0.6
        l.new(w.outputs['Fac'], bw.inputs['Height']); last = bw
    if bump > 0:
        t = n.new('ShaderNodeTexVoronoi' if name.startswith('leather') else 'ShaderNodeTexNoise')
        t.inputs['Scale'].default_value = bump_scale
        l.new(co.outputs['Object'], t.inputs['Vector'])
        bp = n.new('ShaderNodeBump'); bp.inputs['Strength'].default_value = bump; bp.inputs['Distance'].default_value = 0.05
        l.new(t.outputs['Distance' if name.startswith('leather') else 'Fac'], bp.inputs['Height'])
        if last: l.new(last.outputs['Normal'], bp.inputs['Normal'])
        last = bp
    if last: l.new(last.outputs['Normal'], b.inputs['Normal'])
    if emission:
        b.inputs['Emission Color'].default_value = (*emission, 1)
        b.inputs['Emission Strength'].default_value = emis_strength
    return m


def glass(name, tint=(0.6, 0.8, 0.9), alpha=0.12):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*tint, 1); b.inputs['Roughness'].default_value = 0.02
    b.inputs['Alpha'].default_value = alpha
    return m


# ---------------------------------------------------------------- geometrie
def obj(name, bm_or_mesh, material=None, parent=None, smooth=True, bevel=0.0, seg=3, angle=35):
    if isinstance(bm_or_mesh, bmesh.types.BMesh):
        me = bpy.data.meshes.new(name); bm_or_mesh.normal_update(); bm_or_mesh.to_mesh(me); bm_or_mesh.free()
    else:
        me = bm_or_mesh
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if material: me.materials.append(material)
    if parent: o.parent = parent
    if bevel > 0:
        md = o.modifiers.new('bev', 'BEVEL'); md.width = bevel; md.segments = seg; md.limit_method = 'ANGLE'
        md.angle_limit = math.radians(angle); md.harden_normals = False
    if smooth:
        for p in me.polygons: p.use_smooth = True
        try:
            me.set_sharp_from_angle(angle=math.radians(40))
        except Exception:
            pass
    return o


def empty(name, parent=None, loc=(0, 0, 0)):
    o = bpy.data.objects.new(name, None); bpy.context.scene.collection.objects.link(o)
    o.location = loc
    if parent: o.parent = parent
    return o


def box(name, size, loc=(0, 0, 0), material=None, parent=None, bevel=0.08, rot=(0, 0, 0), seg=3, taper=None):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = V((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if taper and v.co.z > 0: v.co.x *= taper
    o = obj(name, bm, material, parent, bevel=min(bevel, min(size) * .45), seg=seg)
    o.location = loc; o.rotation_euler = Euler([math.radians(a) for a in rot])
    return o


def extrude(name, pts, width, material=None, parent=None, bevel=0.12, x=0.0, seg=3, loc=(0, 0, 0)):
    """Profil lateral (y,z) extrude sur la largeur X."""
    bm = bmesh.new()
    vs = [bm.verts.new((x - width / 2, p[0], p[1])) for p in pts]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for e in r['geom']:
        if isinstance(e, bmesh.types.BMVert): e.co.x += width
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = obj(name, bm, material, parent, bevel=bevel, seg=seg); o.location = loc
    return o


def cyl(name, r, length, loc=(0, 0, 0), material=None, parent=None, axis='Y', r2=None, bevel=0.05, seg=48, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=length)
    if axis == 'Y': bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(-math.pi / 2, 3, 'X'))
    if axis == 'X': bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(math.pi / 2, 3, 'Y'))
    o = obj(name, bm, material, parent, bevel=bevel, seg=2, angle=50); o.location = loc
    if rot: o.rotation_euler = Euler([math.radians(a) for a in rot])
    return o


def tube(name, r_out, r_in, length, loc=(0, 0, 0), material=None, parent=None, bevel=0.04, seg=64):
    bm = bmesh.new(); prof = [(r_in, -length / 2), (r_out, -length / 2), (r_out, length / 2), (r_in, length / 2)]
    rings = []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        rings.append([bm.verts.new((r * math.cos(a), y, r * math.sin(a))) for r, y in prof])
    for i in range(seg):
        A, B = rings[i], rings[(i + 1) % seg]
        for k in range(4): bm.faces.new((A[k], A[(k + 1) % 4], B[(k + 1) % 4], B[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = obj(name, bm, material, parent, bevel=bevel, seg=2, angle=50); o.location = loc
    return o


def cut(target, cutters):
    """Soustraction booleenne, appliquee avant le chanfrein."""
    for c in cutters:
        md = target.modifiers.new('cut', 'BOOLEAN'); md.operation = 'DIFFERENCE'; md.object = c; md.solver = 'EXACT'
        c.hide_render = True; c.hide_viewport = False; c.display_type = 'WIRE'
        for m in list(c.modifiers): c.modifiers.remove(m)
        target.modifiers.move(len(target.modifiers) - 1, 0)
    return target


def rail(name, y0, y1, z, width, material, parent, x=0.0):
    """Rail Picatinny."""
    out = [box(name + '_b', (width * .74, y1 - y0, .35), (x, (y0 + y1) / 2, z), material, parent, .04)]
    y = y0 + .3
    while y < y1 - .3:
        out.append(box(name + '_t', (width, .52, .42), (x, y + .26, z + .32), material, parent, .09, seg=2, taper=.8)); y += 1.0
    return out


# ---------------------------------------------------------------- mains gantees
def _cone(bm, a, b, ra, rb, seg=20):
    a, b = V(a), V(b); d = b - a
    if d.length < 1e-4: return
    q = d.to_track_quat('Z', 'Y').to_matrix().to_4x4(); q.translation = (a + b) / 2
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=ra, radius2=rb, depth=d.length, matrix=q)


def chain(bm, pts, radii):
    for p, r in zip(pts, radii):
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=14, radius=r, matrix=Matrix.Translation(V(p)))
    for i in range(len(pts) - 1): _cone(bm, pts[i], pts[i + 1], radii[i], radii[i + 1])


def organic(name, chains, material, parent, voxel=.12, smooth=4, factor=.5):
    """Union douce de capsules : remesh voxel puis lissage, comme une sculpture."""
    bm = bmesh.new()
    for pts, radii in chains: chain(bm, pts, radii)
    o = obj(name, bm, material, parent)
    r = o.modifiers.new('rm', 'REMESH'); r.mode = 'VOXEL'; r.voxel_size = voxel; r.use_smooth_shade = True
    s = o.modifiers.new('sm', 'SMOOTH'); s.factor = factor; s.iterations = smooth
    return o


def hand(name, parent, mats, wrist, elbow, fingers, thumb, palm_r=1.45, sleeve=True, plate_dir=None):
    """fingers : liste de 4 listes [MCP, PIP, DIP, TIP] ; thumb : [CMC, MCP, IP, TIP]."""
    root = empty(name, parent)
    W = V(wrist); E = V(elbow); ch = []
    fr = [(1.05, .98, .86, .74), (1.08, 1.0, .88, .76), (1.04, .97, .85, .73), (.95, .86, .76, .66)]
    for f, r in zip(fingers, fr):
        P, R = [], []
        for i in range(3):  # etranglement au milieu de chaque phalange
            a, b = V(f[i]), V(f[i + 1]); P += [a, a.lerp(b, .5)]; R += [r[i], (r[i] + r[i + 1]) / 2 * .87]
        P.append(V(f[3])); R.append(r[3])
        ch.append((P, R)); ch.append(([W, f[0]], [palm_r * 1.12, 1.25]))
    for i in range(3): ch.append(([fingers[i][0], fingers[i + 1][0]], [1.15, 1.12]))
    ch.append((thumb, [1.4, 1.08, .96, .74])); ch.append(([W, thumb[0]], [palm_r, 1.4]))
    d = (E - W).normalized()
    ch.append(([W, W + d * 4], [1.95, 2.35]))
    organic(name + '_glove', ch, mats['glove'], root)
    # renforts de paume et phalanges
    for i, f in enumerate(fingers):
        p, q = V(f[0]), V(f[1])
        center = sum((V(x[0]) for x in fingers), V()) / 4
        tipc = sum((V(x[2]) for x in fingers), V()) / 4
        out = plate_dir if plate_dir else (center - tipc)
        out = V(out).normalized()
        ax = (q - p).normalized()
        out = (out - ax * out.dot(ax)).normalized()
        side = ax.cross(out)
        rot = Matrix((side, ax, out)).transposed()
        k = box(f'{name}_kn{i}', (1.75, 1.9, .75), p + out * 1.02 + ax * .1, mats['guard'], root, .3, seg=4, taper=.7)
        k.rotation_mode = 'QUATERNION'; k.rotation_quaternion = rot.to_quaternion()
        mid = p.lerp(q, .62)
        k = box(f'{name}_ph{i}', (1.35, 1.9, .5), mid + out * .92, mats['guard'], root, .2, seg=4, taper=.7)
        k.rotation_mode = 'QUATERNION'; k.rotation_quaternion = rot.to_quaternion()
    # pouce : coque de protection + couture
    for a, b, w in ((thumb[1], thumb[2], 1.25), (thumb[2], thumb[3], 1.0)):
        a, b = V(a), V(b); ax = (b - a).normalized(); out = V((-.55 if name == 'LH' else -.35, -.35, 1)); out = (out - ax * out.dot(ax)).normalized()
        rot = Matrix((ax.cross(out), ax, out)).transposed()
        k = box(name + '_tp', (w, (b - a).length * .62, .4), a.lerp(b, .5) + out * .86, mats['guard'], root, .18, seg=4, taper=.7)
        k.rotation_mode = 'QUATERNION'; k.rotation_quaternion = rot.to_quaternion()
    # dos de la main : plaque souple
    c = sum((V(f[0]) for f in fingers), V()) / 4; ax = (c - W).normalized(); tipc = sum((V(x[2]) for x in fingers), V()) / 4
    out = V(plate_dir) if plate_dir else (c - tipc); out = (out - ax * out.dot(ax)).normalized(); rot = Matrix((ax.cross(out), ax, out)).transposed()
    k = box(name + '_bk', (4.6, 3.6, .8), W.lerp(c, .62) + out * 1.35, mats['rubber'], root, .38, seg=5, taper=.75)
    k.rotation_mode = 'QUATERNION'; k.rotation_quaternion = rot.to_quaternion()
    # poignet serre + manche
    q = d.to_track_quat('Y', 'Z')
    b = tube(name + '_strap', 2.62, 2.0, 2.0, W + d * 3.2, mats['guard'], root, .25); b.rotation_mode = 'QUATERNION'; b.rotation_quaternion = q
    if sleeve:
        L = (E - W).length; pts, rad = [], []
        n = 26
        for i in range(n):
            t = i / (n - 1); p = W + d * (4.6 + t * (L - 4.6))
            wob = .22 * math.sin(i * 2.1) + .16 * math.sin(i * 3.7 + 1)
            pts.append(p); rad.append(2.75 + 1.7 * t + wob * (1 - .3 * t))
        organic(name + '_sleeve', [(pts, rad)], mats['sleeve'], root, voxel=.22, smooth=3)
    return root


def std_mats():
    M = {}
    M['polymer'] = mat('polymer', (.016, .017, .019), 0, .52, bump=.22, bump_scale=14, wear=.12, wear_color=(.12, .12, .125))
    M['steel'] = mat('steel', (.030, .031, .034), .85, .34, bump=.04, bump_scale=20, wear=.8, wear_color=(.42, .42, .44))
    M['bright'] = mat('bright', (.50, .50, .52), 1, .22, bump=.03, bump_scale=30)
    M['fde'] = mat('fde', (.20, .135, .078), 0, .55, bump=.2, bump_scale=14, wear=.2, wear_color=(.42, .33, .24))
    M['orange'] = mat('orange', (.75, .16, .015), .2, .35, wear=.4)
    M['rubber'] = mat('rubber', (.012, .012, .013), 0, .75, bump=.35, bump_scale=9)
    M['glove'] = mat('leather_glove', (.017, .0175, .019), 0, .50, bump=.45, bump_scale=7, wrinkle=.35, sheen=.1)
    M['guard'] = mat('guard', (.022, .023, .025), 0, .40, bump=.12, bump_scale=16, wear=.25, wear_color=(.1, .1, .1))
    M['sleeve'] = camo('sleeve')
    M['brass'] = mat('brass', (.72, .43, .13), 1, .24)
    M['white'] = mat('white', (.8, .8, .78), 0, .4)
    M['tritium'] = mat('tritium', (.1, .8, .3), 0, .4, emission=(.15, 1, .4), emis_strength=2.2)
    return M


def camo(name):
    m = mat(name, (.05, .055, .04), 0, .88, bump=.5, bump_scale=26, wrinkle=.9, sheen=.2)
    n, l = m.node_tree.nodes, m.node_tree.links
    b = n['Principled BSDF']; co = n.new('ShaderNodeTexCoord')
    t = n.new('ShaderNodeTexNoise'); t.inputs['Scale'].default_value = .22; t.inputs['Detail'].default_value = 5; t.inputs['Distortion'].default_value = .8
    l.new(co.outputs['Object'], t.inputs['Vector'])
    r = n.new('ShaderNodeValToRGB'); r.color_ramp.interpolation = 'CONSTANT'
    e = r.color_ramp.elements
    e[0].position = 0; e[0].color = (.018, .020, .016, 1); e[1].position = .43; e[1].color = (.060, .064, .042, 1)
    for p, c in ((.52, (.105, .092, .062, 1)), (.60, (.035, .037, .026, 1))):
        x = e.new(p); x.color = c
    l.new(t.outputs['Fac'], r.inputs['Fac']); l.new(r.outputs['Color'], b.inputs['Base Color'])
    return m


# ---------------------------------------------------------------- scene
def world(strength=1.0, warm=False):
    """Ciel neutre : clair en haut, sombre en bas, deux softbox pour les reflets."""
    w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    bg = n['Background']; co = n.new('ShaderNodeTexCoord'); s = n.new('ShaderNodeSeparateXYZ')
    l.new(co.outputs['Generated'], s.inputs[0])
    r = n.new('ShaderNodeValToRGB'); mr = n.new('ShaderNodeMapRange')
    mr.inputs['From Min'].default_value = -1; l.new(s.outputs['Z'], mr.inputs['Value'])
    e = r.color_ramp.elements
    e[0].position = .30; e[0].color = (.05, .043, .036, 1); e[1].position = 1; e[1].color = (1.5, 1.58, 1.7, 1)
    x = e.new(.5); x.color = (.22, .225, .23, 1); x = e.new(.62); x.color = (.62, .66, .72, 1)
    l.new(mr.outputs['Result'], r.inputs['Fac']); l.new(r.outputs['Color'], bg.inputs['Color'])
    bg.inputs['Strength'].default_value = strength


def sun(rot, energy, angle=12, color=(1, 1, 1)):
    d = bpy.data.lights.new('sun', 'SUN'); d.energy = energy; d.angle = math.radians(angle); d.color = color
    o = bpy.data.objects.new('sun', d); bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = Euler([math.radians(a) for a in rot]); return o


def camera(loc, target, fov_v=50, res=(2000, 900)):
    c = bpy.data.cameras.new('cam'); o = bpy.data.objects.new('cam', c); s = bpy.context.scene
    s.collection.objects.link(o); s.camera = o
    c.sensor_fit = 'VERTICAL'; c.angle = math.radians(fov_v); c.clip_start = .5; c.clip_end = 5000
    o.location = loc; o.rotation_euler = (V(target) - V(loc)).to_track_quat('-Z', 'Y').to_euler()
    s.render.resolution_x, s.render.resolution_y = res
    return o


def setup_render(samples=48, transparent=True, scale=100, threads=0):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; c = s.cycles
    c.device = 'CPU'; c.samples = samples; c.use_adaptive_sampling = True; c.adaptive_threshold = .03
    c.use_denoising = True; c.denoiser = 'OPENIMAGEDENOISE'
    c.max_bounces = 5; c.diffuse_bounces = 2; c.glossy_bounces = 3; c.transmission_bounces = 3; c.transparent_max_bounces = 8
    c.caustics_reflective = False; c.caustics_refractive = False
    s.render.film_transparent = transparent; s.render.resolution_percentage = scale
    s.render.use_persistent_data = True
    if threads: s.render.threads_mode = 'FIXED'; s.render.threads = threads
    s.render.image_settings.file_format = 'PNG'; s.render.image_settings.color_mode = 'RGBA' if transparent else 'RGB'
    try:
        s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - High Contrast'
    except Exception as ex:
        print('look', ex)


def render(path):
    bpy.context.scene.render.filepath = path; bpy.ops.render.render(write_still=True)
