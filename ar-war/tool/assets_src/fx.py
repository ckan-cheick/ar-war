"""Effets : flammes de bouche, explosion animee, fumee, impacts, eclaboussures. python fx.py <dossier>"""
import numpy as np, sys, os
from PIL import Image, ImageFilter
from scipy.ndimage import gaussian_filter as G, zoom, map_coordinates
from scipy.spatial import cKDTree
OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); R = np.random.default_rng(3)
def fbm(n, base=4, octv=6, pers=.55, seed=0):
    r = np.random.default_rng(seed); o = np.zeros((n, n)); a = 1; s = 0
    for k in range(octv):
        g = min(base * 2 ** k, n); v = zoom(r.random((g + 3, g + 3)), n / g, order=3)[:n, :n]; o += a * v; s += a; a *= pers
    o /= s; return (o - o.min()) / (o.max() - o.min())
def grid(n): y, x = np.mgrid[0:n, 0:n]; x = (x - n / 2 + .5) / (n / 2); y = (y - n / 2 + .5) / (n / 2); return x, y, np.hypot(x, y), np.arctan2(y, x)
def fire(v):  # rampe corps noir
    v = np.clip(v, 0, 1.6); return np.stack([np.clip(v * 2.3, 0, 1), np.clip(v * 1.6 - .32, 0, 1), np.clip(v * 1.5 - .95, 0, 1)], -1)
def rgba(rgb, a): return (np.dstack([np.clip(rgb, 0, 1), np.clip(a, 0, 1)]) * 255).astype('u1')
def save(a, name, q=90): Image.fromarray(a, 'RGBA').save(os.path.join(OUT, name + '.webp'), quality=q, method=6)
n = 320; x, y, r, th = grid(n); fl = []
for i in range(4):  # flamme de bouche : noyau blanc, petales irreguliers
    rr = np.random.default_rng(20 + i); v = 1.5 * np.exp(-(r / .15) ** 2); k = 5 + i % 2; rot = rr.random() * 6
    for p in range(k):
        a = rot + p * 2 * np.pi / k + rr.normal(0, .16); ln = (.30 + .62 * rr.random() ** 1.5); w = .05 + .07 * rr.random(); u = x * np.cos(a) + y * np.sin(a); s = -x * np.sin(a) + y * np.cos(a); v += 1.15 * np.exp(-(s / (w * (1.05 - np.clip(u / ln, 0, 1)) + .008)) ** 2) * np.clip(1 - u / ln, 0, 1) ** .7 * (u > -.03)
    v = G(v, 3.2) * (.18 + 1.35 * fbm(n, 9, 6, .62, seed=i + 40) ** 1.2) + .9 * np.exp(-(r / .11) ** 2); v += .30 * np.exp(-(r / .45) ** 2) * fbm(n, 5, 5, seed=i + 60); v *= np.clip((1 - r) * 5, 0, 1); fl.append(rgba(fire(G(v, 1.0) * 1.12), G(v, 1.2) * 1.25))
save(np.hstack(fl), 'flash')
n = 224; x, y, r, th = grid(n); rows = []; N = 20
base = [fbm(n * 2, 5, 7, .58, s) for s in (1, 2)]
for i in range(N):  # explosion : boule de feu qui se refroidit en fumee
    t = i / (N - 1); R0 = .22 + .68 * (1 - np.exp(-t * 4.2)); o = int(t * n * .5); nz = .55 * base[0][o:o + n, n // 4:n // 4 + n] + .45 * base[1][n // 2 - o // 2:n // 2 - o // 2 + n, o // 2:o // 2 + n]; nz = (nz - nz.min()) / (nz.max() - nz.min())
    d = r / R0 + (nz - .5) * .95 * np.clip(r / .35, .25, 1); dens = np.clip((1.02 - d) * 3.0, 0, 1); heat = np.clip((1.25 - d) * 1.5 * np.exp(-t * 3.4) * (.45 + 1.0 * nz) + 1.2 * np.exp(-(r / .3) ** 2) * np.exp(-t * 14), 0, 1.6); smoke = np.stack([.13 + .17 * nz] * 3, -1) * np.array([1.0, .95, .9]) * (.7 + .5 * np.clip(-y, 0, 1))[..., None]; f = fire(heat); w = np.clip(heat * 2.2, 0, 1)[..., None]; a = dens * (1 - t) ** .8 * np.clip((1 - r) * 6, 0, 1); rows.append(rgba(f * w + smoke * (1 - w), np.maximum(a, np.clip(heat * 1.4, 0, 1) * np.clip((1 - r) * 6, 0, 1))))
save(np.vstack([np.hstack(rows[k * 5:k * 5 + 5]) for k in range(4)]), 'explosion')
n = 224; x, y, r, th = grid(n); s = []
for i in range(4):  # poussiere : volutes tordues par un second bruit, eclairees d'en haut. Gris x 1,28 : le jeu ne peut qu'assombrir en teintant
    q1, q2 = fbm(n, 3, 5, .55, 80 + i), fbm(n, 3, 5, .55, 180 + i); src = fbm(n, 5, 7, .60, 280 + i); iy, ix = np.mgrid[0:n, 0:n]
    w = map_coordinates(src, [iy + (q1 - .5) * 70, ix + (q2 - .5) * 70], order=1, mode='reflect'); d = np.clip(1.02 - r * 1.05 + (q1 - .5) * .55, 0, 1) ** 1.3 * np.clip(w * 2.1 - .45, 0, 1)
    lit = np.clip(.60 + (G(d, 5) - np.roll(G(d, 5), 9, 0)) * .9 + .10 * (w - .5), 0, 1); s.append(rgba(np.stack([lit * 1.28] * 3, -1), np.clip(d * 1.25, 0, 1) * np.clip((1 - r) * 5, 0, 1)))
save(np.hstack(s), 'smoke')
n = 512; x, y, r, th = grid(n); h = []
for i in range(6):  # impacts : enduit eclate en facettes (cellules), trou noir au centre, poudre autour. Gris 0,6 = couleur du mur
    rr = np.random.default_rng(300 + i); q = fbm(n, 6, 7, .6, 90 + i); fine = fbm(n, 40, 3, .6, 190 + i); wx, wy = x + (fbm(n, 10, 4, .6, 400 + i) - .5) * .10, y + (fbm(n, 10, 4, .6, 500 + i) - .5) * .10
    pts = rr.uniform(-1, 1, (420, 2)); _, idx = cKDTree(pts).query(np.stack([wx.ravel(), wy.ravel()], 1)); idx = idx.reshape(n, n); pr = np.hypot(*pts.T); lobe = 1 + sum(rr.normal(0, .20 / k) * np.cos(k * np.arctan2(pts[:, 1], pts[:, 0]) + rr.random() * 6) for k in range(1, 6))
    R = rr.uniform(.27, .36); inside = pr < R * lobe * rr.uniform(.82, 1.18, len(pts)); depth = np.where(inside, .07 + .16 * np.clip(1 - pr / R, 0, 1) + rr.uniform(-.012, .016, len(pts)), 0); tilt = rr.normal(0, .16, (len(pts), 2)) * inside[:, None]
    z = -(depth[idx] + (tilt[idx, 0] * (wx - pts[idx, 0]) + tilt[idx, 1] * (wy - pts[idx, 1]))) + (fine - .5) * .045 * inside[idx] + (q - .5) * .10 * inside[idx]; z = G(z, 2.0); m = G(inside[idx].astype(float), .9)
    gy, gx = np.gradient(z * n / 2); g = gy * .30 + gx * .12; shade = .60 + .30 * np.tanh(g / .42); ao = np.clip((G(z, 14) - z) * 2.6, 0, .55)
    bore = rr.uniform(.060, .078); rb = r * (1 + (q - .5) * .55); hole = np.clip((bore - rb) * 60, 0, 1); near = np.exp(-(np.clip(rb - bore, 0, 9) / .055) ** 1.2) * .75
    cr = np.zeros((n, n))
    for c in range(rr.integers(2, 5)):  # fissures fines, au-dela des eclats
        a = rr.random() * 6.28; px, py = n / 2 + np.cos(a) * R * n * .42, n / 2 + np.sin(a) * R * n * .42; L = int(rr.uniform(.10, .30) * n)
        for st in range(L):
            if st % 9 == 0: a += rr.normal(0, .35)
            px += np.cos(a); py += np.sin(a); jx, jy = int(px), int(py)
            if 0 < jx < n - 1 and 0 < jy < n - 1: cr[jy, jx] = max(cr[jy, jx], 1 - st / L)
    cr = np.clip(G(cr, .8) * 2.0, 0, .8) * (1 - m); col = (shade * (1.06 + .12 * (fine - .5)) - ao) * (1 - near) ; powder = np.clip(1 - np.clip(r - R * .7, 0, 9) / .42, 0, 1) ** 2.2 * np.clip(q * 1.8 - .45, 0, 1) * .55
    rgb = np.where(m > .02, col, .74); rgb = rgb * m + .74 * (1 - m); rgb = rgb * (1 - cr) + .10 * cr; rgb = rgb * (1 - hole) + .015 * hole; rim = np.clip(G(m, 5) - m, 0, 1) * .8  # ombre portee par le bord
    al = np.maximum.reduce([m, hole, cr, powder * (1 - m)]) * np.clip((1 - r) * 8, 0, 1); h.append(np.asarray(Image.fromarray(rgba(np.stack([rgb * 1.28] * 3, -1), al), 'RGBA').resize((256, 256), Image.LANCZOS)))
save(np.hstack(h), 'hole', 92)
n = 256; x, y, r, th = grid(n); q = fbm(n, 5, 7, .6, 7); st = fbm(n, 9, 4, .6, 9); d = r * (1 + .5 * (st - .5)); save(rgba(np.stack([.05 + .06 * q] * 3, -1), np.clip(1.05 - d * 1.15 + (q - .5) * .7, 0, 1) ** 1.6 * .92), 'scorch')
# voile de degats : bords rouges, trainees et gouttes sur la visiere
W, H = 1000, 450; yy, xx = np.mgrid[0:H, 0:W]; u = (xx - W / 2) / (W / 2); v = (yy - H / 2) / (H / 2); q = zoom(fbm(250, 6, 6, .6, 11), (H / 250, W / 250), order=1)[:H, :W]; e = np.hypot(u / 1.02, v / 1.12); a = np.clip((e - .60 + (q - .5) * .35) * 1.7, 0, 1); drops = np.zeros((H, W)); rr = np.random.default_rng(5)
for _ in range(260):
    ang = rr.random() * 6.28; rad = rr.uniform(.72, 1.35); cx = (np.cos(ang) * rad * .5 + .5) * W; cy = (np.sin(ang) * rad * .5 + .5) * H; s = rr.exponential(3.4) + 1
    if 0 < cx < W and 0 < cy < H:
        x0, x1, y0, y1 = int(max(0, cx - 4 * s)), int(min(W, cx + 4 * s + 1)), int(max(0, cy - 4 * s)), int(min(H, cy + 7 * s + 1)); sx, sy = xx[y0:y1, x0:x1] - cx, yy[y0:y1, x0:x1] - cy; drops[y0:y1, x0:x1] = np.maximum(drops[y0:y1, x0:x1], np.clip(1.6 - np.hypot(sx, sy * np.where(sy > 0, .55, 1)) / s, 0, 1))
A = np.maximum(a * .82, drops * .9); shade = .30 + .34 * (1 - a) + .12 * q; Image.fromarray(rgba(np.stack([shade + .10 * drops, shade * .05, shade * .045], -1), A), 'RGBA').save(os.path.join(OUT, 'hurt.webp'), quality=82, method=6)
print({f: os.path.getsize(os.path.join(OUT, f)) // 1024 for f in os.listdir(OUT)})
