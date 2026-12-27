import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from weapons import *
a = sys.argv[sys.argv.index('--') + 1:]
kind, out = a[0], a[1]
reset(); M = std_mats(); P = BUILD[kind](M); world(1.0); sun((35, 25, 15), 3.6)
R = P['root']
if a[2] == 'side':
    camera((-95, 18, 12), (0, 18, -3), 34 if kind == 'pistol' else 60, (1000, 600))
else:
    camera((0, 0, 0), (0, 100, 0), 50, (1000, 450))
    R.location = {'pistol': (5.2, 25.5, -7.6), 'rifle': (8.5, 24, -10.5), 'sniper': (8.5, 24, -12.5)}[kind]
    R.rotation_euler = Euler([math.radians(x) for x in {'pistol': (3, -4, 7), 'rifle': (3, -3, 5), 'sniper': (3, -3, 5)}[kind]])
setup_render(int(a[3]) if len(a) > 3 else 12, scale=100, threads=3); render(out)
