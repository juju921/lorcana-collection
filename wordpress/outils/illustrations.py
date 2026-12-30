#!/usr/bin/env python3
"""Dessine les illustrations des articles de départ (dessins originaux, sans image Disney).

Usage : illustrations.py DOSSIER. Écrit un SVG par article ; outils/illustrations.js les convertit en WebP.
"""
import math, pathlib, random, sys

W, H = 1600, 900
NUIT, OR, CLAIR = '#0d0f21', '#e2b04a', '#f5ecd8'
R = random.Random(15)
f = lambda n: ('%.1f' % n).rstrip('0').rstrip('.')
pts = lambda l: ' '.join(f(x) + ',' + f(y) for x, y in l)
poly = lambda l, fill, plus='': f'<polygon points="{pts(l)}" fill="{fill}" {plus}/>'
rect = lambda x, y, w, h, fill, plus='': f'<rect x="{f(x)}" y="{f(y)}" width="{f(w)}" height="{f(h)}" fill="{fill}" {plus}/>'
rond = lambda x, y, r, fill, plus='': f'<circle cx="{f(x)}" cy="{f(y)}" r="{f(r)}" fill="{fill}" {plus}/>'
trace = lambda d, fill='none', plus='': f'<path d="{d}" fill="{fill}" {plus}/>'


def hexa(x, y, r, fill, plus=''):
    return poly([(x + r * math.sin(a * math.pi / 3), y - r * math.cos(a * math.pi / 3)) for a in range(6)], fill, plus)


def degrade(i, stops, x2=0, y2=1):
    return f'<linearGradient id="{i}" x1="0" y1="0" x2="{x2}" y2="{y2}">' + ''.join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{a}"/>' for o, c, a in stops) + '</linearGradient>'


def halo(i, couleur, force=1):
    return f'<radialGradient id="{i}"><stop offset="0" stop-color="{couleur}" stop-opacity="{force}"/><stop offset=".45" stop-color="{couleur}" stop-opacity="{force * .35}"/><stop offset="1" stop-color="{couleur}" stop-opacity="0"/></radialGradient>'


def etoiles(n, bas, couleur='#fff'):
    return ''.join(rond(R.uniform(0, W), R.uniform(0, bas), R.choice([1, 1.3, 1.8, 2.6]), couleur, f'opacity="{R.uniform(.25, .9):.2f}"') for _ in range(n))


def crete(base, haut, pas, rugueux=1):
    """Ligne de relief déchiquetée de gauche à droite."""
    x, l = -20, []
    while x < W + 40:
        l.append((x, base - R.uniform(0, haut)))
        x += pas * R.uniform(.5, 1.5) * rugueux
    return l


def page(defs, corps, brume='#ffffff', force=.16):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}"><defs>
<filter id="flou" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="14"/></filter>
<filter id="doux" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="4"/></filter>
<filter id="brume" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".0022 .008" numOctaves="4" seed="8"/><feColorMatrix values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  2.6 0 0 0 -1.05"/></filter>
<filter id="grain" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".85" numOctaves="2" seed="3"/><feColorMatrix values="0 0 0 0 .5  0 0 0 0 .5  0 0 0 0 .5  0 1.1 0 0 -.38"/></filter>
<mask id="mbrume"><rect width="{W}" height="{H}" filter="url(#brume)"/></mask>{defs}</defs>
{corps.replace('<!--brume-->', f'<rect width="{W}" height="{H}" fill="{brume}" opacity="{force}" mask="url(#mbrume)"/>')}
<rect width="{W}" height="{H}" filter="url(#grain)" opacity=".22" style="mix-blend-mode:overlay"/></svg>'''


def flamme(x, y, t, a, b):
    ext = f'M{f(x)} {f(y)}c{f(-.55*t)} {f(-.1*t)} {f(-.6*t)} {f(-.75*t)} {f(-.12*t)} {f(-1.15*t)}c{f(-.02*t)} {f(.28*t)} {f(.16*t)} {f(.34*t)} {f(.2*t)} {f(.12*t)}c{f(.06*t)} {f(-.4*t)} {f(-.06*t)} {f(-.62*t)} {f(.02*t)} {f(-.95*t)}c{f(.5*t)} {f(.6*t)} {f(.72*t)} {f(1.72*t)} {f(-.1*t)} {f(1.98*t)}z'
    return rond(x, y - t * .8, t * 2.6, 'url(#hf)') + trace(ext, a) + f'<g transform="translate({f(x)} {f(y)}) scale(.52) translate({f(-x)} {f(-y)})">{trace(ext, b)}</g>'


def encresombre():
    d = degrade('ciel', [(0, '#0a0818', 1), (.5, '#2a1658', 1), (.72, '#3f55b8', 1), (1, '#0c1030', 1)]) + halo('hf', '#5fc8ff', .75) + halo('hg', '#8f7bff', .9) \
        + degrade('encre', [(0, '#bfeaff', 1), (.25, '#4b8dff', 1), (1, '#5a1f9e', 1)]) + degrade('roc', [(0, '#1d1445', 1), (1, '#080716', 1)]) + degrade('roc2', [(0, '#2c2166', 1), (1, '#140e35', 1)])
    c = rect(0, 0, W, H, 'url(#ciel)') + rond(1080, 470, 620, 'url(#hg)')
    # Voûte et piliers lointains
    for y, h, p, col in ((0, 190, 60, '#1d1349'), (0, 130, 45, '#120b30')):
        l = [(x, y + (h - (hh - 0)) * 1.0) for x, hh in crete(h, h, p)]
        c += poly([(-20, -10)] + [(x, max(20, yy) + (170 if (x < 420 or x > 1420) else 0)) for x, yy in l] + [(W + 40, -10)], col)
    c += '<!--brume-->'
    # Citadelle
    T = '#150d38'
    c += poly([(840, 610), (900, 520), (960, 500), (1000, 455), (1160, 455), (1200, 500), (1260, 520), (1330, 610)], T)
    for x, w, h in ((912, 36, 130), (962, 42, 215), (1024, 34, 165), (1056, 48, 330), (1110, 34, 190), (1156, 42, 240), (1212, 36, 120)):
        c += poly([(x, 560), (x + 3, 560 - h), (x + w / 2, 560 - h - w * 1.9), (x + w - 3, 560 - h), (x + w, 560)], T)
        for k in range(int(h // 60)):
            c += rect(x + w / 2 - 2.5, 560 - h + 26 + k * 42, 5, 15, '#9fe0ff', 'opacity=".9"')
    c += flamme(1080, 172, 46, '#3f9dff', '#e4fbff')
    c += trace('M1052 600v-62a28 34 0 0 1 56 0v62z', '#bfeaff') + rond(1080, 570, 120, 'url(#hf)')
    # Fleuve d'encre
    c += trace('M1046 598h68c24 34-116 54-70 96 60 52 330 62 220 150-30 26-60 44-80 66H250c120-96 420-92 560-168 96-54 40-84 130-108 50-14 92-16 106-36z', 'url(#encre)')
    for y, x1, x2 in ((650, 1010, 1070), (700, 900, 1060), (752, 780, 1010), (792, 960, 1210), (820, 560, 860), (862, 470, 800), (858, 900, 1130)):
        c += trace(f'M{x1} {y}q{(x2-x1)/2} -9 {x2-x1} 0', 'none', 'stroke="#e6f8ff" stroke-width="3" stroke-linecap="round" opacity=".55"')
    # Berges
    c += poly([(-20, 910), (-20, 560)] + [(x, y) for x, y in ((70, 590), (160, 560), (240, 622), (360, 610), (470, 668), (610, 650), (720, 690), (640, 730), (420, 770), (300, 830), (200, 910))], 'url(#roc2)')
    c += poly([(1620, 910), (1620, 520), (1540, 560), (1480, 540), (1400, 610), (1290, 622), (1180, 640), (1230, 690), (1380, 730), (1350, 800), (1240, 910)], 'url(#roc2)')
    c += poly([(-20, 910), (-20, 690), (60, 660), (140, 742), (230, 730), (300, 820), (380, 850), (420, 910)], 'url(#roc)')
    c += poly([(1620, 910), (1620, 640), (1560, 610), (1500, 720), (1440, 742), (1400, 830), (1330, 910)], 'url(#roc)')
    for x, y, t in ((330, 612, 24), (560, 652, 17), (1300, 618, 17), (1470, 545, 26), (150, 562, 32)):
        c += rect(x - t * .16, y - t * .4, t * .32, t * 1.8, '#0b0820') + poly([(x - t * .6, y - t * .75), (x + t * .6, y - t * .75), (x + t * .3, y - t * .2), (x - t * .3, y - t * .2)], '#0b0820') + flamme(x, y - t * .7, t, '#3f9dff', '#e4fbff')
    for _ in range(70):
        c += rond(R.gauss(1080, 380), R.uniform(120, 860), R.uniform(1.2, 3.6), '#bfeaff', f'opacity="{R.uniform(.2, .8):.2f}"')
    return page(d, c, '#7d8cff', .3)


def lyon():
    d = degrade('ciel', [(0, '#1b1746', 1), (.38, '#7a2a68', 1), (.62, '#e2574f', 1), (.8, '#ffc76b', 1)]) + halo('sol', '#fff0b8', 1) + degrade('eau', [(0, '#f08a55', 1), (.35, '#9a3560', 1), (1, '#1a1644', 1)]) + degrade('col', [(0, '#5b2560', 1), (1, '#3b1a52', 1)])
    c = rect(0, 0, W, H, 'url(#ciel)') + etoiles(80, 260) + '<!--brume-->' + rond(560, 560, 520, 'url(#sol)', 'opacity=".75"') + rond(560, 560, 62, '#fff3c9')
    # Colline de Fourvière
    c += trace('M-20 640C200 560 420 610 640 560 800 520 900 420 1080 396c170-22 330 40 560 90V720H-20z', 'url(#col)')
    B = '#2a1244'
    # Basilique : nef et quatre tours
    c += rect(1010, 300, 190, 130, B) + poly([(1000, 302), (1105, 246), (1210, 302)], B)
    for x in (984, 1040, 1150, 1206):
        g = 1 if x in (984, 1206) else .92
        c += poly([(x - 17, 430), (x - 14, 430 - 205 * g), (x + 14, 430 - 205 * g), (x + 17, 430)], B) + rect(x - 20, 430 - 216 * g, 40, 13, B) + ''.join(rect(x - 20 + k * 14, 430 - 228 * g, 10, 14, B) for k in range(3))
        c += rect(x - 3, 430 - 180 * g, 6, 26, '#ffd98a')
    for x in range(1062, 1140, 19):
        c += trace(f'M{x} 400v-34a6 8 0 0 1 12 0v34z', '#ffd98a')
    c += rond(1105, 296, 11, '#ffd98a')
    # Tour métallique
    c += poly([(1318, 420), (1336, 200), (1340, 120), (1344, 200), (1362, 420)], 'none', f'stroke="{B}" stroke-width="5"')
    for k in range(7):
        y = 400 - k * 30; w = 20 - k * 2
        c += trace(f'M{1340-w} {y}L{1340+w-2} {y-30}M{1340+w} {y}L{1340-w+2} {y-30}', 'none', f'stroke="{B}" stroke-width="3"')
    for _ in range(120):
        x = R.uniform(760, 1600); y = 470 + abs(x - 1120) * .12 + R.uniform(0, 60)
        c += rond(x, y, R.uniform(8, 24), R.choice(['#3a1a50', '#331648', '#46205a']))
    # Immeubles des quais
    x = -10
    while x < W:
        w, h = R.uniform(48, 92), R.uniform(120, 200)
        col = R.choice(['#3b1a4d', '#45204f', '#331747', '#512653'])
        y = 700 - h
        c += rect(x, y, w + 1, h, col) + poly([(x - 3, y), (x + 9, y - 24), (x + w - 9, y - 24), (x + w + 3, y)], '#26103c') + rect(x + w * .6, y - 40, 9, 22, '#26103c')
        for i in range(int(w // 17)):
            for j in range(int(h // 31)):
                c += rect(x + 8 + i * 17, y + 14 + j * 31, 7.5, 15, '#ffd98a' if R.random() < .5 else '#241038', f'opacity="{R.uniform(.7, 1):.2f}"')
        x += w
    c += rect(0, 696, W, 210, 'url(#eau)')
    for _ in range(120):
        x, y = R.uniform(0, W), R.uniform(712, 895)
        c += rect(x, y, R.uniform(18, 90) * (y - 640) / 160, 2.6, R.choice(['#ffd98a', '#ffb066', '#ff8f6b']), f'opacity="{R.uniform(.15, .6):.2f}" rx="1.3"')
    # Pont de pierre
    pont = 'M-20 716C400 676 1200 676 1620 716V764'
    d2 = pont
    for k in range(5):
        a = 1600 - k * 330
        d2 += f'H{a}a138 96 0 0 0 -276 0'
    c += trace(d2 + 'H-20z', '#1d0c33') + trace('M-20 712C400 672 1200 672 1620 712', 'none', 'stroke="#3d1c50" stroke-width="9"')
    for k in range(11):
        x = 30 + k * 154; y = 706 - 29 * (1 - ((x - 800) / 800) ** 2)
        c += rect(x - 2.5, y - 52, 5, 52, '#1d0c33') + rond(x, y - 58, 34, 'url(#sol)', 'opacity=".8"') + rond(x, y - 58, 7, '#fff3c9')
    return page(d, c, '#ffb38a', .3)


def boosters():
    iris = [(0, '#ff7eb6', 1), (.18, '#ffc27a', 1), (.36, '#fff59a', 1), (.54, '#86f0c1', 1), (.74, '#7cc4ff', 1), (1, '#c495ff', 1)]
    d = '<radialGradient id="fond" cx=".5" cy=".52" r=".75"><stop offset="0" stop-color="#4f3b9c"/><stop offset=".5" stop-color="#221c58"/><stop offset="1" stop-color="#0d0f21"/></radialGradient>' + degrade('iris', iris, 1, 1) + degrade('iris2', iris[::-1], 1, .6) + halo('hg', '#fff', .8) \
        + degrade('pli', [(0, '#fff', .55), (.12, '#fff', 0), (.3, '#120b30', .3), (.42, '#fff', .35), (.6, '#fff', 0), (.85, '#120b30', .35), (1, '#fff', .3)], 1, .15) + degrade('or', [(0, '#fff0c0', 1), (.5, OR, 1), (1, '#9b6a1c', 1)], 1, 1)
    c = rect(0, 0, W, H, 'url(#fond)')
    for k in range(24):
        a = k * math.pi / 12 + .06
        c += poly([(800, 470), (800 + 1300 * math.cos(a), 470 + 1300 * math.sin(a)), (800 + 1300 * math.cos(a + .11), 470 + 1300 * math.sin(a + .11))], '#b9a6ff', 'opacity=".09"')
    c += rond(800, 460, 560, 'url(#hg)', 'opacity=".55"')

    def paquet(x, y, ang, g, encre):
        w, h = 330, 560
        bord = [(-w/2 + i * w / 22, -h/2 + (0 if i % 2 else 12)) for i in range(23)] + [(w/2 - i * w / 22, h/2 - (0 if i % 2 else 12)) for i in range(23)]
        s = f'<g transform="translate({x} {y}) rotate({ang})">' + poly([(a + 16, b + 26) for a, b in bord], '#05040f', 'opacity=".5" filter="url(#flou)"') + poly(bord, f'url(#{g})')
        s += rect(-w/2 + 24, -h/2 + 74, w - 48, h - 148, '#15133a', 'opacity=".9" rx="14"')
        for k in range(3):
            s += hexa(0, -20, 132 - k * 17, 'none', f'stroke="url(#or)" stroke-width="{7 - 2 * k}" opacity="{1 - k * .25}"')
        s += hexa(0, -20, 82, encre) + poly([(0, -102), (71, -61), (0, -20)], '#fff', 'opacity=".28"') + poly([(0, 62), (-71, 21), (0, -20)], '#000', 'opacity=".22"')
        s += ''.join(hexa(-62 + 31 * k, 168, 11, col) for k, col in enumerate(('#f4b223', '#a65db5', '#36ac5a', '#e23b55', '#2a9bdc')))
        s += poly(bord, 'url(#pli)', 'style="mix-blend-mode:soft-light"') + rect(-w/2, -h/2 + 44, w, 3, '#fff', 'opacity=".5"') + rect(-w/2, h/2 - 47, w, 3, '#fff', 'opacity=".5"')
        return s + '</g>'
    c += paquet(470, 500, -15, 'iris2', '#a65db5') + paquet(1130, 500, 15, 'iris2', '#2a9bdc') + paquet(800, 460, 0, 'iris', '#e23b55')
    for _ in range(46):
        x, y, t = R.uniform(60, W - 60), R.uniform(40, H - 40), R.uniform(5, 21)
        c += trace(f'M{f(x)} {f(y-t)}Q{f(x)} {f(y)} {f(x+t)} {f(y)}Q{f(x)} {f(y)} {f(x)} {f(y+t)}Q{f(x)} {f(y)} {f(x-t)} {f(y)}Q{f(x)} {f(y)} {f(x)} {f(y-t)}z', '#fff', f'opacity="{R.uniform(.4, 1):.2f}"')
    return page(d, c)


def champion():
    d = degrade('ciel', [(0, '#123a5c', 1), (.35, '#1f8a86', 1), (.6, '#ffd07a', 1), (.72, '#ff9a5c', 1)]) + halo('sol', '#fff6cf', 1) + degrade('mer', [(0, '#ffc877', 1), (.3, '#2a9a8f', 1), (1, '#0c2e4c', 1)]) \
        + degrade('or', [(0, '#fff3c4', 1), (.35, '#f3c65c', 1), (.65, '#c98a26', 1), (1, '#fbd979', 1)], 1, 0) + degrade('orb', [(0, '#8a5716', 1), (.5, '#e2b04a', 1), (1, '#6e430f', 1)], 1, 0) + degrade('vol', [(0, '#24566b', 1), (1, '#2f8080', 1)])
    c = rect(0, 0, W, H, 'url(#ciel)') + etoiles(40, 200) + rond(800, 520, 640, 'url(#sol)', 'opacity=".9"')
    for k in range(20):
        a = math.pi + k * math.pi / 20 + .04
        c += poly([(800, 520), (800 + 1400 * math.cos(a), 520 + 1400 * math.sin(a)), (800 + 1400 * math.cos(a + .075), 520 + 1400 * math.sin(a + .075))], '#fff6cf', 'opacity=".14"')
    c += '<!--brume-->' + rond(800, 520, 196, '#fff6d6')
    c += trace('M-20 612C160 560 330 420 420 366l34 12 40-14C600 420 720 560 900 612z', 'url(#vol)') + trace('M900 612c140-30 260-120 340-150l60 4c100 50 200 110 340 130v16z', '#2f7780')
    c += rect(0, 608, W, 300, 'url(#mer)')
    for _ in range(130):
        y = R.uniform(616, 890); x = R.gauss(800, 130 + (y - 600) * 1.6)
        c += rect(x - 30, y, R.uniform(20, 110) * (y - 540) / 190, 3, '#fff0c4', f'opacity="{R.uniform(.2, .75):.2f}" rx="1.5"')

    def palmier(x, y, h, pench, g):
        X, Y = x + pench, y - h
        s = trace(f'M{x-15*g} {y}Q{x+pench*.1-6} {y-h*.55} {X-5*g} {Y}h{f(10*g)}Q{x+pench*.1+20*g} {y-h*.5} {x+17*g} {y}z', '#0b2536')
        for a in (-172, -148, -118, -80, -48, -20, 8, 188, 28):
            t = math.radians(a); L = 235 * g * (.85 + .15 * math.cos(t * 2)); ex, ey = X + L * math.cos(t), Y + L * math.sin(t) * .62 + 75 * g
            mx, my = X + L * .55 * math.cos(t), Y + L * .8 * math.sin(t) - 38 * g
            s += trace(f'M{f(X)} {f(Y)}Q{f(mx)} {f(my)} {f(ex)} {f(ey)}Q{f(mx)} {f(my+48*g)} {f(X)} {f(Y+10*g)}z', '#0b2536')
        return s + ''.join(rond(X + k * 14 * g, Y + 14 * g, 10 * g, '#143446') for k in (-1, 0, 1))
    c += palmier(170, 920, 560, 90, 1.25) + palmier(1430, 920, 620, -70, 1.3) + palmier(1590, 920, 420, -40, 1)
    # Trophée
    c += f'<ellipse cx="800" cy="846" rx="230" ry="22" fill="#061a2a" opacity=".55" filter="url(#doux)"/>'
    c += trace('M640 300C520 290 500 460 690 500l10-32C590 440 570 340 646 336z', 'url(#or)') + trace('M960 300c120-10 140 160-50 200l-10-32c110-28 130-128 54-132z', 'url(#or)')
    c += trace('M626 262h348c4 190-44 312-132 336v78c0 24 66 30 72 62H686c6-32 72-38 72-62v-78c-88-24-136-146-132-336z', 'url(#or)') + rect(612, 246, 376, 28, 'url(#or)', 'rx="12"')
    c += rect(664, 738, 272, 34, 'url(#orb)', 'rx="5"') + rect(636, 770, 328, 76, '#1c2046', 'rx="6"') + rect(636, 770, 328, 6, OR) + rect(752, 794, 96, 28, OR, 'rx="3"')
    c += hexa(800, 404, 92, '#7a4a12') + hexa(800, 400, 84, '#1c2046') + trace('M800 340l17 42 45 3-35 29 11 44-38-24-38 24 11-44-35-29 45-3z', '#ffe9a6') + trace('M664 286c0 130 22 210 70 262', 'none', 'stroke="#fff" stroke-width="14" stroke-linecap="round" opacity=".55"')
    for _ in range(70):
        x, y = R.uniform(120, 1480), R.uniform(30, 640)
        c += f'<g transform="translate({f(x)} {f(y)}) rotate({R.randint(0, 180)})">' + rect(-9, -4, R.uniform(10, 22), 8, R.choice(['#f4b223', '#a65db5', '#36ac5a', '#e23b55', '#2a9bdc', '#fff']), 'rx="1.5"') + '</g>'
    return page(d, c, '#fff', .3)


def livre():
    d = '<radialGradient id="fond" cx=".5" cy=".5" r=".75"><stop offset="0" stop-color="#8d3f9e"/><stop offset=".45" stop-color="#3a1a5e"/><stop offset="1" stop-color="#100b28"/></radialGradient>' + halo('hg', '#ffb7f3', .8) \
        + degrade('cuir', [(0, '#a33a55', 1), (.5, '#7a2140', 1), (1, '#43102b', 1)], 1, 1) + degrade('or', [(0, '#fff0c0', 1), (.5, OR, 1), (1, '#8d5f18', 1)], 1, 1) + degrade('fer', [(0, '#e9edf6', 1), (.45, '#8791a8', 1), (1, '#454c66', 1)], .4, 1)
    c = rect(0, 0, W, H, 'url(#fond)') + '<!--brume-->' + rond(800, 450, 620, 'url(#hg)')
    for k in range(3):
        c += f'<circle cx="800" cy="450" r="{350 + k * 46}" fill="none" stroke="#f3b6ff" stroke-width="{3 - k * .8:.1f}" stroke-dasharray="{(60, 14, 4)[k]} {(22, 20, 16)[k]}" opacity="{.6 - k * .13:.2f}"/>'
    for k in range(12):
        a = k * math.pi / 6
        c += hexa(800 + 396 * math.cos(a), 450 + 396 * math.sin(a), 15, '#f3b6ff', 'opacity=".75"')
    c += '<g transform="rotate(-8 800 450)">' + rect(610, 210, 420, 520, '#07051a', 'opacity=".55" filter="url(#flou)"')
    c += poly([(612, 194), (988, 194), (1016, 214), (1016, 716), (988, 722), (612, 722)], '#efe0bd') + ''.join(trace(f'M{990+k*5} {198+k*3}V{720-k}', 'none', 'stroke="#b99b63" stroke-width="1.6"') for k in range(5))
    c += rect(584, 180, 408, 540, 'url(#cuir)', 'rx="14"') + rect(584, 180, 52, 540, '#2c0a1e', 'opacity=".55" rx="14"')
    c += rect(658, 204, 312, 492, 'none', 'rx="8" stroke="url(#or)" stroke-width="6"') + rect(672, 218, 284, 464, 'none', 'rx="4" stroke="url(#or)" stroke-width="2"')
    for x, y, sx, sy in ((658, 204, 1, 1), (970, 204, -1, 1), (658, 696, 1, -1), (970, 696, -1, -1)):
        c += f'<g transform="translate({x} {y}) scale({sx} {sy})">' + trace('M-6 -6h84c-10 46-38 74-84 84z', 'url(#or)') + rond(20, 20, 8, '#7a2140') + '</g>'
    # Boussole : le livre d'aventure
    c += rond(814, 330, 78, 'none', 'stroke="url(#or)" stroke-width="5"')
    for a, r, col in [(k * 90 + 45, 46, '#c98a26') for k in range(4)] + [(k * 90, 74, '#ffe6a3') for k in range(4)]:
        c += f'<g transform="translate(814 330) rotate({a})">' + poly([(0, -r), (13, 0), (-13, 0)], col) + poly([(0, -r), (13, 0), (0, 0)], '#7d5214', 'opacity=".6"') + '</g>'
    c += '</g>'

    def chaine(x1, y1, x2, y2):
        n = int(math.hypot(x2 - x1, y2 - y1) // 43); a = math.degrees(math.atan2(y2 - y1, x2 - x1)); s = ''
        for k in range(n + 1):
            x, y = x1 + (x2 - x1) * k / n, y1 + (y2 - y1) * k / n
            s += f'<g transform="translate({f(x)} {f(y)}) rotate({a:.1f})">' + (rect(-31, -15, 62, 30, 'none', 'rx="15" stroke="#1a1230" stroke-width="17" opacity=".5"') + rect(-31, -15, 62, 30, 'none', 'rx="15" stroke="url(#fer)" stroke-width="11"') if k % 2 else rect(-29, -6, 58, 12, 'url(#fer)', 'rx="6" stroke="#1a1230" stroke-width="2"')) + '</g>'
        return s
    c += chaine(-30, 130, 1630, 800) + chaine(-30, 800, 1630, 130)
    # Cadenas
    c += trace('M738 474v-46a62 62 0 0 1 124 0v46', 'none', 'stroke="#1a1230" stroke-width="34"') + trace('M738 474v-46a62 62 0 0 1 124 0v46', 'none', 'stroke="url(#fer)" stroke-width="24"')
    c += hexa(800, 540, 122, '#1a1230') + hexa(800, 540, 112, 'url(#or)') + hexa(800, 540, 90, 'none', 'stroke="#7d5214" stroke-width="4"') + rond(800, 524, 20, '#2c1030') + poly([(791, 530), (809, 530), (816, 584), (784, 584)], '#2c1030')
    return page(d, c, '#ff9be8', .28)


def rotation():
    d = '<radialGradient id="fond" cx=".5" cy="1" r="1.05"><stop offset="0" stop-color="#2f8fd0"/><stop offset=".45" stop-color="#1d3f8c"/><stop offset="1" stop-color="#0d0f21"/></radialGradient>' + halo('hg', '#9fe0ff', .9) + degrade('or', [(0, '#fff0c0', 1), (.5, OR, 1), (1, '#9b6a1c', 1)], 1, 1) + degrade('dos', [(0, '#2c3a86', 1), (1, '#161a48', 1)], 1, 1) + degrade('gris', [(0, '#3a4166', 1), (1, '#1c2040', 1)], 1, 1)
    c = rect(0, 0, W, H, 'url(#fond)') + etoiles(170, 620, '#cfe9ff') + '<!--brume-->' + rond(800, 960, 700, 'url(#hg)', 'opacity=".8"')
    cx, cy = 800, 1010
    for r, w, dash in ((800, 2, '4 14'), (430, 4, ''), (395, 2, '26 12')):
        c += f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="#ffe6a3" stroke-width="{w}" stroke-dasharray="{dash}" opacity=".7"/>'
    for k in range(60):
        a = math.radians(180 + k * 3); l = 26 if k % 5 == 0 else 12
        c += trace(f'M{f(cx+430*math.cos(a))} {f(cy+430*math.sin(a))}L{f(cx+(430-l)*math.cos(a))} {f(cy+(430-l)*math.sin(a))}', 'none', 'stroke="#ffe6a3" stroke-width="4" opacity=".8"')
    c += poly([(cx - 20, cy - 60), (cx, cy - 385), (cx + 20, cy - 60)], 'url(#or)') + hexa(cx, cy - 160, 60, 'url(#or)') + hexa(cx, cy - 160, 42, '#1c2046')

    def carte(x, y, ang, n, sortie=False, g=1):
        w, h = 190 * g, 266 * g
        s = f'<g transform="translate({f(x)} {f(y)}) rotate({f(ang)})"' + (' opacity=".82"' if sortie else '') + '>' + rect(-w/2 + 8, -h/2 + 14, w, h, '#04061a', f'opacity=".5" rx="{f(14*g)}" filter="url(#doux)"')
        s += rect(-w/2, -h/2, w, h, 'url(#gris)' if sortie else 'url(#dos)', f'rx="{f(14*g)}" stroke="{"#6d749c" if sortie else OR}" stroke-width="{f(6*g)}"')
        s += hexa(0, 0, 66 * g, '#565d86' if sortie else 'url(#or)') + hexa(0, 0, 56 * g, 'none', f'stroke="{"#2a2f52" if sortie else "#7d5214"}" stroke-width="2"')
        return s + f'<text y="{f(25*g)}" text-anchor="middle" font-family="Marcellus" font-size="{f(70*g)}" fill="{"#c3c6df" if sortie else "#1c2046"}">{n}</text></g>'
    for k, n in enumerate((14, 13, 12, 11, 10, 9)):
        a = math.radians(-158 + k * 20.5)
        c += carte(cx + 640 * math.cos(a), cy + 640 * math.sin(a), math.degrees(a) + 90, n)
    # Les quatre chapitres qui quittent la roue
    for x, y, a, n, g in ((1330, 560, 48, 8, .82), (1478, 380, 74, 7, .7), (1392, 190, 22, 6, .6), (1530, 84, 58, 5, .5)):
        c += carte(x, y, a, n, True, g)
    return page(d, c, '#8fd3ff', .25)



def defaut():
    d = '<radialGradient id="fond" cx=".5" cy=".5" r=".8"><stop offset="0" stop-color="#343a72"/><stop offset=".6" stop-color="#1c2046"/><stop offset="1" stop-color="#0d0f21"/></radialGradient>' + halo('hg', '#c3c6df', .7)
    c = rect(0, 0, W, H, 'url(#fond)') + etoiles(150, H, '#dfe2ff') + '<!--brume-->' + rond(800, 450, 520, 'url(#hg)', 'opacity=".6"')
    for k, col in enumerate(('#f4b223', '#a65db5', '#36ac5a', '#e23b55', '#2a9bdc', '#9aa4b1')):
        a = k * math.pi / 3 - math.pi / 2; x, y = 800 + 215 * math.cos(a), 450 + 215 * math.sin(a)
        c += hexa(x, y, 104, col) + poly([(x, y - 104), (x + 90, y - 52), (x, y)], '#fff', 'opacity=".25"') + poly([(x, y + 104), (x - 90, y + 52), (x, y)], '#000', 'opacity=".2"') + hexa(x, y, 88, 'none', 'stroke="#fff" stroke-width="2" opacity=".35"')
    c += hexa(800, 450, 104, OR) + hexa(800, 450, 90, '#1c2046') + '<g transform="translate(700 350) scale(2)">' + trace('M39 20h22l3 9c5 11 7 19 3 27L50 82 33 56c-4-8-2-16 3-27z', OR) + trace('M50 82V55M36.5 29h27', 'none', 'stroke="#1c2046" stroke-width="2.6"') + rond(50, 50, 5.2, '#1c2046') + '</g>'
    return page(d, c, '#c3c6ff', .25)


if __name__ == '__main__':
    sortie = pathlib.Path(sys.argv[1])
    for nom, dessin in (('encresombre-chapitre-15', encresombre), ('challenge-lyon-2027', lyon), ('boosters-collector-rarete-illustre', boosters), ('jacob-frank-champion-du-monde', champion), ('mon-livre-d-aventure-banni', livre), ('rotation-core-juillet-2026', rotation), ('defaut', defaut)):
        (sortie / (nom + '.svg')).write_text(dessin())
