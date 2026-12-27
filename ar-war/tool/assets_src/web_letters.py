"""Exporte les cinq lettres d'AR WAR en 3D pour le pied de page du site. Usage : blender -b --python web_letters.py -- <police.ttf> <sortie.glb>
Une unite = la hauteur des capitales. Chaque lettre a son origine au sol, au milieu ; sa place dans le mot est dans la position du noeud."""
import bpy, sys
from mathutils import Vector
FONT, OUT = sys.argv[sys.argv.index('--') + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True); S = bpy.context.scene; f = bpy.data.fonts.load(FONT)
m = bpy.data.materials.new('lettre'); m.use_nodes = True; b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'); b.inputs['Base Color'].default_value = (.78, .8, .82, 1); b.inputs['Roughness'].default_value = .42
x = 0; obs = []
for i, ch in enumerate('AR WAR'):
    if ch == ' ': x += .3; continue
    c = bpy.data.curves.new(f'l{len(obs)}', 'FONT'); c.body = ch; c.font = f; c.size = 1; c.extrude = .11; c.bevel_depth = .014; c.bevel_resolution = 2; c.resolution_u = 8
    o = bpy.data.objects.new(f'l{len(obs)}', c); S.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True); bpy.ops.object.convert(target='MESH'); o = bpy.context.object; o.select_set(False)
    v = [p.co for p in o.data.vertices]; a = min(p.x for p in v); z = max(p.x for p in v); y0 = min(p.y for p in v); h = max(p.y for p in v) - y0; mid = (a + z) / 2
    # texte dans le plan XY -> debout (Z en haut dans Blender, donc Y en haut dans le GLB)
    for p in o.data.vertices: p.co = Vector(((p.co.x - mid) / h, -p.co.z / h, (p.co.y - y0) / h))
    wd = (z - a) / h; o.location.x = x + wd / 2; x += wd - (.02 if ch == 'A' else .0); o.data.materials.clear(); o.data.materials.append(m); obs.append(o)
    d = o.modifiers.new('n', 'EDGE_SPLIT'); d.split_angle = .6
    for p in o.data.polygons: p.use_smooth = True
for o in obs: o.location.x -= x / 2
print('LARGEUR', x)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True, export_texcoords=False)
