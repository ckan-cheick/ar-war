"""Exporte les armes et drones du jeu en GLB pour le site (matieres simples, pieces animables separees).
Usage : blender -b --python web_models.py -- <sortie> <nom> [<nom>...]"""
import sys, os
sys.path.insert(0, os.path.dirname(__file__)); A = sys.argv[sys.argv.index('--') + 1:]; OUT = A[0]; NAMES = A[1:]
sys.argv = ['x', '--', 'none', OUT, '2']
import weapons
from weapons import *
import re
# drone() vit dans render_all.py, qui lance un rendu a l'import : on n'en prend que la fonction.
src = open(os.path.join(os.path.dirname(__file__), 'render_all.py'), encoding='utf-8').read()
exec(src[src.index('def drone(M, kind):'):src.index('def drones_job():')])

PLAIN = dict(polymer=((.030, .032, .036), 0, .5), steel=((.052, .055, .062), .8, .36), bright=((.5, .5, .52), 1, .24), fde=((.235, .16, .094), 0, .55),
             orange=((1, .102, .014), 0, .42), rubber=((.016, .0165, .018), 0, .78), guard=((.038, .040, .045), 0, .42), brass=((.72, .43, .13), 1, .26), white=((.8, .8, .78), 0, .4))


def simplify():
    for m in bpy.data.materials:
        if not m.use_nodes: continue
        key = m.name.split('.')[0]; n = m.node_tree.nodes; b = next((x for x in n if x.type == 'BSDF_PRINCIPLED'), None)
        if not b: continue
        for s in ('Base Color', 'Metallic', 'Roughness', 'Normal'):
            for l in list(b.inputs[s].links): m.node_tree.links.remove(l)
        if key in PLAIN:
            c, me, r = PLAIN[key]; b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Metallic'].default_value = me; b.inputs['Roughness'].default_value = r


def tris(o): return sum(len(p.vertices) - 2 for p in o.data.polygons)


for name in NAMES:
    reset(); M = std_mats(); is_drone = name in ('scout', 'striker', 'heavy')
    P = {'root': drone(M, name)} if is_drone else BUILD[name](M, hands=False)
    bpy.context.view_layer.update(); dg = bpy.context.evaluated_depsgraph_get()
    groups = {}; rotors = []
    for o in list(bpy.context.scene.objects):
        if o.type != 'MESH' or o.hide_render or not o.data.materials: continue
        base = o.name.split('.')[0]; me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); w = o.matrix_world.copy()
        if is_drone and base in ('bl', 'disc', 'cap'):
            c = w.translation
            if base == 'bl':  # centre du rotor = le moteur le plus proche
                mots = [q.matrix_world.translation for q in bpy.context.scene.objects if q.name.split('.')[0] == 'mot']
                c = min(mots, key=lambda q: (q - c).length)
            k = next((r for r in rotors if (V((r.x, r.y, 0)) - V((c.x, c.y, 0))).length < 1), None)
            if k is None: k = V((c.x, c.y, 0)); rotors.append(k)
            g = 'rotor%d' % next(i for i, r in enumerate(rotors) if (r - k).length < .01)
        else:
            p = o.parent; g = 'body'
            while p:
                if p.name in ('slide', 'mag', 'bolt'): g = p.name; break
                p = p.parent
        groups.setdefault(g, []).append((me, w))
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    simplify(); total = 0
    for g, items in groups.items():
        parts = []
        for me, w in items:
            me.transform(w); q = bpy.data.objects.new('p', me); bpy.context.scene.collection.objects.link(q); parts.append(q)
        bpy.ops.object.select_all(action='DESELECT')
        for q in parts: q.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        if len(parts) > 1: bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active; o.name = o.data.name = g
        if g.startswith('rotor'):
            c = rotors[int(g[5:])]; o.data.transform(Matrix.Translation(-c)); o.location = c
        # fusionne les matieres en double (red.001...) : un appel de dessin par matiere
        total += tris(o)
    print('MODEL', name, {g: len(i) for g, i in groups.items()}, 'triangles', total)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + '.glb'), export_format='GLB', use_selection=True, export_yup=True, export_texcoords=False, export_animations=False, export_apply=False)
