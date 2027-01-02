#!/usr/bin/env python3
"""Transforme des listes publiées en anglais (« 4 Cheshire Cat – Inexplicable »)
en références du catalogue (« 4x10-56 »), pour le code [encre-deck].

Usage : decks.py < liste.txt     (une carte par ligne)
Une carte introuvable arrête tout : une liste fausse ne doit pas être publiée.
"""
import difflib, gzip, json, os, re, sys, unicodedata

ICI = os.path.dirname(os.path.abspath(__file__))
COURANTES = {'Common', 'Uncommon', 'Rare', 'Super_rare', 'Super Rare', 'Legendary'}


def cle(nom):
    nom = unicodedata.normalize('NFKD', nom.replace('Phillip', 'Philip'))
    return re.sub(r'[^a-z0-9]', '', ''.join(c for c in nom if not unicodedata.combining(c)).lower())


def catalogue():
    with gzip.open(os.path.join(ICI, '../encre-lorcana/data/cartes.json.gz')) as f:
        cartes = json.load(f)['cards']
    cartes = list(cartes.values()) if isinstance(cartes, dict) else cartes
    index = {}
    for c in cartes:
        # Édition courante la plus récente, dans un chapitre numéroté.
        s = c['set']['code']
        rang = (c['rarity'] in COURANTES, s.isdigit(), int(s) if s.isdigit() else 0)
        k = cle(c['name'] + (c.get('version') or ''))
        if k not in index or rang > index[k][0]:
            index[k] = (rang, s + '-' + str(c['collector_number']), c)
    return index


def lire(lignes, index):
    """Renvoie (références, encres, total, remarques)."""
    refs, encres, total, notes = [], {}, 0, []
    for l in lignes:
        m = re.match(r'^\s*(\d+)\s*x?\s+(.+?)\s*$', l)
        if not m:
            continue
        k = cle(m[2])
        if k not in index:
            k = cle(re.sub(r'\s+v\s+', ' ', m[2]))
        if k not in index:
            proche = difflib.get_close_matches(k, index, 1, 0.93)
            if not proche:
                raise SystemExit('Carte introuvable : ' + m[2])
            k = proche[0]
            notes.append(m[2] + ' -> ' + index[k][2]['name'] + ' - ' + (index[k][2].get('version') or ''))
        _, ref, c = index[k]
        n = int(m[1])
        total += n
        refs.append((n, ref, c['cost']))
        for e in c.get('inks') or [c['ink']]:
            if e:
                encres[e] = encres.get(e, 0) + n
    refs.sort(key=lambda r: r[2])
    return ' '.join('%dx%s' % r[:2] for r in refs), encres, total, notes


if __name__ == '__main__':
    r, e, t, n = lire(sys.stdin, catalogue())
    print(r)
    print(t, 'cartes', e, *n, sep='\n', file=sys.stderr)
