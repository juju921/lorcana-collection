# Lorcana Collection

Application de collection de cartes Disney Lorcana avec suivi des prix en euros.
Une seule base de code Flutter pour **iOS, Android, web, macOS, Windows et Linux**.

> Application non officielle, non affiliée à Disney ni à Ravensburger.

## Contenu

| Dossier | Rôle |
|---|---|
| `app/` | L'application Flutter : catalogue, collection, wishlist, prix, historique |
| `prices/` | Script Dart qui calcule chaque jour les prix en € |
| `coach/` | Script Dart qui calcule chaque jour le méta compétitif pour le coach IA |
| `supabase/functions/coach/` | Fonction Supabase qui interroge Claude pour le coach IA |
| `.github/workflows/` | CI (analyse, tests, build web) et mise à jour quotidienne des prix |

## Coach hors ligne

Onglet **Decks > Coach** (et bouton « Apprendre » de l'accueil) : tout est calculé
sur l'appareil, sans connexion ni IA distante.

- **Règles** : 9 leçons avec quiz (`app/lib/data/rules_lessons.dart`).
- **Construire** : règles de construction, méthode, repères chiffrés, profils d'encre.
- **Mon deck** : note, forces, faiblesses, objectifs, cartes à chercher au mulligan,
  probabilités et tirage de mains de départ (`app/lib/models/deck_doctor.dart`).
- **Matchups** : forces, faiblesses, plan de jeu, menaces adverses et mulligan contre
  un archétype du méta ou un duo d'encres (`app/lib/models/matchup_coach.dart`).
  Les taux de tournoi ne sont affichés qu'à partir de 20 matchs, avec un intervalle
  de confiance à 95 % ; un matchup n'est dit favorable ou difficile que si l'intervalle
  exclut 50 %. Chaque bloc indique sur quoi il repose.

Les cartes et le dernier méta téléchargés sont gardés sur l'appareil pour marcher
hors ligne ensuite.

## Sources de données

- **Cartes** : API publique [Lorcast](https://lorcast.com) (sans clé). Les cartes sont mises en cache en mémoire.
- **Prix en €** : [fichier de prix public de Cardmarket](https://news.cardmarket.com/en/Magic/were-making-the-price-guide-and-product-catalogue-available-for-download),
  mis à jour **une fois par jour** (tendance, prix bas, moyennes 1/7/30 jours, foil).
  L'API temps réel de Cardmarket n'accepte plus de nouvelles demandes, et le scraping est interdit :
  chaque fiche carte a donc un bouton « Voir les offres en direct » qui ouvre Cardmarket.
- Cardmarket et Lorcast n'ont pas d'identifiant commun : `prices/lib/matcher.dart` associe les cartes par nom puis par set.
- **Tournois (Meta Engine)** : [API officielle de TopDeck.gg](https://topdeck.gg/docs/tournaments-v2),
  avec une clé gratuite (secret `TOPDECK_API_KEY`). Le scraping du site est interdit par leurs
  [conditions développeur](https://topdeck.gg/developer-terms) ; on passe donc uniquement par l'API, sous ses limites de débit.
  Les noms de joueurs ne sont pas récupérés et les identifiants sont remplacés par un pseudonyme salé (secret `TOPDECK_PLAYER_SALT`).
  Toute page qui affiche ces données doit porter la mention « Données de tournois : TopDeck.gg » avec un lien vers https://topdeck.gg.
  Collecte : `coach/bin/collect_topdeck.dart`, lancée chaque jour par `.github/workflows/topdeck.yml`.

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

## Coach IA

Le coach (bouton « Coach IA » sur l'accueil, la page Decks et chaque deck) dit
quoi jouer dans le méta, comment jouer un matchup et quoi garder au mulligan.

- **Méta** : chaque matin, `.github/workflows/coach.yml` lit les tournois des
  90 derniers jours sur l'[API développeur de Lorcanahunter](https://lorcanahunter.com/developers)
  (classements et decklists publiques), calcule parts de méta, winrates, top 8,
  cartes clés et matchups, et dépose `coach/meta.json` dans le stockage Supabase.
  Chaque tournoi est classé par importance : **majeur** (Championnat du monde,
  Disney Lorcana Challenge, championnats), **qualificatif** (CCQ, Set
  Championships, 64 joueurs et plus) ou **local**. Les stats existent pour chaque
  catégorie, avec un winrate pondéré (majeur ×3, qualificatif ×2, local ×1).
- **Conseils** : l'app appelle la fonction Supabase `coach`, qui ajoute le méta et
  interroge Claude Opus 5.5. La clé API Claude reste dans les secrets Supabase,
  jamais dans le site ni dans l'APK. Il faut être connecté, avec un quota par
  jour et par compte (20 par défaut).
- **Progresser sur mon deck** :
  - *Partie en direct* : le joueur note sa main, son plateau, celui de
    l'adversaire, la lore et l'encre ; à chaque tour le coach dit quoi jouer,
    pourquoi, et à quoi faire attention au tour adverse.
  - *Entraînement* : mulligans sur des mains de 7 tirées au hasard dans le deck
    (note sur 10 et main idéale), et situations de jeu à choix multiple.
  - *Leçons* : un parcours pas à pas (plan du deck, cartes clés, encre,
    mulligan, début et fin de partie, puis un par deck du méta), chaque leçon
    avec un quiz. Les leçons générées et la progression restent sur l'appareil.
  Chaque conseil, main notée, situation ou leçon compte comme une question du
  quota (`COACH_DAILY_LIMIT`).
- **Mode invité** : sans compte, 5 actions par jour (`COACH_GUEST_LIMIT`). La
  fonction les compte par appareil (identifiant aléatoire) et par adresse IP
  (empreintes SHA-256), avec un plafond global pour tous les invités
  (`COACH_GUEST_GLOBAL_LIMIT`, 100 par jour) : la clé Claude ne peut pas être
  vidée. Il faut exécuter `supabase/migrations/0004_coach_guest.sql` et
  déployer la fonction avec « Verify JWT » désactivé (`--no-verify-jwt`), car
  elle vérifie elle-même la connexion.
- **Mulligan** : aucune plateforme publique ne publie les mains de départ ; ces
  conseils sont déduits des listes gagnantes et du matchup, et l'app le dit.
- **InkDecks** interdit la lecture automatique de son site : l'app propose des
  liens vers ses pages, et un champ « Ajouter des données InkDecks » où le joueur
  colle lui-même le texte d'une page (méta, winrates, decklist) pour que le
  coach l'analyse.

Mise en place (une seule fois) :

1. Demander un accès sur https://lorcanahunter.com/developers, puis ajouter les
   secrets GitHub `LORCANAHUNTER_CLIENT_ID` et `LORCANAHUNTER_CLIENT_SECRET`
   (Settings > Secrets and variables > Actions). Lancer une fois le workflow
   « Méta du coach IA » à la main.
2. Dans Supabase **SQL Editor**, exécuter `supabase/migrations/0003_coach.sql`.
3. Créer une clé API Claude sur https://platform.claude.com, puis :
   ```bash
   supabase secrets set ANTHROPIC_API_KEY=sk-ant-...   # COACH_DAILY_LIMIT=20 en option
   supabase functions deploy coach --no-verify-jwt
   ```
   (ou Supabase > Edge Functions : créer la fonction `coach` avec le contenu de
   `supabase/functions/coach/index.ts`, et le secret dans Edge Functions > Secrets).

Coût indicatif : environ 0,10 € par question avec Claude Opus 5.5 (le méta est
mis en cache entre deux questions rapprochées). Pour un modèle moins cher,
définir le secret `COACH_MODEL` (ex. `claude-sonnet-5-5`).
