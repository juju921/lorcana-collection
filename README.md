# Lorcana Collection

Application de collection de cartes Disney Lorcana avec suivi des prix en euros.
Une seule base de code Flutter pour **iOS, Android, web, macOS, Windows et Linux**.

> Application non officielle, non affiliée à Disney ni à Ravensburger.

## Contenu

| Dossier | Rôle |
|---|---|
| `app/` | L'application Flutter : catalogue, collection, wishlist, prix, historique |
| `prices/` | Script Dart qui calcule chaque jour les prix en € |
| `.github/workflows/` | CI (analyse, tests, build web) et mise à jour quotidienne des prix |

## Sources de données

- **Cartes** : API publique [Lorcast](https://lorcast.com) (sans clé). Les cartes sont mises en cache en mémoire.
- **Prix en €** : [fichier de prix public de Cardmarket](https://news.cardmarket.com/en/Magic/were-making-the-price-guide-and-product-catalogue-available-for-download),
  mis à jour **une fois par jour** (tendance, prix bas, moyennes 1/7/30 jours, foil).
  L'API temps réel de Cardmarket n'accepte plus de nouvelles demandes, et le scraping est interdit :
  chaque fiche carte a donc un bouton « Voir les offres en direct » qui ouvre Cardmarket.
- Cardmarket et Lorcast n'ont pas d'identifiant commun : `prices/lib/matcher.dart` associe les cartes par nom puis par set.

## Version web

Publiée automatiquement sur GitHub Pages à chaque mise à jour de `main` :
https://juju921.github.io/lorcana-collection/

## Tester sur Android

À chaque mise à jour, GitHub construit l'app Android et la publie dans la
release [android-latest](https://github.com/juju921/lorcana-collection/releases/tag/android-latest).
Sur le téléphone : ouvrir ce lien, télécharger `lorcana-collection.apk`,
l'ouvrir et autoriser l'installation depuis le navigateur.

Cette version de test est signée avec une clé temporaire : pour passer à une
version plus récente, désinstaller d'abord l'ancienne (la collection reste sur
le compte si on est connecté).

## Lancer l'app

```bash
cd app
flutter pub get
flutter run -d chrome          # web
flutter run -d macos           # ou windows / linux / un téléphone
# avec les prix :
flutter run --dart-define=PRICES_BASE_URL=https://<hébergement>/prices
```

## Comptes et synchro (Supabase)

1. Crée un projet gratuit sur [supabase.com](https://supabase.com).
2. Dans **SQL Editor**, exécute les fichiers de `supabase/migrations/` dans l'ordre (`0001_collection.sql`, `0002_decks.sql`).
3. Récupère l'URL du projet et la clé *publishable* (Project Settings > API Keys).
4. L'URL et la clé du projet sont déjà dans `app/lib/services/account_service.dart`.
   Pour utiliser un autre projet :
   `flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_KEY=...`
À la connexion, les cartes présentes seulement sur l'appareil sont envoyées sur le compte, puis le compte fait foi.

### Connexion avec Google et Discord

Le code est prêt ; il reste à activer les deux fournisseurs dans Supabase.

1. **Supabase > Authentication > URL Configuration**
   - Site URL : `https://juju921.github.io/lorcana-collection/`
   - Redirect URLs : ajouter `https://juju921.github.io/lorcana-collection/**`
     et `com.juju921.lorcanacollection://login-callback/`
2. **Google** ([Google Cloud Console](https://console.cloud.google.com/apis/credentials))
   - Configurer l'écran de consentement OAuth (type « Externe »).
   - Créer un « ID client OAuth » de type *Application Web*, avec comme URI de
     redirection autorisée : `https://djwlzctjoxfclzjcenrm.supabase.co/auth/v1/callback`
   - Copier l'ID client et le secret dans **Supabase > Authentication >
     Sign In / Providers > Google**, puis activer.
3. **Discord** ([Discord Developer Portal](https://discord.com/developers/applications))
   - Créer une application, onglet **OAuth2** : ajouter la redirection
     `https://djwlzctjoxfclzjcenrm.supabase.co/auth/v1/callback`
   - Copier le Client ID et le Client Secret dans **Supabase > Authentication >
     Sign In / Providers > Discord**, puis activer.

## Prix quotidiens

Le workflow `prices.yml` tourne chaque jour, lance `prices/bin/update_prices.dart`, envoie
`latest.json` et `history/<set>.json` dans le bucket public `prices` de Supabase (lu par l'app),
et en garde une copie sur la branche `prices-data`.
Il faut le secret GitHub `SUPABASE_SECRET_KEY` (clé `sb_secret_…` du projet Supabase).
L'identifiant du jeu Lorcana chez Cardmarket est réglable avec la variable `CM_GAME_ID` (19 par défaut, à vérifier).

## Scan des cartes

Sur iPhone et Android, le bouton **Scanner** (onglet Collection ou catalogue) prend la carte en photo.
Le texte est lu sur l'appareil (ML Kit, hors ligne) et la carte est retrouvée grâce au repère
« 123/204 • FR • 7 » du bas de carte, quelle que soit sa langue. Sur le web et l'ordinateur,
la saisie rapide « set-numéro » (ex. `7-123`) fait la même chose.

## Reste à faire

- Notifications push pour les alertes de prix (aujourd'hui l'alerte s'affiche dans la wishlist).
- Icône, nom définitif, politique de confidentialité, puis publication App Store et Google Play.
