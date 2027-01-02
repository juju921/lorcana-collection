<?php
/** Blocs et codes courts affichés sur le site. */

defined( 'ABSPATH' ) || exit;

function encre_blocs() {
	return array(
		'tournois'        => array( 'Tournois : carte et liste', 'encre_bloc_tournois' ),
		'fiche-tournoi'   => array( 'Infos du tournoi affiché', 'encre_bloc_fiche_tournoi' ),
		'cartes'          => array( 'Catalogue des cartes', 'encre_bloc_cartes' ),
		'accueil-tournois' => array( 'Accueil : carte et prochains tournois', 'encre_bloc_accueil' ),
		'cartes-vedettes' => array( 'Cartes les plus chères du dernier chapitre', 'encre_bloc_vedettes' ),
		'roadmap'         => array( 'Roadmap : sorties et dates à venir', 'encre_bloc_roadmap' ),
		'produits'        => array( 'Produits : sommaire', 'encre_bloc_produits' ),
		'decks'           => array( 'Decks et méta', 'encre_bloc_decks' ),
		'prix'            => array( 'Prix : hausses et baisses de la semaine', 'encre_bloc_prix' ),
		'proposer'        => array( 'Formulaire : proposer un tournoi', 'encre_bloc_proposer' ),
		'chapitres'       => array( 'Recherche de cartes et chapitres', 'encre_bloc_chapitres' ),
	);
}

add_action( 'init', function () {
	wp_register_style( 'encre-leaflet', ENCRE_URL . 'assets/leaflet/leaflet.css', array(), '1.9.4' );
	wp_register_style( 'encre-grappes', ENCRE_URL . 'assets/leaflet/MarkerCluster.css', array( 'encre-leaflet' ), '1.5.3' );
	wp_register_style( 'encre', ENCRE_URL . 'assets/encre.css', array(), ENCRE_VERSION );
	wp_register_script( 'encre-leaflet', ENCRE_URL . 'assets/leaflet/leaflet.js', array(), '1.9.4', true );
	wp_register_script( 'encre-grappes', ENCRE_URL . 'assets/leaflet/leaflet.markercluster.js', array( 'encre-leaflet' ), '1.5.3', true );
	wp_register_script( 'encre-tournois', ENCRE_URL . 'assets/tournois.js', array( 'encre-grappes' ), ENCRE_VERSION, true );
	wp_register_script( 'encre-cartes', ENCRE_URL . 'assets/cartes.js', array(), ENCRE_VERSION, true );
	wp_register_script( 'encre-copier', ENCRE_URL . 'assets/copier.js', array(), ENCRE_VERSION, true );
	wp_register_script( 'encre-decks', ENCRE_URL . 'assets/decks.js', array(), ENCRE_VERSION, true );
	wp_register_script( 'encre-roadmap', ENCRE_URL . 'assets/roadmap.js', array(), ENCRE_VERSION, true );
	wp_register_script( 'encre-editeur', ENCRE_URL . 'assets/editeur.js', array( 'wp-blocks', 'wp-element', 'wp-server-side-render', 'wp-block-editor' ), ENCRE_VERSION, true );
	wp_add_inline_script( 'encre-editeur', 'window.encreBlocs=' . wp_json_encode( array_map( function ( $b ) {
		return $b[0];
	}, encre_blocs() ) ) . ';', 'before' );

	foreach ( encre_blocs() as $nom => $bloc ) {
		register_block_type( 'encre/' . $nom, array(
			'api_version'     => 3,
			'title'           => $bloc[0],
			'category'        => 'widgets',
			'editor_script'   => 'encre-editeur',
			'style'           => 'encre',
			'supports'        => array( 'align' => array( 'wide', 'full' ), 'html' => false ),
			'render_callback' => function ( $attributs ) use ( $bloc ) {
				$html = call_user_func( $bloc[1] );
				$classe = isset( $attributs['align'] ) ? ' class="align' . esc_attr( $attributs['align'] ) . '"' : '';
				return $html ? '<div' . $classe . '>' . $html . '</div>' : '';
			},
		) );
		add_shortcode( 'encre-' . $nom, function () use ( $bloc ) {
			wp_enqueue_style( 'encre' );
			return call_user_func( $bloc[1] );
		} );
	}
} );

function encre_hexagone( $couleur, $classe = '' ) {
	return '<svg class="encre-hex ' . esc_attr( $classe ) . '" viewBox="0 0 20 22" aria-hidden="true"><path d="M10 1 19 6v10l-9 5-9-5V6z" fill="' . esc_attr( $couleur ) . '"/></svg>';
}

/* ---------- Tournois ---------- */

/** « Eurexpo Lyon, France » : la ville n'est pas répétée si le lieu la contient. */
function encre_lieu( $t ) {
	$ville = '' !== $t['ville'] && false !== mb_stripos( $t['lieu'], $t['ville'] ) ? '' : $t['ville'];
	return implode( ', ', array_unique( array_filter( array( $t['lieu'], $ville, $t['pays'] ) ) ) );
}

function encre_carte_du_monde( $tournois, $classe ) {
	wp_enqueue_style( 'encre-grappes' );
	wp_enqueue_script( 'encre-tournois' );
	$types  = encre_types_tournoi();
	$points = array();
	foreach ( $tournois as $t ) {
		if ( '' === $t['lat'] || '' === $t['lng'] ) {
			continue;
		}
		$points[] = array(
			'id'    => $t['id'],
			'titre' => html_entity_decode( $t['titre'], ENT_QUOTES, 'UTF-8' ),
			'url'   => $t['url'],
			'type'  => $t['type'],
			'genre' => $types[ $t['type'] ]['un'],
			'fin'   => $t['fin'],
			'dates' => encre_dates( $t['debut'], $t['fin'] ),
			'ou'    => encre_lieu( $t ),
			'bilan' => $t['vainqueur'] ? 'Vainqueur : ' . $t['vainqueur'] : '',
			'lat'   => (float) $t['lat'],
			'lng'   => (float) $t['lng'],
		);
	}
	return '<div class="encre-carte ' . esc_attr( $classe ) . '" role="region" aria-label="Carte des tournois" data-monde="' . esc_url( ENCRE_URL . 'data/monde.json' ) . '">'
		. '<script type="application/json">' . wp_json_encode( $points, JSON_HEX_TAG | JSON_HEX_AMP | JSON_UNESCAPED_UNICODE ) . '</script></div>';
}

function encre_bloc_tournois() {
	// Un tournoi de boutique passé n'intéresse plus personne, sauf si son résultat est connu.
	$tournois = array_values( array_filter( encre_tournois(), function ( $t ) {
		return ! $t['passe'] || 'boutique' !== $t['type'] || $t['vainqueur'];
	} ) );
	if ( ! $tournois ) {
		return '<p class="encre-vide">Aucun tournoi pour l’instant. Les premiers arrivent bientôt.</p>';
	}
	$types     = encre_types_tournoi();
	$presents  = array_unique( wp_list_pluck( $tournois, 'type' ) );
	$pays      = array_unique( array_filter( wp_list_pluck( $tournois, 'pays' ) ) );
	usort( $pays, function ( $a, $b ) {
		return strcmp( remove_accents( $a ), remove_accents( $b ) );
	} );

	ob_start();
	?>
	<div class="encre-tournois">
		<form class="encre-filtres" aria-label="Filtrer les tournois">
			<fieldset class="encre-onglets">
				<legend class="encre-sr">Période</legend>
				<label><input type="radio" name="quand" value="venir" checked><span>À venir</span></label>
				<label><input type="radio" name="quand" value="passe"><span>Résultats</span></label>
				<label><input type="radio" name="quand" value="tout"><span>Tous</span></label>
			</fieldset>
			<fieldset class="encre-puces">
				<legend class="encre-sr">Type de tournoi</legend>
				<?php foreach ( $types as $cle => $noms ) : ?>
					<?php if ( in_array( $cle, $presents, true ) ) : ?>
						<label class="encre-t-<?php echo esc_attr( $cle ); ?>"><input type="checkbox" name="type" value="<?php echo esc_attr( $cle ); ?>" checked><span><?php echo encre_hexagone( 'currentColor' ) . esc_html( $noms['plusieurs'] ); ?></span></label>
					<?php endif; ?>
				<?php endforeach; ?>
			</fieldset>
			<label class="encre-selecteur"><span class="encre-sr">Pays</span>
				<select name="pays" id="encre-pays"><option value="">Tous les pays</option>
				<?php foreach ( $pays as $p ) : ?>
					<option><?php echo esc_html( $p ); ?></option>
				<?php endforeach; ?>
				</select>
			</label>
			<label class="encre-selecteur"><span class="encre-sr">Autour de</span>
				<select name="autour" id="encre-autour"><option value="">Partout</option><option value="moi">Autour de moi</option><optgroup label="Autour d’une ville">
				<?php foreach ( encre_villes() as $nom => $v ) : ?>
					<option value="<?php echo esc_attr( $v ); ?>"><?php echo esc_html( $nom ); ?></option>
				<?php endforeach; ?>
				</optgroup></select>
			</label>
			<label class="encre-recherche"><span class="encre-sr">Chercher un tournoi</span><input type="search" name="q" id="encre-q" placeholder="Ville, tournoi, vainqueur"></label>
		</form>
		<?php echo encre_carte_du_monde( $tournois, 'encre-carte--page' ); // Déjà échappé. ?>
		<p class="encre-compte" role="status"></p>
		<ol class="encre-liste">
			<?php foreach ( $tournois as $t ) : ?>
				<?php echo encre_ligne_tournoi( $t ); // Déjà échappé. ?>
			<?php endforeach; ?>
		</ol>
		<p class="encre-vide" hidden>Aucun tournoi ne correspond à ces filtres. <button type="button" class="encre-lien">Tout afficher</button></p>
		<p class="encre-suite" hidden><button type="button" class="encre-bouton encre-bouton--vide">Afficher plus de tournois</button></p>
		<p class="encre-source">Tu ne trouves pas ta boutique ? Tous les tournois officiels sont sur le <a href="https://tcg.ravensburgerplay.com/events" rel="noopener">Play Hub de Ravensburger</a>.</p>
		<?php echo encre_credit_agenda( $tournois ); // Déjà échappé. ?>
		<p class="encre-invite"><span><b>Tu organises un tournoi Lorcana ?</b> Ajoute-le à la carte, c’est gratuit.</span> <a class="encre-bouton" href="<?php echo esc_url( encre_page_url( 'proposer-un-tournoi' ) ); ?>">Proposer un tournoi</a></p>
	</div>
	<?php
	return ob_get_clean();
}

/** Villes proposées pour chercher un tournoi sans partager sa position. */
function encre_villes() {
	return array(
		'Paris' => '48.857,2.352', 'Marseille' => '43.296,5.370', 'Lyon' => '45.758,4.835', 'Toulouse' => '43.604,1.444', 'Nice' => '43.703,7.266',
		'Nantes' => '47.218,-1.554', 'Montpellier' => '43.611,3.877', 'Strasbourg' => '48.573,7.752', 'Bordeaux' => '44.838,-0.579', 'Lille' => '50.629,3.057',
		'Rennes' => '48.117,-1.678', 'Reims' => '49.258,4.032', 'Le Havre' => '49.494,0.108', 'Grenoble' => '45.188,5.724', 'Dijon' => '47.322,5.041',
		'Angers' => '47.478,-0.563', 'Clermont-Ferrand' => '45.777,3.087', 'Tours' => '47.394,0.685', 'Limoges' => '45.834,1.262', 'Metz' => '49.119,6.176',
		'Perpignan' => '42.689,2.895', 'Brest' => '48.390,-4.486', 'Bruxelles' => '50.847,4.357', 'Genève' => '46.204,6.143',
	);
}

function encre_ligne_tournoi( $t ) {
	$types = encre_types_tournoi();
	list( , $m, $j ) = explode( '-', $t['debut'] );
	$cherche = strtolower( remove_accents( implode( ' ', array( html_entity_decode( $t['titre'], ENT_QUOTES, 'UTF-8' ), $t['ville'], $t['pays'], $t['lieu'], $t['vainqueur'] ) ) ) );
	$ou      = encre_lieu( $t );
	$faits   = array();
	if ( $t['vainqueur'] ) {
		$faits[] = array( 'Vainqueur', $t['vainqueur'] );
	}
	if ( $t['joueurs'] ) {
		$faits[] = array( 'Joueurs', $t['joueurs'] );
	} elseif ( ! $t['passe'] && $t['capacite'] ) {
		$faits[] = array( 'Places', $t['capacite'] );
	}
	if ( ! $t['passe'] && $t['prix'] ) {
		$faits[] = array( 'Entrée', $t['prix'] );
	}
	ob_start();
	?>
	<li class="encre-ligne encre-t-<?php echo esc_attr( $t['type'] ); ?>" data-id="<?php echo (int) $t['id']; ?>" data-type="<?php echo esc_attr( $t['type'] ); ?>" data-debut="<?php echo esc_attr( $t['debut'] ); ?>" data-fin="<?php echo esc_attr( $t['fin'] ); ?>" data-pays="<?php echo esc_attr( $t['pays'] ); ?>" data-lat="<?php echo esc_attr( $t['lat'] ); ?>" data-lng="<?php echo esc_attr( $t['lng'] ); ?>" data-q="<?php echo esc_attr( $cherche ); ?>">
		<p class="encre-jour" aria-hidden="true"><b><?php echo (int) $j; ?></b><span><?php echo esc_html( encre_mois( $m, true ) . ' ' . substr( $t['debut'], 0, 4 ) ); ?></span></p>
		<div class="encre-quoi">
			<h3><a href="<?php echo esc_url( $t['url'] ); ?>"><?php echo esc_html( html_entity_decode( $t['titre'], ENT_QUOTES, 'UTF-8' ) ); ?></a></h3>
			<p><?php echo encre_hexagone( 'currentColor' ); ?><?php echo esc_html( $types[ $t['type'] ]['un'] . ', ' . encre_dates( $t['debut'], $t['fin'] ) ); ?></p>
			<p class="encre-ou"><?php echo esc_html( $ou ); ?><span class="encre-distance"></span></p>
		</div>
		<dl>
			<?php foreach ( $faits as $f ) : ?>
				<div><dt><?php echo esc_html( $f[0] ); ?></dt><dd><?php echo esc_html( $f[1] ); ?></dd></div>
			<?php endforeach; ?>
		</dl>
		<?php if ( '' !== $t['lat'] && '' !== $t['lng'] ) : ?>
			<button type="button" class="encre-voir" aria-label="<?php echo esc_attr( 'Voir sur la carte : ' . $t['ville'] ); ?>">Voir sur la carte</button>
		<?php endif; ?>
	</li>
	<?php
	return ob_get_clean();
}

function encre_bloc_fiche_tournoi() {
	$post = get_post();
	if ( ! $post || 'tournoi' !== $post->post_type ) {
		return '';
	}
	$t     = encre_tournoi( $post );
	$types = encre_types_tournoi();
	$faits = array_filter( array(
		'Dates'            => encre_dates( $t['debut'], $t['fin'] ),
		'Heure'            => $t['heure'] ? str_replace( ':', ' h ', $t['heure'] ) : '',
		'Lieu'             => encre_lieu( $t ),
		'Adresse'          => $t['adresse'],
		'Format'           => $t['format'],
		'Vainqueur'        => $t['vainqueur'],
		'Deck vainqueur'   => $t['deck'],
		'Joueurs'          => $t['joueurs'],
		'Nombre de places' => $t['passe'] ? '' : $t['capacite'],
		'Entrée'           => $t['passe'] ? '' : $t['prix'],
	) );
	ob_start();
	?>
	<div class="encre-fiche encre-t-<?php echo esc_attr( $t['type'] ); ?>">
		<div class="encre-fiche-infos">
			<p class="encre-genre"><?php echo encre_hexagone( 'currentColor' ) . esc_html( $types[ $t['type'] ]['un'] . ( $t['passe'] ? ' terminé' : '' ) ); ?></p>
			<h1><?php echo esc_html( html_entity_decode( $t['titre'], ENT_QUOTES, 'UTF-8' ) ); ?></h1>
			<dl>
				<?php foreach ( $faits as $nom => $valeur ) : ?>
					<div><dt><?php echo esc_html( $nom ); ?></dt><dd><?php echo esc_html( $valeur ); ?></dd></div>
				<?php endforeach; ?>
			</dl>
			<p class="encre-actions">
				<?php if ( $t['lien'] && ! $t['passe'] ) : ?>
					<a class="encre-bouton" href="<?php echo esc_url( $t['lien'] ); ?>" rel="noopener">Inscription et billets</a>
				<?php endif; ?>
				<?php if ( '' !== $t['lat'] && '' !== $t['lng'] ) : ?>
					<a class="encre-bouton encre-bouton--vide" href="<?php echo esc_url( 'https://www.openstreetmap.org/?mlat=' . $t['lat'] . '&mlon=' . $t['lng'] . '#map=13/' . $t['lat'] . '/' . $t['lng'] ); ?>" rel="noopener">Ouvrir le plan</a>
				<?php endif; ?>
			</p>
			<?php if ( $t['source'] ) : ?>
				<p class="encre-source">Source : <a href="<?php echo esc_url( $t['source'] ); ?>" rel="noopener"><?php echo esc_html( preg_replace( '/^www\./', '', (string) wp_parse_url( $t['source'], PHP_URL_HOST ) ) ); ?></a>. Vérifie toujours les dates auprès de l’organisateur avant de réserver.</p>
			<?php endif; ?>
		</div>
		<?php echo '' !== $t['lat'] && '' !== $t['lng'] ? encre_carte_du_monde( array( $t ), 'encre-carte--fiche' ) : ''; // Déjà échappé. ?>
	</div>
	<?php
	return ob_get_clean();
}

function encre_bloc_accueil() {
	$venir = array_values( array_filter( encre_tournois(), function ( $t ) {
		return ! $t['passe'];
	} ) );
	// Grands rendez-vous d'abord : Challenges et championnats, plus le prochain en France.
	$grands = array_values( array_filter( $venir, function ( $t ) {
		return in_array( $t['type'], array( 'challenge', 'championnat' ), true );
	} ) );
	$choix  = array_slice( $grands ? $grands : $venir, 0, 6 );
	$france = array_values( array_filter( $grands, function ( $t ) {
		return 'France' === $t['pays'];
	} ) );
	if ( $france && ! in_array( $france[0], $choix, true ) ) {
		$choix = array_merge( array_slice( $choix, 0, 5 ), array( $france[0] ) );
	}
	ob_start();
	?>
	<section class="encre-accueil">
		<div class="encre-accueil-texte">
			<h2>Prochains tournois</h2>
			<?php if ( $choix ) : ?>
				<ul>
					<?php foreach ( $choix as $t ) : ?>
						<li class="encre-t-<?php echo esc_attr( $t['type'] ); ?>"><a href="<?php echo esc_url( $t['url'] ); ?>"><b><?php echo esc_html( $t['ville'] ); ?></b><span><?php echo esc_html( encre_dates( $t['debut'], $t['fin'] ) ); ?></span></a></li>
					<?php endforeach; ?>
				</ul>
			<?php endif; ?>
			<p class="encre-suite-lien"><a href="<?php echo esc_url( encre_page_url( 'tournois' ) ); ?>">Voir les <?php echo count( $venir ); ?> tournois à venir</a></p>
		</div>
		<?php echo encre_carte_du_monde( $venir, 'encre-carte--accueil' ); // Déjà échappé. ?>
	</section>
	<?php
	return ob_get_clean();
}

/* ---------- Cartes ---------- */

function encre_images_actives() {
	return (bool) get_option( 'encre_images', 1 );
}

/** Dégradé aux couleurs d'encre de la carte, sert de fond sans image. */
function encre_fond_carte( $encres ) {
	$c = encre_encres();
	$a = isset( $encres[0] ) ? $c[ $encres[0] ][1] : '#6b7096';
	$b = isset( $encres[1] ) ? $c[ $encres[1] ][1] : $a;
	return '--a:' . $a . ';--b:' . $b;
}

/** Vignette ; assets/cartes.js produit la même en JavaScript. */
function encre_vignette( $c ) {
	$raretes = encre_raretes();
	$prix    = null !== $c['prix'] ? $c['prix'] : $c['foil'];
	$html    = '<li><a class="encre-vignette" href="' . esc_url( encre_carte_url( $c['slug'] ) ) . '" style="' . esc_attr( encre_fond_carte( $c['encres'] ) ) . '">';
	$html   .= '<span class="encre-face"><span class="encre-cout">' . esc_html( (string) $c['cout'] ) . '</span><b>' . esc_html( $c['nom'] ) . '</b><i>' . esc_html( $c['version'] ) . '</i>';
	if ( encre_images_actives() && $c['image']['small'] ) {
		$html .= '<img src="' . esc_url( $c['image']['small'] ) . '" alt="" loading="lazy" onerror="this.remove()">';
	}
	$html .= '</span><span class="encre-sous"><span>' . esc_html( isset( $raretes[ $c['rarete'] ] ) ? $raretes[ $c['rarete'] ] : $c['rarete'] ) . '</span><b>' . esc_html( encre_prix( $prix ) ) . '</b></span></a></li>';
	return $html;
}

function encre_bloc_cartes() {
	$fiche = encre_carte_demandee();
	if ( $fiche ) {
		return encre_fiche_carte( $fiche );
	}
	$etat = encre_cartes_etat();
	if ( ! $etat['nombre'] ) {
		return '<p class="encre-vide">Le catalogue n’est pas encore chargé. Il se charge depuis le menu Encre Lorcana de l’administration.</p>';
	}
	wp_enqueue_script( 'encre-cartes' );
	$par_page = 60;
	$pages    = (int) ceil( $etat['nombre'] / $par_page );
	$page     = isset( $_GET['feuille'] ) ? min( $pages, max( 1, absint( $_GET['feuille'] ) ) ) : 1;
	$dossier  = wp_upload_dir();
	$reglages = array(
		'index'   => set_url_scheme( $dossier['baseurl'] ) . '/encre-lorcana/cartes.json?v=' . $etat['index'],
		'textes'  => set_url_scheme( $dossier['baseurl'] ) . '/encre-lorcana/textes.json?v=' . $etat['index'],
		'fiche'   => encre_carte_url( '__carte__' ),
		'images'  => encre_images_actives() ? 'https://cards.lorcast.io/card/digital/small/' : '',
		'encres'  => encre_encres(),
		'raretes' => encre_raretes(),
		'lot'     => $par_page,
	);
	// Un groupe de cases à cocher : plusieurs choix possibles, comme dans l'appli.
	$puces = function ( $titre, $nom, $liste, $type = 'checkbox' ) {
		echo '<fieldset class="encre-puces"><legend>' . esc_html( $titre ) . '</legend>';
		foreach ( $liste as $cle => $texte ) {
			$couleur = is_array( $texte ) ? $texte[1] : '';
			$texte   = is_array( $texte ) ? $texte[0] : $texte;
			echo '<label' . ( $couleur ? ' style="--c:' . esc_attr( $couleur ) . '"' : '' ) . '><input type="' . esc_attr( $type ) . '" name="' . esc_attr( $nom ) . '" value="' . esc_attr( $cle ) . '"><span>' . ( $couleur ? encre_hexagone( 'currentColor' ) : '' ) . esc_html( $texte ) . '</span></label>';
		}
		echo '</fieldset>';
	};
	$couts = array_map( 'strval', range( 0, 8 ) );
	$couts[] = '9+';
	ob_start();
	?>
	<h1 class="encre-titre">Toutes les cartes</h1>
	<form class="encre-catalogue" aria-label="Catalogue des cartes" data-reglages="<?php echo esc_attr( wp_json_encode( $reglages ) ); ?>">
		<div class="encre-filtres encre-barre">
			<label class="encre-recherche"><span class="encre-sr">Chercher une carte</span><input type="search" name="q" id="encre-carte-q" placeholder="Nom, texte ou classification"></label>
			<label class="encre-selecteur"><span class="encre-sr">Trier</span><select name="tri" id="encre-tri"><option value="">Chapitre et numéro</option><option value="nom">Nom</option><option value="prix">Prix décroissant</option><option value="prix-croissant">Prix croissant</option><option value="cout">Coût d’encre</option></select></label>
			<fieldset class="encre-onglets"><legend class="encre-sr">Version de la carte</legend><label><input type="radio" name="version" value="" checked><span>Normale</span></label><label><input type="radio" name="version" value="foil"><span>Foil</span></label></fieldset>
			<button type="button" class="encre-bouton encre-bouton--vide encre-ouvrir" aria-expanded="false" aria-controls="encre-panneau">Filtres</button>
		</div>
		<div class="encre-panneau" id="encre-panneau">
			<?php
			$puces( 'Encre', 'encre', encre_encres() );
			$puces( 'Coût d’encre', 'cout', $couts );
			$puces( 'Rareté', 'rarete', encre_raretes() );
			$puces( 'Type', 'type', encre_types_carte() );
			$puces( 'Encrier', 'encrier', array( 'oui' => 'Avec encrier', 'non' => 'Sans encrier' ) );
			$puces( 'Format', 'core', array( 'on' => 'Jouables en Core' ) );
			?>
			<fieldset class="encre-sets">
				<legend>Chapitres et promos</legend>
				<?php foreach ( encre_cartes_sets() as $code => $set ) : ?>
					<label class="encre-case"><input type="checkbox" name="set" value="<?php echo esc_attr( $code ); ?>"><span><?php echo esc_html( $set['nom'] ); ?></span><small><?php echo (int) $set['nombre']; ?></small></label>
				<?php endforeach; ?>
			</fieldset>
			<button type="button" class="encre-bouton encre-fermer">Voir les cartes</button>
		</div>
		<div class="encre-resultats">
		<div class="encre-actifs" hidden></div>
		<p class="encre-compte" role="status"><?php echo esc_html( number_format( $etat['nombre'], 0, ',', ' ' ) ); ?> cartes</p>
		<ul class="encre-grille"><?php echo implode( '', array_map( 'encre_vignette', encre_cartes_page( $page, $par_page ) ) ); // Déjà échappé. ?></ul>
		<p class="encre-vide" hidden>Aucune carte ne correspond à ces filtres. <button type="button" class="encre-lien">Tout afficher</button></p>
		<nav class="encre-suite" aria-label="Pages du catalogue">
			<?php if ( $page > 1 ) : ?>
				<a class="encre-bouton encre-bouton--vide" href="<?php echo esc_url( add_query_arg( 'feuille', $page - 1, encre_page_url( 'cartes' ) ) ); ?>">Page précédente</a>
			<?php endif; ?>
			<?php if ( $page < $pages ) : ?>
				<a class="encre-bouton encre-bouton--vide" href="<?php echo esc_url( add_query_arg( 'feuille', $page + 1, encre_page_url( 'cartes' ) ) ); ?>">Page suivante</a>
			<?php endif; ?>
		</nav>
		<?php echo encre_credit_cartes(); // Déjà échappé. ?>
		</div>
	</form>
	<?php
	return ob_get_clean();
}

function encre_credit_cartes() {
	$etat = encre_cartes_etat();
	$date = $etat['date_prix'] ? ' du ' . encre_dates( $etat['date_prix'], $etat['date_prix'] ) : '';
	return '<p class="encre-source">Prix tendance Cardmarket' . esc_html( $date ) . ', carte normale ou, à défaut, brillante. Données des cartes : <a href="https://lorcast.com" rel="noopener">Lorcast</a> et <a href="https://lorcanajson.org" rel="noopener">LorcanaJSON</a>.</p>';
}

function encre_fiche_carte( $c ) {
	$types   = encre_types_carte();
	$raretes = encre_raretes();
	$encres  = encre_encres();
	$etats   = array( 'legal' => 'Jouable', 'not_legal' => 'Non jouable', 'banned' => 'Bannie' );
	$faits   = array(
		'Type'     => isset( $types[ $c['type'] ] ) ? $types[ $c['type'] ] : $c['type'],
		'Encre'    => implode( ' et ', array_map( function ( $e ) use ( $encres ) {
			return $encres[ $e ][0];
		}, $c['encres'] ) ),
		'Coût'     => null === $c['cout'] ? '' : $c['cout'] . ( $c['encrable'] ? ', encrable' : ', non encrable' ),
		'Force'    => 'Character' === $c['type'] ? $c['force'] : '',
		'Volonté'  => $c['volonte'],
		'Lore'     => in_array( $c['type'], array( 'Character', 'Location' ), true ) ? $c['lore'] : '',
		'Rareté'   => isset( $raretes[ $c['rarete'] ] ) ? $raretes[ $c['rarete'] ] : $c['rarete'],
		'Chapitre' => encre_nom_set( $c['set'], $c['set_nom'] ) . ', n° ' . $c['numero'],
		'Core'     => isset( $etats[ $c['core'] ] ) ? $etats[ $c['core'] ] : '',
		'Infinity' => isset( $etats[ $c['infinity'] ] ) ? $etats[ $c['infinity'] ] : '',
	);
	$prix = array_filter( array(
		'Tendance'          => $c['prix'],
		'Prix le plus bas'  => $c['prix_bas'],
		'Moyenne 30 jours'  => $c['prix_30'],
		'Tendance brillante' => $c['foil'],
	), 'is_numeric' );
	ob_start();
	?>
	<article class="encre-fiche-carte" style="<?php echo esc_attr( encre_fond_carte( $c['encres'] ) ); ?>">
		<p class="encre-retour"><a href="<?php echo esc_url( encre_page_url( 'cartes' ) ); ?>">Toutes les cartes</a></p>
		<div class="encre-face encre-face--grande"><span class="encre-cout"><?php echo esc_html( (string) $c['cout'] ); ?></span><b><?php echo esc_html( $c['nom'] ); ?></b><i><?php echo esc_html( $c['version'] ); ?></i>
			<?php if ( encre_images_actives() && $c['image']['normal'] ) : ?>
				<img src="<?php echo esc_url( $c['image']['normal'] ); ?>" alt="<?php echo esc_attr( 'Carte ' . $c['nom'] . ' ' . $c['version'] ); ?>" onerror="this.remove()">
			<?php endif; ?>
		</div>
		<div class="encre-fiche-carte-infos">
			<h1><?php echo esc_html( $c['nom'] ); ?><?php if ( $c['version'] ) : ?> <small><?php echo esc_html( $c['version'] ); ?></small><?php endif; ?></h1>
			<?php if ( $c['traduite'] ) : ?>
				<p class="encre-ou"><?php echo esc_html( $c['nom_en'] ); ?></p>
			<?php endif; ?>
			<?php if ( $c['texte'] ) : ?>
				<div class="encre-effet"><?php echo wp_kses( wpautop( esc_html( $c['texte'] ) ), array( 'p' => array(), 'br' => array() ) ); ?></div>
				<?php if ( ! $c['traduite'] ) : ?>
					<p class="encre-source">Texte français pas encore disponible.</p>
				<?php endif; ?>
			<?php endif; ?>
			<?php if ( $prix ) : ?>
				<dl class="encre-prix">
					<?php foreach ( $prix as $nom => $valeur ) : ?>
						<div><dt><?php echo esc_html( $nom ); ?></dt><dd><?php echo esc_html( encre_prix( $valeur ) ); ?></dd></div>
					<?php endforeach; ?>
				</dl>
			<?php endif; ?>
			<?php $nexus = encre_cardnexus_carte( $c ); ?>
			<?php if ( $c['cm'] || $nexus ) : ?>
				<p class="encre-actions"><?php if ( $c['cm'] ) : ?><a class="encre-bouton" href="<?php echo esc_url( 'https://www.cardmarket.com/fr/Lorcana/Products?idProduct=' . $c['cm'] ); ?>" rel="noopener">Voir les offres sur Cardmarket</a><?php endif; ?><?php echo $nexus; // Déjà échappé. ?></p>
			<?php endif; ?>
			<?php echo $c['cm'] ? encre_parrainage() : ''; // Déjà échappé. ?>
			<?php echo encre_courbe( $c ); // Déjà échappé. ?>
			<?php echo encre_carte_jouee( $c ) . encre_carte_articles( $c ) . encre_carte_alternatives( $c ); // Déjà échappé. ?>
			<dl class="encre-details">
				<?php foreach ( $faits as $nom => $valeur ) : ?>
					<?php if ( null !== $valeur && '' !== $valeur ) : ?>
						<div><dt><?php echo esc_html( $nom ); ?></dt><dd><?php echo esc_html( (string) $valeur ); ?></dd></div>
					<?php endif; ?>
				<?php endforeach; ?>
			</dl>
			<?php echo encre_credit_cartes(); // Déjà échappé. ?>
		</div>
	</article>
	<?php
	return ob_get_clean();
}

/** Les six cartes les plus chères d'un chapitre, le plus récent par défaut. */
function encre_bloc_vedettes( $code = '' ) {
	global $wpdb;
	$sets = array_intersect_key( encre_cartes_sets(), encre_chapitres() );
	if ( ! $sets ) {
		return '';
	}
	$code   = '' === $code ? (string) array_key_first( $sets ) : (string) $code;
	if ( ! isset( $sets[ $code ] ) ) {
		return '';
	}
	$cartes = array_map( function ( $l ) {
		return json_decode( $l, true );
	}, $wpdb->get_col( $wpdb->prepare( 'SELECT donnees FROM ' . encre_cartes_table() . ' WHERE set_code = %s', $code ) ) );
	$prix = function ( $c ) {
		return (float) ( null !== $c['prix'] ? $c['prix'] : $c['foil'] );
	};
	usort( $cartes, function ( $a, $b ) use ( $prix ) {
		return $prix( $b ) <=> $prix( $a );
	} );
	$html = '';
	foreach ( array_slice( $cartes, 0, 6 ) as $c ) {
		$html .= '<li><a href="' . esc_url( encre_carte_url( $c['slug'] ) ) . '" style="' . esc_attr( encre_fond_carte( $c['encres'] ) ) . '"><span class="encre-mini">'
			. ( encre_images_actives() && $c['image']['small'] ? '<img src="' . esc_url( $c['image']['small'] ) . '" alt="" loading="lazy" onerror="this.remove()">' : '' )
			. '</span><span><b>' . esc_html( $c['nom'] ) . '</b>' . esc_html( $c['version'] ) . '</span><strong>' . esc_html( encre_prix( $prix( $c ) ) ) . '</strong></a></li>';
	}
	return '<section class="encre-vedettes"><h2>Les plus chères de ' . esc_html( $sets[ $code ]['nom'] ) . '</h2><ol>' . $html . '</ol><p class="encre-suite-lien"><a href="' . esc_url( add_query_arg( array( 'set' => $code, 'tri' => 'prix' ), encre_page_url( 'cartes' ) ) ) . '">Voir tout le chapitre</a></p></section>';
}

function encre_bloc_chapitres() {
	$sets = array_intersect_key( encre_cartes_sets(), encre_chapitres() );
	if ( ! $sets ) {
		return '';
	}
	$url = encre_page_url( 'cartes' );
	ob_start();
	?>
	<div class="encre-chapitres">
		<h2>Toutes les cartes, chapitre par chapitre</h2>
		<form action="<?php echo esc_url( $url ); ?>" method="get" class="encre-recherche-accueil">
			<label for="encre-accueil-q" class="encre-sr">Chercher une carte</label>
			<input type="search" id="encre-accueil-q" name="q" placeholder="Nom d’une carte">
			<button class="encre-bouton">Chercher</button>
		</form>
		<ul>
			<?php foreach ( $sets as $code => $s ) : ?>
				<li><a href="<?php echo esc_url( add_query_arg( 'set', $code, $url ) ); ?>"><span class="encre-num"><?php echo esc_html( $code ); ?></span><b><?php echo esc_html( $s['nom'] ); ?></b><span><?php echo (int) $s['nombre']; ?> cartes</span></a></li>
			<?php endforeach; ?>
		</ul>
	</div>
	<?php
	return ob_get_clean();
}

/* ---------- Cartes citées dans un article ---------- */

/** [encre-montrer cartes="13-106, 6-93" legende="…"] : chapitre, tiret, numéro de la carte. */
add_shortcode( 'encre-montrer', function ( $attributs ) {
	global $wpdb;
	$a    = shortcode_atts( array( 'cartes' => '', 'legende' => '' ), $attributs );
	$html = '';
	foreach ( array_slice( preg_split( '/[\s,]+/', $a['cartes'], -1, PREG_SPLIT_NO_EMPTY ), 0, 12 ) as $ref ) {
		$bouts = explode( '-', $ref, 2 );
		$brut  = 2 === count( $bouts ) ? $wpdb->get_var( $wpdb->prepare( 'SELECT donnees FROM ' . encre_cartes_table() . ' WHERE set_code = %s AND numero = %s', $bouts[0], $bouts[1] ) ) : null;
		if ( ! $brut ) {
			continue;
		}
		$c     = json_decode( $brut, true );
		$html .= '<li><a class="encre-vignette" href="' . esc_url( encre_carte_url( $c['slug'] ) ) . '" style="' . esc_attr( encre_fond_carte( $c['encres'] ) ) . '"><span class="encre-face" aria-hidden="true"><span class="encre-cout">' . esc_html( (string) $c['cout'] ) . '</span>';
		if ( encre_images_actives() && $c['image']['normal'] ) {
			$html .= '<img src="' . esc_url( $c['image']['normal'] ) . '" alt="" loading="lazy" onerror="this.remove()">';
		}
		$html .= '</span><span class="encre-nom">' . esc_html( $c['nom'] ) . ( $c['version'] ? ' <i>' . esc_html( $c['version'] ) . '</i>' : '' ) . '</span></a></li>';
	}
	if ( ! $html ) {
		return '';
	}
	wp_enqueue_style( 'encre' );
	return '<figure class="encre-citees"><ul>' . $html . '</ul>' . ( $a['legende'] ? '<figcaption>' . esc_html( $a['legende'] ) . '</figcaption>' : '' ) . '</figure>';
} );

/**
 * [encre-deck titre="Jared Shorter" liste="4x10-56 3x14-22"] : le deck en images.
 * Chaque carte s'écrit : nombre, x, chapitre, tiret, numéro.
 */
add_shortcode( 'encre-deck', function ( $attributs ) {
	global $wpdb;
	$a = shortcode_atts( array( 'titre' => '', 'liste' => '' ), $attributs );
	preg_match_all( '/(\d{1,2})x(\w+)-(\w+)/', $a['liste'], $m, PREG_SET_ORDER );
	$m = array_slice( $m, 0, 100 );
	if ( ! $m ) {
		return '';
	}
	$ou  = implode( ' OR ', array_fill( 0, count( $m ), '(set_code = %s AND numero = %s)' ) );
	$val = array();
	foreach ( $m as $l ) {
		array_push( $val, $l[2], $l[3] );
	}
	$cartes = array();
	foreach ( $wpdb->get_col( $wpdb->prepare( 'SELECT donnees FROM ' . encre_cartes_table() . " WHERE $ou", $val ) ) as $brut ) {
		$c = json_decode( $brut, true );
		$cartes[ $c['set'] . '-' . $c['numero'] ] = $c;
	}
	$html  = '';
	$total = 0;
	$prix  = 0;
	$sans  = 0;
	foreach ( $m as $l ) {
		$total += (int) $l[1];
		$cle    = $l[2] . '-' . $l[3];
		if ( ! isset( $cartes[ $cle ] ) ) {
			$sans++;
			$html .= '<li>' . (int) $l[1] . ' × carte ' . esc_html( $cle ) . '</li>';
			continue;
		}
		$c = $cartes[ $cle ];
		if ( $c['prix'] ) {
			$prix += $l[1] * $c['prix'];
		} else {
			$sans++;
		}
		$nom   = $c['nom'] . ( $c['version'] ? ' – ' . $c['version'] : '' );
		$html .= '<li><a class="encre-vignette" href="' . esc_url( encre_carte_url( $c['slug'] ) ) . '" title="' . esc_attr( $nom ) . '" style="' . esc_attr( encre_fond_carte( $c['encres'] ) ) . '"><span class="encre-face"><b aria-hidden="true">' . esc_html( $c['nom'] ) . '</b><i aria-hidden="true">' . esc_html( (string) $c['version'] ) . '</i>';
		if ( encre_images_actives() && $c['image']['normal'] ) {
			$html .= '<img src="' . esc_url( $c['image']['normal'] ) . '" alt="" loading="lazy" onerror="this.remove()">';
		}
		$html .= '</span><span class="encre-fois">' . (int) $l[1] . '<span class="encre-invisible"> exemplaires de ' . esc_html( $nom ) . '</span></span></a></li>';
	}
	wp_enqueue_style( 'encre' );
	$resume = $total . ' cartes';
	if ( $prix && ! $sans ) {
		$resume .= ', environ ' . number_format( $prix, 0, ',', ' ' ) . ' € au prix Cardmarket du jour';
	}
	return '<section class="encre-deck"' . ( $a['titre'] ? ' id="' . esc_attr( sanitize_title( $a['titre'] ) ) . '"' : '' ) . '>' . ( $a['titre'] ? '<h2>' . esc_html( $a['titre'] ) . '</h2>' : '' ) . '<p>' . esc_html( $resume ) . '</p><ul>' . $html . '</ul>' . encre_deck_copier( encre_deck_liste( $a['liste'] ), $cartes ) . '</section>';
} );
