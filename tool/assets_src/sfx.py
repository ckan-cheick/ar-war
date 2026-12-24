"""Synthese de tous les sons du jeu (aucun echantillon externe). python sfx.py <dossier>"""
import numpy as np, wave, sys, os, subprocess
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100; OUT = sys.argv[1]; os.makedirs(OUT, exist_ok=True); R = np.random.default_rng(7)
def T(d): return np.arange(int(d * SR)) / SR
def noise(d): return R.standard_normal(int(d * SR))
def bp(x, lo, hi, o=2):
    if lo <= 0: return sosfilt(butter(o, hi, 'low', fs=SR, output='sos'), x)
    if hi >= SR / 2: return sosfilt(butter(o, lo, 'high', fs=SR, output='sos'), x)
    return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def ex(d, tau, a=.0005): t = T(d); return np.minimum(t / a, 1) * np.exp(-t / tau)
def sweep(d, f0, f1, tau): t = T(d); f = f1 + (f0 - f1) * np.exp(-t / tau); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def add(dst, src, at=0, g=1):
    i = int(at * SR); n = min(len(src), len(dst) - i); dst[i:i + n] += src[:n] * g; return dst
def verb(x, size=.9, wet=.25, lo=150, hi=4500):
    n = noise(size) * np.exp(-T(size) / (size * .22)); n = bp(n, lo, hi)
    for d, g in ((.011, .8), (.023, .6), (.037, .5), (.061, .35)): n[int(d * SR)] += g * 14
    n /= np.sqrt((n ** 2).sum()); y = fftconvolve(np.concatenate([x, np.zeros(int(size * SR))]), n); y = y[:len(x) + int(size * SR)]
    y[:len(x)] += 0; dry = np.concatenate([x, np.zeros(len(y) - len(x))]); return dry + wet * y
def save(name, x, peak=.92, drive=1.0):
    x = np.tanh(x / (np.abs(x).max() + 1e-9) * drive * 1.4); x = x / np.abs(x).max() * peak; f = int(.006 * SR); x[-f:] *= np.linspace(1, 0, f)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def gun(d, crack, body, thump, tail, f=1.0, wet=.35, size=.9):
    x = np.zeros(int(d * SR)); add(x, bp(noise(d), 2500, 22000) * ex(d, .006), 0, 2.2 * crack); add(x, bp(noise(d), 260 * f, 1900 * f) * ex(d, .040), .0005, 2.6 * body)
    add(x, sweep(d, 210 * f, 48 * f, .030) * ex(d, .085, .001), 0, 1.5 * thump); add(x, bp(noise(d), 80, 900 * f) * ex(d, .16), .004, 1.1 * tail)
    x = np.tanh(x * 1.6); return verb(x, size, wet)
def click(d, freqs, tau, n=.6, lo=1500, hi=9000):
    x = bp(noise(d), lo, hi) * ex(d, tau) * n; t = T(d)
    for i, f in enumerate(freqs): x += np.sin(2 * np.pi * f * t + i) * np.exp(-t / (tau * 2.2)) * .28 / (1 + i * .4)
    return x
def seq(d, parts):
    x = np.zeros(int(d * SR))
    for at, s, g in parts: add(x, s, at, g)
    return x

for i in range(3): save(f'pistol_{i}', gun(.42, 1.0, 1.0, .9, .6, 1.12 + .03 * i, .28, .7), .85, 1.6)
for i in range(3): save(f'rifle_{i}', gun(.40, 1.15, 1.2, 1.25, .8, .92 + .03 * i, .30, .75), .92, 2.0)
save('sniper_0', gun(.9, 1.3, 1.4, 1.8, 1.5, .72, .55, 1.6), .97, 2.4)
save('dry', click(.09, (2300, 4100), .008), .5)
scrape = lambda d, lo, hi: bp(noise(d), lo, hi) * np.sin(np.pi * T(d) / d) ** .7
save('mag_out', seq(.34, [(0, click(.1, (1700, 3100), .010), 1), (.05, scrape(.16, 900, 5200), .35), (.20, click(.12, (820, 1500), .018, .5, 500, 4000), .7)]), .6)
save('mag_in', seq(.40, [(0, scrape(.14, 900, 4800), .4), (.13, click(.2, (520, 1150, 2600), .020, .9, 350, 6500), 1.3), (.17, click(.1, (3100, 4700), .008), .7)]), .75)
save('slide', seq(.36, [(0, click(.08, (2100, 3600), .009), .8), (.02, scrape(.09, 1600, 8000), .5), (.13, click(.2, (900, 1900, 3900), .017, 1, 600, 9000), 1.4)]), .75)
save('bolt', seq(.72, [(0, click(.1, (1500, 2700), .011), .9), (.08, scrape(.13, 1300, 7000), .5), (.22, click(.12, (1000, 2300), .014), .9), (.38, scrape(.11, 1300, 7000), .5), (.50, click(.2, (760, 1700, 3300), .019, 1, 500, 8000), 1.4)]), .75)
t = T(.10); save('hit', (np.sin(2 * np.pi * 1850 * t) + .6 * np.sin(2 * np.pi * 2775 * t)) * np.exp(-t / .016) + bp(noise(.10), 3000, 12000) * np.exp(-t / .006) * .8, .55)
t = T(.32); save('headshot', sum(np.sin(2 * np.pi * f * t) * np.exp(-t / u) * g for f, u, g in ((2637, .07, 1), (3951, .05, .7), (5274, .03, .5))) + bp(noise(.32), 2500, 14000) * np.exp(-t / .008), .7)
t = T(.5); save('kill', sum(np.sin(2 * np.pi * f * np.maximum(t - d, 0)) * np.exp(-np.maximum(t - d, 0) / .11) * (t >= d) for f, d in ((659, 0), (988, .07), (1319, .14))) + sweep(.5, 180, 55, .05) * ex(.5, .12) * .9, .7)
save('hurt', gun(.26, .25, 1.0, 1.6, .5, .6, .1, .3), .8, 1.5)
hb = lambda g: sweep(.2, 95, 42, .03) * ex(.2, .055, .004) * g; save('heartbeat', seq(.8, [(0, hb(1), 1), (.24, hb(.8), .8)]), .85)
d = 2.4; b = np.zeros(int(d * SR)); add(b, bp(noise(d), 1200, 16000) * ex(d, .03), 0, 1.3); add(b, bp(noise(d), 60, 700) * ex(d, .35, .003), .002, 3); add(b, sweep(d, 130, 28, .09) * ex(d, .38, .002), 0, 2.6); add(b, bp(noise(d), 1500, 7000) * ex(d, .5, .1) * (R.random(int(d * SR)) > .985), .12, 3); save('explosion', verb(np.tanh(b * 1.5), 1.6, .5), .98, 2.2)
save('pin', seq(.3, [(0, click(.16, (3400, 5200, 6900), .022, .4), 1), (.12, scrape(.12, 2500, 9000), .3)]), .5)
def laser(d, f0, f1): t = T(d); return (np.sign(sweep(d, f0, f1, d * .3)) * .3 + sweep(d, f0 * .5, f1 * .5, d * .3)) * np.exp(-t / (d * .35)) + bp(noise(d), 1500, 9000) * np.exp(-t / .012) * .8
save('drone_fire', verb(gun(.22, .9, .7, .6, .3, 1.6, .1, .3)[:int(.22 * SR)] * .8 + laser(.22, 1500, 240) * .4, .5, .2), .7)
t = T(2.0); rot = sum(np.sin(2 * np.pi * (f * t + .35 * np.sin(2 * np.pi * v * t)) + p) * a for f, v, p, a in ((93, .5, 0, 1), (97, 1, 1, .9), (186, .5, 2, .7), (194, 1.5, .5, .6), (279, 1, 0, .5), (558, .5, 1, .28), (837, 1, 2, .14)))
nz = bp(noise(2.0), 1500, 6000); f = int(.1 * SR); nz[:f] = nz[:f] * np.linspace(0, 1, f) + nz[-f:] * np.linspace(1, 0, f); x = rot + nz * (.8 + .3 * np.sin(2 * np.pi * 93 * t)) * .7; x = x / np.abs(x).max() * .6
with wave.open(os.path.join(OUT, 'drone_loop.wav'), 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
d = 1.3; x = np.zeros(int(d * SR)); add(x, sweep(d, 900, 90, .35) * ex(d, .4) * .5); add(x, bp(noise(d), 100, 1500) * ex(d, .25), .0, 2); add(x, bp(noise(d), 3000, 12000) * ex(d, .02), 0, 1.5); [add(x, click(.12, (700 + 500 * R.random(), 1900 * R.random() + 900), .02), .35 + .13 * i, .7 - .1 * i) for i in range(5)]; save('drone_down', verb(x, .9, .3), .85, 1.5)
save('whizz', bp(noise(.28), 1800, 7000) * np.exp(-((T(.28) - .09) / .045) ** 2), .5)
save('pickup', seq(.45, [(0, click(.12, (900, 1900), .018, .8, 500, 6000), 1), (.09, click(.2, (1318, 2637), .05, .15), 1.3), (.17, click(.25, (1760, 3520), .06, .1), 1.3)]), .65)
save('tap', click(.05, (1500, 2600), .006, .5), .35); save('confirm', seq(.3, [(0, click(.1, (880, 1760), .02, .3), 1), (.07, click(.22, (1318, 2637), .045, .2), 1.2)]), .5)
t = T(.16); save('tick', np.sin(2 * np.pi * 880 * t) * np.exp(-t / .035) + bp(noise(.16), 2000, 8000) * np.exp(-t / .004) * .5, .5)
t = T(.7); save('go', sum(np.sin(2 * np.pi * f * t) * a for f, a in ((880, 1), (1320, .6), (1760, .5))) * np.exp(-t / .16) + sweep(.7, 160, 40, .06) * ex(.7, .2) * 1.2, .7)
def brass(f, d): t = T(d); return sum(np.sin(2 * np.pi * f * k * t * (1 + .0008 * np.sin(31 * t))) / k ** 1.25 for k in range(1, 9)) * np.minimum(t / .04, 1) * np.exp(-np.maximum(t - d * .5, 0) / (d * .22))
drum = gun(.5, .5, .8, 2.4, 1.3, .5, .5, 1.0)
save('victory', verb(seq(3.0, [(at, brass(f, d), .30) for at, d, fs in ((0, .35, (196, 294, 392)), (.32, .3, (196, 294, 392)), (.62, 2.2, (262, 330, 392, 523))) for f in fs] + [(0, drum, .8), (.32, drum, .8), (.62, drum, 1.2)]), 1.6, .35), .85)
save('defeat', verb(seq(3.0, [(at, brass(f, d), .30) for at, d, fs in ((0, .7, (147, 175, 220)), (.7, 2.2, (110, 131, 165))) for f in fs] + [(0, drum, .8), (.7, drum, 1.2)]), 1.6, .4), .8)
save('levelup', verb(seq(1.2, [(i * .08, click(.6, (f, 2 * f), .09, .1), 1) for i, f in enumerate((523, 659, 784, 1047, 1319))]), .9, .3), .6)
# ambiance de menu : nappe grave + pulsation, bouclable
d = 24.0; t = T(d); beat = .75; x = np.zeros(len(t))
for bar, (root, third, fifth) in enumerate(((55, 65.4, 82.4), (43.65, 55, 65.4), (49, 58.27, 73.4), (41.2, 49, 61.7))):
    m = np.clip(1 - np.abs(((t - bar * 6 - 3 + d / 2) % d) - d / 2) / 3.6, 0, 1); m = m * m * (3 - 2 * m)
    for f in (root, root * 2.003, third * 2, fifth * 2, root * 4.01): x += m * (np.sin(2 * np.pi * f * t) + .45 * np.sin(4 * np.pi * f * t + 1) + .25 * np.sin(6 * np.pi * f * t)) * .16
for i in range(int(d / beat)):
    at = i * beat; add(x, sweep(.4, 110, 38, .035) * ex(.4, .10, .002), at, .9 if i % 4 == 0 else .30)
    if i % 4 == 2: add(x, bp(noise(.3), 1200, 6000) * ex(.3, .05), at, .22)
    for h in (0, .375): add(x, bp(noise(.05), 7000, 15000) * ex(.05, .012), at + h, .10)
x = np.tanh(x * .8); save('menu', x, .7); src = os.path.join(OUT, 'menu.wav'); subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-c:a', 'libvorbis', '-q:a', '4', os.path.join(OUT, 'menu.ogg')], check=True); os.remove(src)
print(len(os.listdir(OUT)), sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)) // 1024, 'Ko')
# impacts dans un mur : claquement sec, corps mat, puis eclats qui retombent ; douille en laiton qui rebondit
R = np.random.default_rng(71)
for i in range(3):
    d = .75; x = np.zeros(int(d * SR)); add(x, bp(noise(d), 1800, 11000) * ex(d, .007), 0, 1.8); add(x, bp(noise(d), 220 + 60 * i, 1300) * ex(d, .028), .001, 2.2); add(x, sweep(d, 260, 90, .02) * ex(d, .035), 0, .9)
    for k in range(16): at = .07 + .55 * R.random() ** 1.4; add(x, bp(noise(.03), 1500 + 2500 * R.random(), 9000) * ex(.03, .003 + .004 * R.random()), at, .55 * (1 - at) * R.random())
    save(f'impact_{i}', verb(x, .5, .16)[:int(.95 * SR)], .8, 1.3)
def ting(f, tau): t = T(.25); return sum(np.sin(2 * np.pi * f * k * t) * np.exp(-t / (tau / k ** .5)) * g for k, g in ((1, 1), (1.51, .6), (2.32, .5), (3.1, .25)))
x = np.zeros(int(.7 * SR)); [add(x, ting(3900 * R.uniform(.93, 1.08), .035) + click(.25, (5200,), .004, .5), at, g) for at, g in ((0, 1), (.13, .6), (.21, .38), (.265, .22), (.30, .13))]; save('shell', x, .55)
# 1.8 : fusil a pompe, mitraillette, grenades speciales, series d'eliminations, visions
R = np.random.default_rng(180)
save('shotgun_0', gun(.7, 1.2, 1.6, 2.0, 1.4, .66, .5, 1.3), .97, 2.4)
save('pump', seq(.42, [(0, click(.12, (780, 1650, 3100), .016, 1, 450, 7000), 1.2), (.04, scrape(.10, 900, 5200), .5), (.19, scrape(.09, 1000, 6000), .5), (.27, click(.15, (620, 1400, 2900), .020, 1, 380, 7500), 1.5)]), .8)
for i in range(3): save(f'smg_{i}', gun(.30, 1.1, .95, .8, .45, 1.28 + .04 * i, .22, .55), .84, 1.7)
d = 3.2; t = T(d); x = sum(np.sin(2 * np.pi * f * t) * a for f, a in ((3950, 1), (3962, .6), (6120, .25))) * np.exp(-t / 1.0) * .55; add(x, bp(noise(.5), 900, 18000) * ex(.5, .025), 0, 2.6); add(x, sweep(.5, 170, 40, .05) * ex(.5, .13), 0, 1.4); save('blind', x, .85, 1.3)
d = 2.6; t = T(d); x = bp(noise(d), 1400, 9000) * np.minimum(t / .05, 1) * np.exp(-t / .9); add(x, click(.12, (700, 1500), .02, .8, 400, 5000), 0, 2); save('hiss', x, .6)
d = 1.6; t = T(d); gate = np.repeat(R.random(int(d * 45) + 1), SR // 45 + 1)[:len(t)]; x = bp(noise(d), 700, 9000) * (.25 + gate) + np.sign(np.sin(2 * np.pi * (180 + 900 * gate) * t)) * .16 * (gate > .55); save('jam', x * np.minimum(t / .02, 1) * np.minimum((d - t) / .3, 1), .55)
d = 1.5; t = T(d); f = np.where((t % .5) < .25, 620, 830); x = np.sin(2 * np.pi * np.cumsum(f) / SR); x = np.tanh(3 * x) * (((t % .5) % .25) < .235); save('alarm', verb(bp(x, 300, 3500), .7, .25), .6)
d = 3.4; t = T(d); env = np.exp(-((t - 1.5) / .55) ** 2); x = bp(noise(d), 90, 1500) * env * 1.6 + bp(noise(d), 1500, 7000) * np.exp(-((t - 1.35) / .35) ** 2) * .8; ph = np.cumsum(420 - 260 / (1 + np.exp(-(t - 1.5) * 6))) / SR; x += np.sin(2 * np.pi * ph) * env * .25; save('jet', x, .85, 1.4)
save('vision', seq(.55, [(0, click(.06, (1900, 3300), .007), .7), (.03, sweep(.5, 1400, 5200, .12) * ex(.5, .16, .03), .35)]), .4)
save('reward', verb(seq(1.0, [(i * .09, click(.5, (f, 2 * f), .08, .15), 1) for i, f in enumerate((587, 880, 1175))] + [(.0, sweep(.5, 150, 45, .06) * ex(.5, .16), 1.0)]), .8, .3), .7)
