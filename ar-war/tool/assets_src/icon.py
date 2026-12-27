"""Icône Android depuis le rendu Blender : python tool/assets_src/icon.py <icon.png>"""
import os, sys
from PIL import Image, ImageDraw
src = Image.open(sys.argv[1]).convert('RGB'); bg = src.getpixel((4, 4))
RES = 'android/app/src/main/res'
S = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
for d, k in S.items():
    os.makedirs(f'{RES}/mipmap-{d}', exist_ok=True)
    n = round(108 * k); f = Image.new('RGB', (n, n), bg); m = round(84 * k)
    im = src.resize((m, m), Image.LANCZOS)
    # Bords fondus dans l'arrière-plan : aucune coupure visible quel que soit le masque du lanceur.
    mask = Image.new('L', (m, m), 0); e = max(2, round(9 * k)); px = mask.load()
    for y in range(m):
        for x in range(m): px[x, y] = min(255, int(255 * min(x, y, m - 1 - x, m - 1 - y) / e))
    f.paste(im, ((n - m) // 2, (n - m) // 2), mask); f.save(f'{RES}/mipmap-{d}/ic_launcher_foreground.png', optimize=True)
    c = round(18 * k); leg = f.crop((c, c, n - c, n - c)).resize((round(48 * k),) * 2, Image.LANCZOS)
    r = Image.new('L', (leg.width * 4,) * 2, 0); ImageDraw.Draw(r).rounded_rectangle((0, 0, r.width - 1, r.height - 1), r.width * .2, fill=255)
    leg.putalpha(r.resize(leg.size, Image.LANCZOS)); leg.save(f'{RES}/mipmap-{d}/ic_launcher.png', optimize=True)
os.makedirs(f'{RES}/mipmap-anydpi-v26', exist_ok=True)
open(f'{RES}/mipmap-anydpi-v26/ic_launcher.xml', 'w', encoding='utf8').write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''')
open(f'{RES}/values/ic_launcher_background.xml', 'w', encoding='utf8').write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#%02X%02X%02X</color>\n</resources>\n' % bg)
