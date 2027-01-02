# Site WordPress

Deux morceaux à installer ensemble :

- `encre-lorcana/` : l'extension. Tournois (carte du monde, liste, fiches), catalogue des cartes avec prix, installation du contenu de départ.
- `encre-et-or/` : le thème, clair, façon site d'actualité.

Il faut WordPress 6.6 ou plus et PHP 7.4 ou plus.

## Installer

1. `outils/paquets.sh` fabrique `paquets/encre-et-or.zip` et `paquets/encre-lorcana.zip`.
2. **Apparence > Thèmes > Ajouter > Téléverser un thème** : `encre-et-or.zip`, puis activer.
3. **Extensions > Ajouter > Téléverser une extension** : `encre-lorcana.zip`, puis activer.
4. Dans le menu **Encre Lorcana**, cliquer sur **Installer le site**.

Le bouton peut être relancé : il ajoute ce qui manque sans toucher aux contenus modifiés.

## Données

- **Cartes et prix** : une fois par jour, l'extension lit `cards.json` et `latest.json`, les fichiers publics préparés par `prices/`. Une copie est fournie dans `encre-lorcana/data/` pour la première installation si le réseau ne répond pas.
- **Textes français** : `prices/lib/french.dart` les associe aux cartes par numéro, et certaines séries de numéros sont décalées. L'extension compare les textes français et anglais et garde l'anglais quand ils ne correspondent pas (`encre_ecarter_textes_douteux()`).
- **Tournois** : `outils/tournois.py` fabrique `data/tournois.json`. Sources : [Lorcana Player](https://lorcanaplayer.com/disney-lorcana-challenge-26-27-tracker/) et le [site officiel](https://www.disneylorcana.com/en-US/play/lorcana-challenge). Ensuite, les tournois se gèrent dans l'admin.
- **Fond de carte** : Natural Earth (domaine public), préparé par `outils/monde.js`. Aucun service de carte n'est appelé sur le site public.

- **Images des articles** : la partie illustrée d'une carte, chargée depuis Lorcast (`encre-lorcana/inc/couvertures.php`). La carte se choisit dans l'éditeur, encadré « Image tirée d'une carte » (`13-106`, ou `13-106 20` pour descendre le cadrage). Une image mise en avant passe avant. Couper les images des cartes les retire aussi.
- **Logo** : `outils/logos.py` dessine les trois propositions ; `encre-et-or/assets/logo.svg` est l'icône de l'onglet ; l'en-tête affiche le nom du site.

**Montrer des cartes dans un article** : bloc « Code court » avec `[encre-montrer cartes="13-106, 6-93" legende="…"]`, chapitre puis numéro de la carte. Les interdictions absentes de la source sont dans `encre_interdictions()`.

Codes courts disponibles avec un autre thème : `[encre-tournois]`, `[encre-cartes]`, `[encre-accueil-tournois]`, `[encre-cartes-vedettes]`, `[encre-chapitres]`.

## Decks et brouillons d'actualité

- `[encre-deck titre="…" liste="4x10-56 3x14-22"]` affiche un deck en images. `outils/decks.py < liste.txt` convertit une liste anglaise en références et s'arrête si une carte est introuvable.
- `actus.json` contient les articles proposés par la veille, au format de `encre-lorcana/data/articles.json`. Un deck s'y écrit `{"deck": "titre", "liste": "4x10-56 …"}` dans `texte`. Chaque site lit ce fichier une fois par jour sur `main` et sur la branche de travail, et ajoute les nouveaux articles **en brouillon**. Ne pas réutiliser une `cle`.

## Produits

`encre-lorcana/data/produits.json` décrit la page Produits : 9 types de produits et 16 chapitres. Une entrée avec `set` est un chapitre. « Ajouter ce qui manque » crée une sous-page par nouvelle entrée et ne touche pas aux pages existantes. Dans `texte`, une ligne qui commence par `## ` est un intertitre. `photos` liste les photos du site officiel, sous la forme [légende, chemin après `wp-content/uploads/`]. Elles ne sont pas copiées ici et suivent le réglage des images. Un chapitre sans photo prend celle du `displays.json` de l'appli. Une page que personne n'a modifiée suit les corrections de ce fichier.

## Decks, prix, débutants et tournois proposés

- **Decks et méta** (`inc/decks.php`) : lit les `[encre-deck]` de tous les articles publiés. Un nouvel article avec des listes y arrive tout seul. Le tournoi vient du titre de l'article, avant les deux-points.
- **Prix** (`inc/prix.php`) : relit chaque jour `history/<chapitre>.json` et compare le dernier relevé à celui de sept jours avant. Les courbes des fiches gardent 90 relevés dans `uploads/encre-lorcana/`.
- **Débuter** (`data/debuter.json`) : texte de départ, modifiable ensuite dans WordPress.
- **Proposer un tournoi** (`inc/proposer.php`) : crée un tournoi en attente et prévient l'administrateur par e-mail. Protégé par un champ piège, un délai et une limite par connexion. L'e-mail du visiteur est effacé après la relecture ou 90 jours.
- **Autour de moi** : la position reste dans le navigateur.

## Règles

`encre-lorcana/data/regles.json` est le texte de départ de la page Règles. Une fois créée, elle se modifie dans WordPress.

## Tournois à jour et roadmap

- **Agenda** (`inc/evenements.php`) : une fois par jour, le site ajoute les tournois nouveaux de `encre-lorcana/data/tournois.json` (lu sur GitHub), puis ceux de TopDeck.gg si une clé gratuite est renseignée dans le menu Encre Lorcana. Un tournoi supprimé ne revient pas. La mention TopDeck.gg est obligatoire et s'affiche seule.
- **Play Hub de Ravensburger et Oazis** : pas d'aspiration. Le Play Hub n'a pas d'accès public documenté et Oazis interdit la copie automatique. Chaque tournoi de boutique ajouté à la main est vérifié sur la page de l'organisateur.
- **Roadmap** (`inc/roadmap.php`) : frise des chapitres (`logo` et `fond` : chemins sur le site officiel, `tri` : place dans la frise quand le jour est inconnu) puis liste par mois. `data/roadmap.json`, lu en ligne une fois par jour, plus les Challenges et championnats de la page Tournois. Changer `maj` à chaque modification, sinon le site garde l'ancienne version. Une date passée disparaît toute seule.

## Page Règles illustrée

`inc/regles.php` : `[encre-regle nom="anatomie|table|types|encre|aventure|defi|mots"]`. Les cartes viennent du site officiel, en français, sans copie dans le dépôt. Sans image, un schéma ou le nom de la carte prend la place. L'installation remplace l'ancienne page Règles seulement si elle n'a pas été modifiée.

## Fiches reliées, guides et résumé

- `inc/liens.php` : sur chaque fiche carte, les decks de tournoi qui la jouent, les articles qui la montrent ou la nomment, et des cartes moins chères (même carte d'une autre édition, puis cartes proches choisies par encre, type, coût et effets communs).
- `data/guides.json` : guides de decks, créés en brouillon dans la rubrique « Guides ». Un joueur doit les relire. `"compter": "non"` garde leurs listes hors de la page Decks et des statistiques.
- `inc/resume.php` : chaque lundi, un brouillon « La semaine Lorcana » à partir des données du site. Il n'est jamais publié seul.

## Parrainage et encarts

`inc/revenus.php` : pseudo Cardmarket et trois encarts vendus en direct (colonne de droite, fin d'article, bas des grandes pages), réglés dans le menu Encre Lorcana. Vides, ils n'affichent rien. Chaque encart porte « Publicité pour » et le nom de l'annonceur, un lien `rel="sponsored"`, des dates facultatives et une image de la médiathèque. Aucun cookie ni script extérieur.

Liens CardNexus : le numéro partenaire (option `encre_cardnexus`) ajoute un bouton aux fiches cartes et aux decks, par identifiant Cardmarket ([formats de liens](https://docs.cardnexus.com/affiliates)).

Dons : l'adresse Ko-fi (option `encre_kofi`) ajoute un simple lien en fin d'article et dans le pied de page, sans script de Ko-fi.

Pages légales : `data/legal.json` donne les brouillons des mentions légales et de la politique de confidentialité, avec des champs « [À compléter : …] ». Si le site charge un nouveau service ou collecte une nouvelle donnée, mets la politique de confidentialité à jour.

## Elementor

Le thème marche sans Elementor. Avec la version gratuite, **Apparence > Elementor** crée une copie modifiable de l'accueil, de l'en-tête et du bas de page, puis permet de les choisir. Les éléments du site sont dans la rubrique « Encre et Or » du panneau (`encre-et-or/inc/elementor-widgets.php`). La page d'un article et les listes d'articles demandent Elementor Pro ; ses emplacements d'en-tête et de bas de page sont déclarés, mais pas testés avec Pro.

La création des modèles coupe Google Fonts dans Elementor, parce que la politique de confidentialité dit que le site n'appelle pas Google.
