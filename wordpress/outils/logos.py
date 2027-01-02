#!/usr/bin/env python3
"""Dessine les propositions de logo. Usage : logos.py DOSSIER (demande fonttools et brotli)."""
import math, pathlib, sys
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

ICI = pathlib.Path(__file__).parent
POLICE = TTFont(ICI / '../encre-et-or/assets/fonts/marcellus-latin-400-normal.woff2')
ENCRES = ['#f4b223', '#a65db5', '#36ac5a', '#e23b55', '#2a9bdc', '#9aa4b1']
NUIT, OR = '#1c2046', '#e2b04a'


def texte(mot, x, y, corps, espace=0):
    """Le mot en tracés, pour ne dépendre d'aucune police. Rend (chemin, largeur)."""
    g, cm, e = POLICE.getGlyphSet(), POLICE.getBestCmap(), corps / POLICE['head'].unitsPerEm
    d, x0 = '', x
    for c in mot:
        p = SVGPathPen(g, lambda v: ('%.2f' % v).rstrip('0').rstrip('.'))
        g[cm[ord(c)]].draw(TransformPen(p, (e, 0, 0, -e, x, y)))
        d += p.getCommands(); x += g[cm[ord(c)]].width * e + espace
    return d, x - espace - x0


def hexa(r, cx=50, cy=50):
    return [(cx + r * math.sin(a * math.pi / 3), cy - r * math.cos(a * math.pi / 3)) for a in range(6)]


P = lambda l: ' '.join('%.2f,%.2f' % q for q in l)


def plume(fond=NUIT):
    """La plume : un bec de stylo dans l'hexagone d'encre."""
    return f'''<polygon points="{P(hexa(48))}" fill="{OR}"/><polygon points="{P(hexa(42.5))}" fill="{fond}"/>
<path d="M39 20h22l3 9c5 11 7 19 3 27L50 82 33 56c-4-8-2-16 3-27z" fill="{OR}"/><path d="M50 82V55" stroke="{fond}" stroke-width="2.6"/><circle cx="50" cy="50" r="5.2" fill="{fond}"/><path d="M36.5 29h27" stroke="{fond}" stroke-width="2.6"/>'''


def journal(fond=NUIT):
    """Le grimoire-journal : un livre ouvert dont le contour est l'hexagone, une encre par ligne."""
    s = f'<path d="M50 97 8.4 73V25L50 40z" fill="#f5ecd8"/><path d="M50 97 91.6 73V25L50 40z" fill="{OR}"/><path d="M50 40V97" stroke="{fond}" stroke-width="3"/>'
    for k in range(3):
        y = 41 + k * 13
        s += f'<path d="M17 {y}l24 {10.6}" stroke="{ENCRES[(1, 3, 4)[k]]}" stroke-width="5.4" stroke-linecap="round"/><path d="M83 {y}l-24 {10.6}" stroke="{fond}" stroke-width="5.4" stroke-linecap="round"/>'
    return s + f'<path d="M50 3c6.500 9.500 10.500 14.500 10.500 20.500a10.500 10.500 0 0 1-21 0C39.500 17.500 43.500 12.500 50 3z" fill="{OR}"/>'


def anneau(fond=NUIT):
    """Les six encres : un anneau à six couleurs autour du L."""
    e, i = hexa(48), hexa(35)
    s = ''
    for k in range(6):
        a, b, c, d = e[k], e[(k + 1) % 6], i[(k + 1) % 6], i[k]
        s += f'<polygon points="{P([a, b, c, d])}" fill="{ENCRES[k]}" stroke="{fond}" stroke-width="2"/>'
    s = f'<polygon points="{P(e)}" fill="{fond}"/>' + s
    l, w = texte('L', 0, 0, 58)
    return s + f'<path transform="translate({50 - w / 2 + 1:.2f} 70)" d="{l}" fill="#f5ecd8"/>'


def complet(signe, clair=False):
    fond = '#f5ecd8' if clair else '#12142a'
    d, w = texte('Lorcanews', 124, 69, 62)
    encre = NUIT
    corps = signe(NUIT)
    if clair and signe is journal:
        corps = corps.replace('#f5ecd8', '#343a72').replace(f'stroke="{NUIT}"', f'stroke="{NUIT}"')
    if clair and signe is anneau:
        corps = corps.replace('#f5ecd8', NUIT).replace(f'stroke="{NUIT}"', 'stroke="#f5ecd8"').replace(f'fill="{NUIT}"/><polygon', 'fill="#f5ecd8"/><polygon', 1)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {124 + w:.0f} 100"><title>Lorcanews</title>{corps}<path d="{d}" fill="{encre if clair else OR}"/></svg>'


if __name__ == '__main__':
    o = pathlib.Path(sys.argv[1]); o.mkdir(parents=True, exist_ok=True)
    for nom, s in (('a-plume', plume), ('b-journal', journal), ('c-encres', anneau)):
        (o / f'logo-{nom}-fond-sombre.svg').write_text(complet(s))
        (o / f'logo-{nom}-fond-clair.svg').write_text(complet(s, True))
        (o / f'logo-{nom}-icone.svg').write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><title>Lorcanews</title>{s(NUIT)}</svg>')
