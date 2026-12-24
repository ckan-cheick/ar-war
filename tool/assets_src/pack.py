"""Recadre et compresse les rendus Blender en WebP, et ecrit assets/weapons/atlas.json. python pack.py <rendus> <assets>"""
import sys, os, json, glob
import numpy as np
from PIL import Image, ImageEnhance
SRC, DST = sys.argv[1:3]; atlas = {}; total = 0
def out(im, path, q=88):
    global total
    im.save(path, quality=q, method=6, alpha_quality=92) if im.mode == 'RGBA' else im.save(path, quality=q, method=6); total += os.path.getsize(path)
if os.path.exists(f'{DST}/weapons/atlas.json'): atlas = json.load(open(f'{DST}/weapons/atlas.json'))  # les armes deja rangees restent
for k in ('pistol', 'rifle', 'sniper', 'smg', 'shotgun'):
    meta = json.load(open(f'{SRC}/{k}.json')) if os.path.exists(f'{SRC}/{k}.json') else {}
    for name, m in meta.items():
        p = f'{SRC}/{k}_{name}.png'
        if not os.path.exists(p): continue
        im = Image.open(p).convert('RGBA'); W, H = im.size; a = im.getchannel('A').point(lambda v: 255 if v > 6 else 0); b = a.getbbox() or (0, 0, 2, 2)
        c = im.crop(b); out(c, f'{DST}/weapons/{k}_{name}.webp')
        atlas.setdefault(k, {})[name] = dict(r=[round((b[0] - W / 2) / H, 5), round(b[1] / H - .5, 5), round((b[2] - b[0]) / H, 5), round((b[3] - b[1]) / H, 5)], m=m['muzzle'], s=m['sight'])
    p = f'{SRC}/side_{k}.png'
    if os.path.exists(p): im = Image.open(p).convert('RGBA'); out(im.crop(im.getchannel('A').getbbox()), f'{DST}/weapons/side_{k}.webp')
json.dump(atlas, open(f'{DST}/weapons/atlas.json', 'w'), separators=(',', ':'))
for p in glob.glob(f'{SRC}/drone_*.png'): im = Image.open(p).convert('RGBA'); out(im.resize((480, 360), Image.LANCZOS), f'{DST}/drones/{os.path.basename(p)[6:-4]}.webp')
for p in glob.glob(f'{SRC}/prop_*.png'):
    im = Image.open(p).convert('RGBA'); im = im.crop(im.getchannel('A').getbbox()); im.thumbnail((320, 320), Image.LANCZOS); out(im, f'{DST}/props/{os.path.basename(p)[5:-4]}.webp')
for n in ('hero', 'room'):
    if not os.path.exists(f'{SRC}/{n}.png'): continue
    im = Image.open(f'{SRC}/{n}.png').convert('RGB')
    if n == 'hero':  # le bord du décor et le bout des manches disparaissent dans l'ombre
        a = np.asarray(im, float); y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]]
        k = np.clip((.6 * x + .8 * y - 1290) / 190, 0, 1); k = 1 - k * k * (3 - 2 * k); k *= 1 - np.clip((x - 1500) / 130, 0, 1)
        im = Image.fromarray((a * k[..., None]).astype('uint8'))
    out(im, f'{DST}/images/{n}.webp', 84)
print({k: len(v) for k, v in atlas.items()}, total // 1024, 'Ko')
