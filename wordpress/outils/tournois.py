#!/usr/bin/env python3
"""Fabrique encre-lorcana/data/tournois.json (relevé du 30 décembre 2026)."""
import json, pathlib, re, unicodedata

LP2 = 'https://lorcanaplayer.com/disney-lorcana-challenge-season-2-tracker/'
LP3 = 'https://lorcanaplayer.com/disney-lorcana-challenge-26-27-tracker/'
OFF = 'https://www.disneylorcana.com/en-US/play/lorcana-challenge'

V = {  # ville: (pays, lat, lng), au centre de la ville sauf lieu connu
 'Richmond': ('États-Unis', 37.541, -77.436), 'Suzhou': ('Chine', 31.299, 120.585),
 'Tokyo': ('Japon', 35.677, 139.765), 'Hong Kong': ('Hong Kong', 22.302, 114.174),
 'Melbourne': ('Australie', -37.814, 144.963), 'Gand': ('Belgique', 51.054, 3.725),
 'Taipei': ('Taïwan', 25.038, 121.564), 'São Paulo': ('Brésil', -23.551, -46.633),
 'Dortmund': ('Allemagne', 51.514, 7.465), 'Pékin': ('Chine', 39.904, 116.407),
 'Indianapolis': ('États-Unis', 39.768, -86.158), 'Manille': ('Philippines', 14.600, 120.984),
 'Yokohama': ('Japon', 35.459, 139.636), 'Kobe': ('Japon', 34.690, 135.196),
 'Bangkok': ('Thaïlande', 13.756, 100.502), 'Londres': ('Royaume-Uni', 51.508, 0.028),
 'Nankin': ('Chine', 32.060, 118.797), 'Tampa': ('États-Unis', 27.951, -82.457),
 'Milwaukee': ('États-Unis', 43.039, -87.907), 'Turin': ('Italie', 45.070, 7.687),
 'Shenzhen': ('Chine', 22.543, 114.058), 'Chiba': ('Japon', 35.648, 140.035),
 'Las Vegas': ('États-Unis', 36.170, -115.140), 'Lyon': ('France', 45.732, 4.949),
 'Shanghai': ('Chine', 31.230, 121.474), 'Utrecht': ('Pays-Bas', 52.091, 5.122),
 'Portland': ('États-Unis', 45.515, -122.679), 'Toronto': ('Canada', 43.653, -79.383),
 'Düsseldorf': ('Allemagne', 51.228, 6.774), 'Anaheim': ('États-Unis', 33.809, -117.927),
 'Chessy': ('France', 48.870, 2.783), 'Kapolei': ('États-Unis', 21.339, -158.123),
 'Montpellier': ('France', 43.611, 3.877), 'Bordeaux': ('France', 44.838, -0.579),
 'Angers': ('France', 47.471, -0.552), 'Sainte-Sève': ('France', 48.553, -3.871),
 'Wakefield': ('Royaume-Uni', 53.683, -1.498), 'Berlin': ('Allemagne', 52.520, 13.405),
 'Rome': ('Italie', 41.903, 12.496), 'Bonn': ('Allemagne', 50.737, 7.098),
 'Zurich': ('Suisse', 47.377, 8.542), 'Lodelinsart': ('Belgique', 50.431, 4.449),
 'Bladel': ('Pays-Bas', 51.368, 5.220), 'Wichita': ('États-Unis', 37.687, -97.330),
 'Sydney': ('Australie', -33.869, 151.209), 'Auckland': ('Nouvelle-Zélande', -36.851, 174.764),
}
out = []

def t(type_, titre, debut, fin, ville, joueurs='', vainqueur='', lieu='', capacite='', lien='', source=LP2, format_='', deck='', texte=''):
    pays, lat, lng = V[ville]
    cle = unicodedata.normalize('NFKD', titre + '-' + debut).encode('ascii', 'ignore').decode().lower()
    out.append(dict(cle=re.sub(r'[^a-z0-9]+', '-', cle).strip('-'), titre=titre, type=type_, debut=debut, fin=fin or debut,
        ville=ville, pays=pays, lat=lat, lng=lng, lieu=lieu, joueurs=joueurs, capacite=capacite, vainqueur=vainqueur,
        deck=deck, format=format_, lien=lien, source=source, texte=texte))

def dlc(ville, debut, fin='', joueurs='', vainqueur='', suffixe='', **k):
    t('challenge', f'Challenge de {ville}{suffixe}'.replace('de Indianapolis', 'd’Indianapolis'), debut, fin, ville, joueurs, vainqueur, **k)

# Challenges 2026
dlc('Richmond', '2026-01-09', '2026-01-11', '2 052', 'James Gray')
dlc('Suzhou', '2026-01-16', '2026-01-18', '', 'Jianian Wang')
dlc('Tokyo', '2026-01-18', '', '2 300', 'Nishioka')
dlc('Hong Kong', '2026-02-01', '', '443', 'Ruizhe Guo')
dlc('Melbourne', '2026-02-21', '2026-02-22', '418', 'Dillon LeDuc', lieu='Marvel Stadium', suffixe=' 2026')
dlc('Gand', '2026-03-06', '2026-03-08', '4 054', 'Zan Syed', texte='Le plus gros Challenge de l’année 2026 : il y avait tellement de monde que le premier jour s’est joué en deux tableaux.')
dlc('Taipei', '2026-03-14', '2026-03-15', '365', 'Edmond Chiu')
dlc('São Paulo', '2026-04-25', '2026-04-26', '441', 'Zan Syed', suffixe=' (avril)', lieu='Clube Esperia', texte='Deuxième titre de l’année pour Zan Syed, sept semaines après Gand.')
dlc('Dortmund', '2026-06-05', '2026-06-07', '1 765', 'Alessandro Danesi')
dlc('Pékin', '2026-06-05', '2026-06-07', '205', 'Jonathan Lam', suffixe=' 2026')
dlc('Indianapolis', '2026-06-19', '2026-06-21', '1 747', 'Bryan Pereira')
dlc('São Paulo', '2026-07-04', '2026-07-05', '448', 'Chris Oyola', suffixe=' (juillet)', lieu='Clube Esperia')
dlc('Manille', '2026-07-11', '2026-07-12', '360', 'Dillon LeDuc')
dlc('Yokohama', '2026-07-19', '', 'plus de 2 000', 'Hayao', lieu='Pacifico Yokohama')
dlc('Kobe', '2026-09-06', '', 'environ 2 000', 'Midori', lieu='Kobe International Exhibition Hall', source=LP3)
dlc('Bangkok', '2026-10-31', '2026-11-01', '778', 'Avery Y.', lieu='MCC Hall, The Mall Lifestore Bangkae', source=LP3)
dlc('Londres', '2026-11-13', '2026-11-15', '1 633', 'Kurt Spiess', lieu='ExCeL London', source=LP3, deck='Ambre/Saphir Détectives', texte='Ambre/Émeraude était le deck le plus joué (23 %), devant Émeraude/Acier (19 %). C’est pourtant Ambre/Saphir Détectives, troisième deck le plus joué, qui l’emporte.')
dlc('Nankin', '2026-11-21', '2026-11-22', '269', 'Douham', lieu='Novotel Nanjing East Suning Galaxy', source=LP3)
dlc('Tampa', '2026-12-18', '2026-12-20', '1 516', 'Jared Shorter', source=LP3)

# Championnats 2026
ch = lambda *a, **k: t('championnat', *a, **k)
ch('Championnat de Chine 2026', '2026-07-25', '2026-07-26', 'Shanghai', '', 'Edmond Chiu', lieu='Shanghai Disneyland Hotel')
ch('Championnat du Japon 2026', '2026-08-15', '2026-08-16', 'Tokyo', '55', 'Musshi Mouse', lieu='Disney Ambassador Hotel')
ch('Championnat d’Amérique du Nord 2026', '2026-08-28', '2026-08-30', 'Anaheim', '136', 'Dillon LeDuc', lieu='Disneyland Hotel', texte='Entré par le tournoi de la dernière chance, Dillon LeDuc termine invaincu, en 10-0-3.')
ch('Championnat d’Asie 2026', '2026-09-05', '2026-09-06', 'Hong Kong', '66', 'Michele Carretta', lieu='Hong Kong Disneyland Hotel')
ch('Championnat d’Europe 2026', '2026-09-11', '2026-09-13', 'Chessy', '200', 'Wojciech Złomek', lieu='Disney Newport Bay Club, Disneyland Paris', texte='Sorti du tournoi de la dernière chance, le Polonais Wojciech Złomek bat le Français Fabrice Bailleux 3-2 en finale.')
ch('Championnat du Brésil 2026', '2026-09-19', '', 'São Paulo', '34', 'Frank Karsten', lieu='Clube Esperia')
ch('Championnat du monde 2026', '2026-12-04', '2026-12-06', 'Kapolei', '38', 'Jacob Frank', lieu='Aulani, Disney Resort & Spa (Hawaï)', format_='Paquet scellé, Core et Infinity', texte='Trois formats et 38 invités. L’Autrichien Jacob Frank bat Wojciech Złomek 2-0 en finale : 2-1 en paquet scellé, puis 2-0 en Core.')

# Qualificatifs français 2026
ql = lambda *a, **k: t('qualificatif', *a, **k)
ql('Occita’ink Tome 2', '2026-02-14', '2026-02-15', 'Montpellier', '171', 'Amine B.')
ql('Runik TCG Series', '2026-04-25', '2026-04-26', 'Bordeaux', '239', 'Antoine G.')
ql('Ludofest Angers', '2026-06-13', '', 'Angers', '160', 'Gautier T.')
ql('Lorca-Breizh', '2026-10-24', '2026-10-25', 'Sainte-Sève', '144', 'William L.', source=LP3)

# Challenges 2027
GR = '4 096 et 1 280 (deux tournois)'
for v, d, f, k in [
 ('Milwaukee', '2027-02-19', '2027-02-21', dict(capacite=GR)),
 ('Turin', '2027-03-05', '2027-03-07', dict(capacite=GR)),
 ('Melbourne', '2027-03-05', '2027-03-07', dict(lieu='Pullman Melbourne Albert Park', suffixe=' 2027')),
 ('Shenzhen', '2027-03-12', '2027-03-14', dict(lieu='Anthea Hotel Shenzhen')),
 ('Chiba', '2027-03-27', '', dict(lieu='Makuhari Messe')),
 ('Las Vegas', '2027-04-09', '2027-04-11', dict(capacite=GR)),
 ('Lyon', '2027-05-07', '2027-05-09', dict(capacite=GR, lieu='Eurexpo Lyon', format_='Core', lien='https://www.fanfinity.gg/event/disney-lorcana-challenge-26-27-season-of-villainy-lyon/',
   texte='Le Challenge français de la saison 26/27. Tarifs annoncés par l’organisateur : 85 € pour un tournoi principal, 50 € pour le qualificatif Infinity du samedi (un autre billet est nécessaire pour entrer), 50 € pour les divisions jeunes (8-12 ans et 13-17 ans) et 35 € pour une entrée visiteur sur le week-end. La vente des billets n’était pas encore ouverte le 30 décembre 2026.')),
 ('Shanghai', '2027-05-14', '2027-05-16', {}),
 ('Utrecht', '2027-05-28', '2027-05-30', dict(capacite=GR)),
 ('Portland', '2027-06-18', '2027-06-20', dict(capacite=GR)),
 ('Pékin', '2027-07-02', '2027-07-04', dict(suffixe=' 2027')),
 ('Toronto', '2027-07-16', '2027-07-18', dict(capacite=GR)),
 ('Düsseldorf', '2027-07-23', '2027-07-25', dict(capacite=GR)),
]:
    officiel = v in ('Milwaukee', 'Turin', 'Las Vegas', 'Lyon', 'Utrecht', 'Portland', 'Toronto', 'Düsseldorf')
    dlc(v, d, f, **{'source': OFF if officiel else LP3, **k})

# Qualificatifs 2027
for a in [
 ('Qualificatif de Tokyo', '2027-01-11', '', 'Tokyo', {}),
 ('Qualificatif de Berlin', '2027-01-16', '', 'Berlin', dict(lieu='FUNtainment', capacite='128')),
 ('Qualificatif de Wakefield', '2027-01-16', '2027-01-17', 'Wakefield', dict(lieu='Living Realms', lien='https://lrevents.uk/pages/ccq-wakefield-2027')),
 ('Ink Hearts Rome', '2027-01-23', '', 'Rome', dict(capacite='256')),
 ('Animany Bonn', '2027-02-20', '', 'Bonn', dict(capacite='512')),
 ('Geeksphere', '2027-03-13', '2027-03-14', 'Wichita', dict(capacite='224')),
 ('Qualificatif de Zurich', '2027-03-20', '2027-03-21', 'Zurich', dict(lieu='DuBischDra', capacite='140', format_='Core', lien='https://www.wellplayed.ch/products/disney-lorcana-season-of-villainy-challenge-championship-qualifier-ccq-core')),
 ('InkFest', '2027-03-20', '2027-03-21', 'Lodelinsart', dict(capacite='208')),
 ('Qualificatif de Sydney', '2027-04-03', '', 'Sydney', {}),
 ('Glimmer Showdown', '2027-04-04', '', 'Bladel', dict(capacite='128')),
 ('Qualificatif Infinity de Lyon', '2027-05-08', '2027-05-09', 'Lyon', dict(lieu='Eurexpo Lyon', format_='Infinity', lien='https://www.fanfinity.gg/event/disney-lorcana-challenge-26-27-season-of-villainy-lyon/', texte='Organisé pendant le Challenge de Lyon. L’inscription coûte 50 € et demande aussi un billet d’entrée au Challenge.')),
 ('Qualificatif d’Auckland', '2027-07-31', '', 'Auckland', {}),
]:
    ql(*a[:4], source=LP3, **a[4])

out.sort(key=lambda x: x['debut'])
assert len({x['cle'] for x in out}) == len(out)
p = pathlib.Path(__file__).parent.parent / 'encre-lorcana/data/tournois.json'
p.write_text(json.dumps(out, ensure_ascii=False, indent=1) + '\n')
print(len(out), 'tournois')
