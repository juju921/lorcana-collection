<?php
/** Tournois : type de contenu, champs, formulaire d'administration. */

defined( 'ABSPATH' ) || exit;

function encre_types_tournoi() {
	return array(
		'challenge'    => array( 'un' => 'Challenge', 'plusieurs' => 'Challenges' ),
		'championnat'  => array( 'un' => 'Championnat', 'plusieurs' => 'Championnats' ),
		'qualificatif' => array( 'un' => 'Qualificatif', 'plusieurs' => 'Qualificatifs' ),
		'boutique'     => array( 'un' => 'Tournoi de boutique', 'plusieurs' => 'Boutiques' ),
	);
}

/** Champs d'un tournoi : clé => [libellé, type de champ, aide]. */
function encre_champs_tournoi() {
	return array(
		'type'      => array( 'Type de tournoi', 'type', '' ),
		'debut'     => array( 'Premier jour', 'date', '' ),
		'fin'       => array( 'Dernier jour', 'date', 'Laisse vide si le tournoi dure un seul jour.' ),
		'heure'     => array( 'Heure de début', 'time', '' ),
		'lieu'      => array( 'Lieu', 'text', 'Exemple : Eurexpo Lyon' ),
		'adresse'   => array( 'Adresse', 'text', '' ),
		'ville'     => array( 'Ville', 'text', '' ),
		'pays'      => array( 'Pays', 'text', '' ),
		'lat'       => array( 'Latitude', 'coord', '' ),
		'lng'       => array( 'Longitude', 'coord', '' ),
		'format'    => array( 'Format de jeu', 'text', 'Exemple : Core, Infinity, paquet scellé' ),
		'capacite'  => array( 'Nombre de places', 'text', '' ),
		'prix'      => array( 'Prix d’entrée', 'text', '' ),
		'lien'      => array( 'Lien d’inscription', 'url', '' ),
		'joueurs'   => array( 'Joueurs présents', 'text', 'À remplir après le tournoi.' ),
		'vainqueur' => array( 'Vainqueur', 'text', 'À remplir après le tournoi.' ),
		'deck'      => array( 'Deck vainqueur', 'text', 'À remplir après le tournoi.' ),
		'source'    => array( 'Source de l’information', 'url', '' ),
	);
}

function encre_tournois_declarer() {
	register_post_type( 'tournoi', array(
		'labels'       => array(
			'name'               => 'Tournois',
			'singular_name'      => 'Tournoi',
			'add_new'            => 'Ajouter un tournoi',
			'add_new_item'       => 'Ajouter un tournoi',
			'edit_item'          => 'Modifier le tournoi',
			'new_item'           => 'Nouveau tournoi',
			'view_item'          => 'Voir le tournoi',
			'search_items'       => 'Chercher un tournoi',
			'not_found'          => 'Aucun tournoi.',
			'not_found_in_trash' => 'Aucun tournoi dans la corbeille.',
			'all_items'          => 'Tous les tournois',
			'menu_name'          => 'Tournois',
		),
		'public'       => true,
		'show_in_rest' => true,
		'menu_icon'    => 'dashicons-location-alt',
		'menu_position' => 21,
		'supports'     => array( 'title', 'editor', 'thumbnail' ),
		'has_archive'  => false,
		'rewrite'      => array( 'slug' => 'tournoi', 'with_front' => false ),
	) );
}
add_action( 'init', 'encre_tournois_declarer' );

/** Nettoie un champ selon son type. */
function encre_nettoyer_champ( $cle, $valeur ) {
	$champs = encre_champs_tournoi();
	$valeur = is_scalar( $valeur ) ? trim( (string) $valeur ) : '';
	switch ( $champs[ $cle ][1] ) {
		case 'type':
			return array_key_exists( $valeur, encre_types_tournoi() ) ? $valeur : 'boutique';
		case 'date':
			$date = DateTime::createFromFormat( '!Y-m-d', $valeur );
			return $date && $date->format( 'Y-m-d' ) === $valeur ? $valeur : '';
		case 'coord':
			$valeur = str_replace( ',', '.', $valeur );
			$max    = 'lat' === $cle ? 90 : 180;
			return is_numeric( $valeur ) && abs( (float) $valeur ) <= $max ? (string) round( (float) $valeur, 5 ) : '';
		case 'time':
			return preg_match( '/^([01]\d|2[0-3]):[0-5]\d$/', $valeur ) ? $valeur : '';
		case 'url':
			return esc_url_raw( $valeur, array( 'http', 'https' ) );
	}
	return sanitize_text_field( $valeur );
}

function encre_enregistrer_tournoi( $id, $valeurs ) {
	foreach ( encre_champs_tournoi() as $cle => $champ ) {
		if ( array_key_exists( $cle, $valeurs ) ) {
			// update_post_meta retire un niveau d'antislashs : wp_slash le compense.
			update_post_meta( $id, '_encre_' . $cle, wp_slash( encre_nettoyer_champ( $cle, $valeurs[ $cle ] ) ) );
		}
	}
	$debut = get_post_meta( $id, '_encre_debut', true );
	$fin   = get_post_meta( $id, '_encre_fin', true );
	if ( $debut && ( ! $fin || $fin < $debut ) ) {
		update_post_meta( $id, '_encre_fin', $debut );
	}
}

/** Un tournoi sous forme de tableau, prêt à afficher. */
function encre_tournoi( $post ) {
	$post = get_post( $post );
	$t    = array( 'id' => $post->ID, 'titre' => get_the_title( $post ), 'url' => get_permalink( $post ) );
	foreach ( encre_champs_tournoi() as $cle => $champ ) {
		$t[ $cle ] = (string) get_post_meta( $post->ID, '_encre_' . $cle, true );
	}
	$t['type']  = $t['type'] ? $t['type'] : 'boutique';
	$t['fin']   = $t['fin'] ? $t['fin'] : $t['debut'];
	$t['passe'] = $t['fin'] && $t['fin'] < wp_date( 'Y-m-d' );
	return $t;
}

/** Tous les tournois publiés et datés, du plus ancien au plus récent. */
function encre_tournois() {
	static $liste = null;
	if ( null === $liste ) {
		$posts = get_posts( array(
			'post_type'        => 'tournoi',
			'posts_per_page'   => -1,
			'post_status'      => 'publish',
			'suppress_filters' => false,
		) );
		$liste = array_values( array_filter( array_map( 'encre_tournoi', $posts ), function ( $t ) {
			return '' !== $t['debut'];
		} ) );
		usort( $liste, function ( $a, $b ) {
			return strcmp( $a['debut'] . $a['titre'], $b['debut'] . $b['titre'] );
		} );
	}
	return $liste;
}

function encre_mois( $n, $court = false ) {
	$longs  = array( 1 => 'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre' );
	$courts = array( 1 => 'janv.', 'févr.', 'mars', 'avril', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.' );
	return $court ? $courts[ (int) $n ] : $longs[ (int) $n ];
}

/** « 7 au 9 mai 2027 », « 31 octobre au 1er novembre 2026 »… */
function encre_dates( $debut, $fin, $annee = true ) {
	if ( ! $debut ) {
		return '';
	}
	list( $a1, $m1, $j1 ) = array_map( 'intval', explode( '-', $debut ) );
	list( $a2, $m2, $j2 ) = array_map( 'intval', explode( '-', $fin ? $fin : $debut ) );
	$jour = function ( $j ) {
		return 1 === $j ? '1er' : (string) $j;
	};
	$bout = $jour( $j2 ) . ' ' . encre_mois( $m2 ) . ( $annee ? ' ' . $a2 : '' );
	if ( $debut === $fin || ! $fin ) {
		return $bout;
	}
	$tete = $jour( $j1 );
	if ( $m1 !== $m2 || $a1 !== $a2 ) {
		$tete .= ' ' . encre_mois( $m1 ) . ( $a1 !== $a2 ? ' ' . $a1 : '' );
	}
	return $tete . ' au ' . $bout;
}

/* ---------- Administration ---------- */

/** Formulaire classique : les champs du tournoi sont visibles dès l'ouverture. */
add_filter( 'use_block_editor_for_post_type', function ( $oui, $type ) {
	return 'tournoi' === $type ? false : $oui;
}, 10, 2 );

add_filter( 'enter_title_here', function ( $texte, $post ) {
	return 'tournoi' === $post->post_type ? 'Nom du tournoi' : $texte;
}, 10, 2 );

add_action( 'add_meta_boxes_tournoi', function () {
	add_meta_box( 'encre-tournoi', 'Infos du tournoi', 'encre_boite_tournoi', 'tournoi', 'normal', 'high' );
} );

function encre_boite_tournoi( $post ) {
	wp_nonce_field( 'encre_tournoi', 'encre_nonce' );
	echo '<div class="encre-champs">';
	foreach ( encre_champs_tournoi() as $cle => $champ ) {
		$valeur = (string) get_post_meta( $post->ID, '_encre_' . $cle, true );
		$nom    = 'encre_' . $cle;
		echo '<p class="encre-champ"><label for="' . esc_attr( $nom ) . '">' . esc_html( $champ[0] ) . '</label>';
		if ( 'type' === $champ[1] ) {
			echo '<select id="' . esc_attr( $nom ) . '" name="' . esc_attr( $nom ) . '">';
			foreach ( encre_types_tournoi() as $type => $noms ) {
				echo '<option value="' . esc_attr( $type ) . '"' . selected( $valeur, $type, false ) . '>' . esc_html( $noms['un'] ) . '</option>';
			}
			echo '</select>';
		} else {
			$type = 'coord' === $champ[1] ? 'text' : $champ[1];
			echo '<input type="' . esc_attr( $type ) . '" id="' . esc_attr( $nom ) . '" name="' . esc_attr( $nom ) . '" value="' . esc_attr( $valeur ) . '">';
		}
		if ( $champ[2] ) {
			echo '<span class="description">' . esc_html( $champ[2] ) . '</span>';
		}
		echo '</p>';
	}
	echo '</div>';
	echo '<p><button type="button" class="button" id="encre-placer">Placer sur la carte avec le lieu et la ville</button> <span id="encre-placer-etat" role="status"></span></p>';
	echo '<div id="encre-carte-admin" data-monde="' . esc_url( ENCRE_URL . 'data/monde.json' ) . '"></div>';
	echo '<p class="description">Tu peux aussi cliquer sur la carte pour déplacer le point. La recherche d’adresse interroge OpenStreetMap.</p>';
}

add_action( 'save_post_tournoi', function ( $id ) {
	if ( ! isset( $_POST['encre_nonce'] ) || ! wp_verify_nonce( sanitize_key( $_POST['encre_nonce'] ), 'encre_tournoi' ) ) {
		return;
	}
	if ( ( defined( 'DOING_AUTOSAVE' ) && DOING_AUTOSAVE ) || ! current_user_can( 'edit_post', $id ) ) {
		return;
	}
	$valeurs = array();
	foreach ( encre_champs_tournoi() as $cle => $champ ) {
		if ( isset( $_POST[ 'encre_' . $cle ] ) ) {
			$valeurs[ $cle ] = wp_unslash( $_POST[ 'encre_' . $cle ] ); // Nettoyé dans encre_nettoyer_champ().
		}
	}
	encre_enregistrer_tournoi( $id, $valeurs );
} );

add_action( 'admin_enqueue_scripts', function ( $page ) {
	$ecran = get_current_screen();
	if ( ! $ecran || 'tournoi' !== $ecran->post_type || ! in_array( $page, array( 'post.php', 'post-new.php' ), true ) ) {
		return;
	}
	wp_enqueue_style( 'encre-leaflet', ENCRE_URL . 'assets/leaflet/leaflet.css', array(), '1.9.4' );
	wp_enqueue_script( 'encre-leaflet', ENCRE_URL . 'assets/leaflet/leaflet.js', array(), '1.9.4', true );
	wp_enqueue_script( 'encre-admin', ENCRE_URL . 'assets/admin.js', array( 'encre-leaflet' ), ENCRE_VERSION, true );
	wp_add_inline_style( 'encre-leaflet', '.encre-champs{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:4px 18px}.encre-champ{margin:.4em 0}.encre-champ label{display:block;font-weight:600;margin-bottom:4px}.encre-champ input,.encre-champ select{width:100%;max-width:none}#encre-carte-admin{height:340px;background:#dfe6ec}' );
} );

add_filter( 'manage_tournoi_posts_columns', function ( $colonnes ) {
	unset( $colonnes['date'] );
	return $colonnes + array( 'encre_dates' => 'Dates', 'encre_ville' => 'Ville', 'encre_type' => 'Type', 'encre_vainqueur' => 'Vainqueur' );
} );

add_action( 'manage_tournoi_posts_custom_column', function ( $colonne, $id ) {
	$t = encre_tournoi( $id );
	if ( 'encre_dates' === $colonne ) {
		echo esc_html( $t['debut'] ? encre_dates( $t['debut'], $t['fin'] ) : 'À dater' );
	} elseif ( 'encre_ville' === $colonne ) {
		echo esc_html( $t['ville'] . ( '' === $t['lat'] ? ' (pas encore sur la carte)' : '' ) );
	} elseif ( 'encre_type' === $colonne ) {
		$types = encre_types_tournoi();
		echo esc_html( $types[ $t['type'] ]['un'] );
	} elseif ( 'encre_vainqueur' === $colonne ) {
		echo esc_html( $t['vainqueur'] ? $t['vainqueur'] : ( $t['passe'] ? 'À remplir' : '' ) );
	}
}, 10, 2 );

add_filter( 'manage_edit-tournoi_sortable_columns', function ( $colonnes ) {
	$colonnes['encre_dates'] = 'encre_dates';
	return $colonnes;
} );

add_action( 'pre_get_posts', function ( $q ) {
	if ( is_admin() && $q->is_main_query() && 'tournoi' === $q->get( 'post_type' ) && in_array( $q->get( 'orderby' ), array( '', 'encre_dates' ), true ) ) {
		// Garde aussi les tournois sans date.
		$q->set( 'meta_query', array(
			'relation' => 'OR',
			'debut'    => array( 'key' => '_encre_debut', 'compare' => 'EXISTS' ),
			array( 'key' => '_encre_debut', 'compare' => 'NOT EXISTS' ),
		) );
		$q->set( 'orderby', array( 'debut' => 'asc' === strtolower( (string) $q->get( 'order' ) ) ? 'ASC' : 'DESC' ) );
	}
} );
