<?php
/** Catalogue : table des cartes, mise à jour quotidienne, adresses des fiches. */

defined( 'ABSPATH' ) || exit;

/** Fichiers préparés chaque jour par l'appli lorcana-collection. */
const ENCRE_SOURCE = 'https://djwlzctjoxfclzjcenrm.supabase.co/storage/v1/object/public/prices/';

function encre_encres() {
	return array(
		'Amber'    => array( 'Ambre', '#F4B223' ),
		'Amethyst' => array( 'Améthyste', '#A65DB5' ),
		'Emerald'  => array( 'Émeraude', '#36AC5A' ),
		'Ruby'     => array( 'Rubis', '#E23B55' ),
		'Sapphire' => array( 'Saphir', '#2A9BDC' ),
		'Steel'    => array( 'Acier', '#9AA4B1' ),
	);
}

function encre_raretes() {
	return array(
		'Common'     => 'Commune',
		'Uncommon'   => 'Peu commune',
		'Rare'       => 'Rare',
		'Super_rare' => 'Super rare',
		'Legendary'  => 'Légendaire',
		'Epic'       => 'Épique',
		'Enchanted'  => 'Enchantée',
		'Iconic'     => 'Iconique',
		'Promo'      => 'Promo',
	);
}

function encre_types_carte() {
	return array(
		'Character' => 'Personnage',
		'Action'    => 'Action',
		'Song'      => 'Chanson',
		'Item'      => 'Objet',
		'Location'  => 'Lieu',
	);
}

/** Noms français des chapitres ; les autres sets gardent leur nom d'origine. */
function encre_chapitres() {
	return array(
		'1'  => 'Premier Chapitre',
		'2'  => 'L’Ascension des Floodborn',
		'3'  => 'Les Terres d’Encres',
		'4'  => 'Le Retour d’Ursula',
		'5'  => 'Ciel Scintillant',
		'6'  => 'La Mer Azurite',
		'7'  => 'L’Île d’Archazia',
		'8'  => 'Le Règne de Jafar',
		'9'  => 'Fabuleux',
		'10' => 'Lueurs dans les Profondeurs',
		'11' => 'Givresort',
		'12' => 'Contrées Inconnues',
		'13' => 'Invasion Épineuse !',
		'14' => 'Hyperia City',
		'15' => 'Entrez en Encresombre',
	);
}

function encre_nom_set( $code, $nom ) {
	$fr = encre_chapitres();
	return isset( $fr[ $code ] ) ? $fr[ $code ] : $nom;
}

function encre_cartes_table() {
	global $wpdb;
	return $wpdb->prefix . 'encre_cartes';
}

function encre_cartes_creer_table() {
	global $wpdb;
	require_once ABSPATH . 'wp-admin/includes/upgrade.php';
	dbDelta( 'CREATE TABLE ' . encre_cartes_table() . " (
		slug varchar(190) NOT NULL,
		carte_id varchar(64) NOT NULL,
		nom varchar(190) NOT NULL,
		set_code varchar(20) NOT NULL,
		set_date date DEFAULT NULL,
		numero varchar(20) NOT NULL,
		rang int NOT NULL DEFAULT 0,
		donnees longtext NOT NULL,
		PRIMARY KEY  (slug),
		KEY tri (set_date,rang)
	) " . $wpdb->get_charset_collate() . ';' );
}

/* ---------- Mise à jour ---------- */

/** Lit un fichier JSON en ligne, ou sa copie fournie avec l'extension. */
function encre_lire_source( $nom, $copie, $en_ligne ) {
	if ( $en_ligne ) {
		$rep = wp_remote_get( ENCRE_SOURCE . $nom, array( 'timeout' => 30, 'limit_response_size' => 20 * MB_IN_BYTES ) );
		if ( is_wp_error( $rep ) ) {
			return $rep;
		}
		if ( 200 !== wp_remote_retrieve_response_code( $rep ) ) {
			return new WP_Error( 'encre_http', 'Réponse ' . wp_remote_retrieve_response_code( $rep ) . ' pour ' . $nom );
		}
		$brut = wp_remote_retrieve_body( $rep );
	} else {
		$brut = gzdecode( file_get_contents( ENCRE_DOSSIER . 'data/' . $copie ) );
	}
	$json = json_decode( $brut, true );
	return is_array( $json ) ? $json : new WP_Error( 'encre_json', 'Fichier illisible : ' . $nom );
}

/**
 * Remplace le catalogue. En ligne pour la mise à jour quotidienne ; avec la
 * copie fournie pour la première installation si le réseau ne répond pas.
 */
function encre_cartes_mettre_a_jour( $en_ligne = true ) {
	global $wpdb;
	wp_raise_memory_limit( 'admin' );
	$cartes = encre_lire_source( 'cards.json', 'cartes.json.gz', $en_ligne );
	if ( is_wp_error( $cartes ) ) {
		return encre_cartes_erreur( $cartes );
	}
	$prix = encre_lire_source( 'latest.json', 'prix.json.gz', $en_ligne );
	if ( is_wp_error( $prix ) ) {
		return encre_cartes_erreur( $prix );
	}

	$recues = isset( $cartes['cards'] ) && is_array( $cartes['cards'] ) ? array_filter( $cartes['cards'], 'is_array' ) : array();
	$lignes = array();
	foreach ( encre_ecarter_textes_douteux( $recues ) as $c ) {
		$ligne = encre_carte_normaliser( $c, isset( $prix['prices'] ) ? $prix['prices'] : array() );
		if ( $ligne ) {
			$base = $ligne['slug'];
			for ( $i = 2; isset( $lignes[ $ligne['slug'] ] ); $i++ ) {
				$ligne['slug'] = $base . '-' . $i;
			}
			$lignes[ $ligne['slug'] ] = $ligne;
		}
	}
	// Un fichier tronqué ne doit pas vider le catalogue.
	$avant = (int) $wpdb->get_var( 'SELECT COUNT(*) FROM ' . encre_cartes_table() );
	if ( count( $lignes ) < 100 || count( $lignes ) < $avant * 0.8 ) {
		return encre_cartes_erreur( new WP_Error( 'encre_court', 'Le fichier reçu ne contient que ' . count( $lignes ) . ' cartes, l’ancien catalogue est gardé.' ) );
	}

	$table = encre_cartes_table();
	$wpdb->query( 'START TRANSACTION' );
	$ok = false !== $wpdb->query( "DELETE FROM $table" );
	foreach ( array_chunk( $lignes, 200 ) as $lot ) {
		$valeurs = array();
		foreach ( $lot as $l ) {
			array_push( $valeurs, $l['slug'], $l['id'], $l['nom'], $l['set'], $l['date'], $l['numero'], $l['rang'], wp_json_encode( $l, JSON_UNESCAPED_UNICODE ) );
		}
		$trous = implode( ',', array_fill( 0, count( $lot ), '(%s,%s,%s,%s,%s,%s,%d,%s)' ) );
		$ok    = $ok && false !== $wpdb->query( $wpdb->prepare( "INSERT INTO $table (slug,carte_id,nom,set_code,set_date,numero,rang,donnees) VALUES $trous", $valeurs ) );
	}
	if ( ! $ok ) {
		$erreur = $wpdb->last_error;
		$wpdb->query( 'ROLLBACK' );
		return encre_cartes_erreur( new WP_Error( 'encre_sql', 'Base de données : ' . $erreur ) );
	}
	$wpdb->query( 'COMMIT' );

	$etat = array(
		'nombre'     => count( $lignes ),
		'traduites'  => count( array_filter( wp_list_pluck( $lignes, 'traduite' ) ) ),
		'date_prix'  => isset( $prix['updatedAt'] ) ? substr( (string) $prix['updatedAt'], 0, 10 ) : '',
		'verifie_le' => time(),
		'erreur'     => '',
	);
	$ecrit = encre_cartes_ecrire_index( $lignes );
	if ( is_wp_error( $ecrit ) ) {
		$etat['erreur'] = $ecrit->get_error_message();
	} else {
		$etat['index'] = $ecrit;
	}
	update_option( 'encre_etat_cartes', $etat, false );
	return $etat;
}
add_action( 'encre_maj_cartes', 'encre_cartes_mettre_a_jour' );

function encre_cartes_erreur( $erreur ) {
	$etat               = encre_cartes_etat();
	$etat['erreur']     = $erreur->get_error_message();
	$etat['verifie_le'] = time();
	update_option( 'encre_etat_cartes', $etat, false );
	return $erreur;
}

function encre_cartes_etat() {
	return wp_parse_args( get_option( 'encre_etat_cartes', array() ), array( 'nombre' => 0, 'traduites' => 0, 'date_prix' => '', 'verifie_le' => 0, 'erreur' => '', 'index' => '' ) );
}

/**
 * Les textes français sont associés aux cartes par numéro, et certaines séries
 * de numéros sont décalées à la source : la carte 3 d'Hyperia City (Max Goof)
 * reçoit le texte d'Arthur. On compare chaque texte français à l'anglais et on
 * garde l'anglais quand les deux ne parlent pas de la même carte.
 */
function encre_ecarter_textes_douteux( $cartes ) {
	$cartes = array_values( $cartes );
	$lire   = function ( $c, $cle ) {
		return isset( $c[ $cle ] ) && is_string( $c[ $cle ] ) ? trim( $c[ $cle ] ) : '';
	};
	$noms = array(); // Traductions vues pour chaque nom anglais.
	foreach ( $cartes as $c ) {
		if ( $lire( $c, 'name_fr' ) ) {
			$en = $lire( $c, 'name' );
			$fr = $lire( $c, 'name_fr' );
			$noms[ $en ][ $fr ] = isset( $noms[ $en ][ $fr ] ) ? $noms[ $en ][ $fr ] + 1 : 1;
		}
	}
	$capacites = array( 'Singer' => 'Mélomane', 'Shift' => 'Alter', 'Bodyguard' => 'Rempart', 'Support' => 'Soutien', 'Rush' => 'Charge', 'Evasive' => 'Insaisissable', 'Ward' => 'Hors d[\'’]atteinte', 'Challenger' => 'Offensif', 'Reckless' => 'Combattant', 'Resist' => 'Résistance' );
	$chiffres  = function ( $texte ) {
		preg_match_all( '/\d+/', preg_replace( '/\([^)]*\)/', '', $texte ), $m );
		sort( $m[0] );
		return $m[0];
	};

	$sets  = array(); // set => numéro => liste de positions.
	$etats = array(); // position => 'sur', 'neutre', 'leger' ou 'faux'.
	foreach ( $cartes as $i => $c ) {
		if ( ! $lire( $c, 'name_fr' ) ) {
			continue;
		}
		$en     = $lire( $c, 'text' );
		$fr     = $lire( $c, 'text_fr' );
		$vus    = $noms[ $lire( $c, 'name' ) ];
		$total  = array_sum( $vus );
		$usuel  = array_search( max( $vus ), $vus, true );
		$connu  = $total >= 3 && max( $vus ) / $total > 0.6;
		$proche = false !== mb_stripos( $usuel, $lire( $c, 'name_fr' ) ) || false !== mb_stripos( $lire( $c, 'name_fr' ), $usuel );
		$faux   = ( $connu && ! $proche ) || ( '' === $en ) !== ( '' === $fr ) || ( '' === $lire( $c, 'version' ) ) !== ( '' === $lire( $c, 'version_fr' ) );
		foreach ( $capacites as $a => $b ) {
			$faux = $faux || preg_match( '/^' . $a . '\b/mu', $en ) !== preg_match( '/^' . $b . '/mu', $fr );
		}
		$meme        = ( $connu && $proche ) || $lire( $c, 'name' ) === $lire( $c, 'name_fr' );
		$etats[ $i ] = $faux ? 'faux' : ( $chiffres( $en ) !== $chiffres( $fr ) ? 'leger' : ( $meme ? 'sur' : 'neutre' ) );
		$set         = isset( $c['set']['code'] ) ? (string) $c['set']['code'] : '';
		$sets[ $set ][ (int) $lire( $c, 'collector_number' ) ][] = $i;
	}
	// Les décalages touchent des numéros qui se suivent : un doute léger, ou une
	// carte prise entre deux erreurs, compte comme faux.
	$faux_vers = function ( $numeros, $n, $sens ) use ( $etats ) {
		foreach ( array( 1, 2 ) as $pas ) {
			foreach ( isset( $numeros[ $n + $sens * $pas ] ) ? $numeros[ $n + $sens * $pas ] : array() as $j ) {
				if ( 'faux' === $etats[ $j ] ) {
					return true;
				}
			}
		}
		return false;
	};
	foreach ( $sets as $numeros ) {
		foreach ( $numeros as $n => $positions ) {
			$avant = $faux_vers( $numeros, $n, -1 );
			$apres = $faux_vers( $numeros, $n, 1 );
			foreach ( $positions as $i ) {
				$e = $etats[ $i ];
				if ( 'faux' === $e || ( 'leger' === $e && ( $avant || $apres ) ) || ( 'neutre' === $e && $avant && $apres ) ) {
					unset( $cartes[ $i ]['name_fr'], $cartes[ $i ]['version_fr'], $cartes[ $i ]['text_fr'] );
				}
			}
		}
	}
	return $cartes;
}

/**
 * Interdictions officielles que la source des cartes n'indique pas encore.
 * Mon livre d'aventure : Core, 3 novembre 2026. Flaversham : Infinity, 26 mars 2026.
 */
function encre_interdictions() {
	return array(
		'My Adventure Book'           => 'core',
		'Hiram Flaversham - Toymaker' => 'infinity',
	);
}

/** Ne garde que les champs utiles d'une carte. */
function encre_carte_normaliser( $c, $prix ) {
	$texte = function ( $v ) {
		return is_scalar( $v ) ? trim( (string) $v ) : '';
	};
	$id     = $texte( isset( $c['id'] ) ? $c['id'] : '' );
	$set    = $texte( isset( $c['set']['code'] ) ? $c['set']['code'] : '' );
	$numero = $texte( isset( $c['collector_number'] ) ? $c['collector_number'] : '' );
	if ( '' === $id || '' === $set || empty( $c['name'] ) ) {
		return null;
	}
	$nom     = $texte( ! empty( $c['name_fr'] ) ? $c['name_fr'] : $c['name'] );
	$version = $texte( ! empty( $c['name_fr'] ) ? ( isset( $c['version_fr'] ) ? $c['version_fr'] : '' ) : ( isset( $c['version'] ) ? $c['version'] : '' ) );
	$p       = isset( $prix[ $id ] ) && is_array( $prix[ $id ] ) ? $prix[ $id ] : array();
	$euros   = function ( $cle ) use ( $p ) {
		return isset( $p[ $cle ] ) && is_numeric( $p[ $cle ] ) && $p[ $cle ] > 0 ? round( (float) $p[ $cle ], 2 ) : null;
	};
	$image = array();
	foreach ( array( 'small', 'normal' ) as $taille ) {
		$u = isset( $c['image_uris']['digital'][ $taille ] ) ? (string) $c['image_uris']['digital'][ $taille ] : '';
		$image[ $taille ] = 0 === strpos( $u, 'https://cards.lorcast.io/' ) ? esc_url_raw( $u ) : '';
	}
	$types = array_map( $texte, isset( $c['type'] ) ? (array) $c['type'] : array() );
	$type  = in_array( 'Song', $types, true ) ? 'Song' : ( $types ? $types[0] : '' );
	$nombre = function ( $cle ) use ( $c ) {
		return isset( $c[ $cle ] ) && is_numeric( $c[ $cle ] ) ? (int) $c[ $cle ] : null;
	};
	$interdits = encre_interdictions();
	$nom_en    = trim( $texte( $c['name'] ) . ( ! empty( $c['version'] ) ? ' - ' . $texte( $c['version'] ) : '' ) );
	if ( isset( $interdits[ $nom_en ] ) ) {
		$c['legalities'] = array( $interdits[ $nom_en ] => 'banned' ) + ( isset( $c['legalities'] ) ? (array) $c['legalities'] : array() );
	}
	return array(
		'slug'     => substr( sanitize_title( $set . '-' . $numero . '-' . $nom . ' ' . $version ), 0, 170 ),
		'id'       => $id,
		'nom'      => $nom,
		'version'  => $version,
		'nom_en'   => $nom_en,
		'traduite' => ! empty( $c['name_fr'] ),
		'texte'    => $texte( ! empty( $c['text_fr'] ) ? $c['text_fr'] : ( isset( $c['text'] ) ? $c['text'] : '' ) ),
		'encres'   => array_values( array_intersect( array_map( $texte, ! empty( $c['inks'] ) ? (array) $c['inks'] : ( ! empty( $c['ink'] ) ? array( $c['ink'] ) : array() ) ), array_keys( encre_encres() ) ) ),
		'cout'     => $nombre( 'cost' ),
		'encrable' => ! empty( $c['inkwell'] ),
		'classes'  => implode( ' ', array_map( $texte, isset( $c['classifications'] ) ? (array) $c['classifications'] : array() ) ),
		'type'     => $type,
		'force'    => $nombre( 'strength' ),
		'volonte'  => $nombre( 'willpower' ),
		'lore'     => $nombre( 'lore' ),
		'rarete'   => $texte( isset( $c['rarity'] ) ? $c['rarity'] : '' ),
		'set'      => $set,
		'set_nom'  => $texte( isset( $c['set']['name'] ) ? $c['set']['name'] : $set ),
		'date'     => preg_match( '/^\d{4}-\d\d-\d\d$/', $texte( isset( $c['set_released_at'] ) ? $c['set_released_at'] : '' ) ) ? $c['set_released_at'] : '1970-01-01',
		'numero'   => $numero,
		'rang'     => (int) $numero,
		'core'     => $texte( isset( $c['legalities']['core'] ) ? $c['legalities']['core'] : '' ),
		'infinity' => $texte( isset( $c['legalities']['infinity'] ) ? $c['legalities']['infinity'] : '' ),
		'prix'     => $euros( 'trend' ),
		'prix_bas' => $euros( 'low' ),
		'prix_30'  => $euros( 'avg30' ),
		'foil'     => $euros( 'trendFoil' ),
		'cm'       => isset( $p['cardmarketId'] ) ? (int) $p['cardmarketId'] : 0,
		'image'    => $image,
	);
}

/** Petit fichier lu par le navigateur pour filtrer sans recharger la page. */
function encre_cartes_ecrire_index( $lignes ) {
	$dossier = wp_upload_dir();
	if ( ! empty( $dossier['error'] ) ) {
		return new WP_Error( 'encre_dossier', $dossier['error'] );
	}
	$chemin = $dossier['basedir'] . '/encre-lorcana';
	usort( $lignes, 'encre_cartes_ordre' );
	$sets = array();
	$out  = array();
	$textes = array(); // Même ordre que les cartes ; chargé après elles, pour la recherche.
	foreach ( $lignes as $l ) {
		$textes[]          = trim( $l['texte'] . ' ' . $l['classes'] );
		$sets[ $l['set'] ] = encre_nom_set( $l['set'], $l['set_nom'] );
		$out[]             = array(
			$l['slug'], $l['nom'], $l['version'], $l['encres'], $l['cout'], $l['type'], $l['rarete'], $l['set'], $l['numero'],
			null !== $l['prix'] ? $l['prix'] : $l['foil'], 'legal' === $l['core'] ? 1 : 0,
			$l['traduite'] ? $l['nom_en'] : '', str_replace( 'https://cards.lorcast.io/card/digital/small/', '', $l['image']['small'] ),
			$l['encrable'] ? 1 : 0, $l['foil'],
		);
	}
	$json = wp_json_encode( array( 'sets' => $sets, 'cartes' => $out ), JSON_UNESCAPED_UNICODE );
	if ( ! wp_mkdir_p( $chemin ) || false === file_put_contents( $chemin . '/cartes.json', $json, LOCK_EX ) ) {
		return new WP_Error( 'encre_ecriture', 'Impossible d’écrire dans ' . $chemin );
	}
	$recherche = wp_json_encode( $textes, JSON_UNESCAPED_UNICODE );
	if ( false === file_put_contents( $chemin . '/textes.json', $recherche, LOCK_EX ) ) {
		return new WP_Error( 'encre_ecriture', 'Impossible d’écrire dans ' . $chemin );
	}
	return substr( md5( $json . $recherche ), 0, 8 );
}

/** Chapitres récents d'abord, puis promos ; dans un set, numéro de collection. */
function encre_cartes_ordre( $a, $b ) {
	return ctype_digit( $b['set'] ) - ctype_digit( $a['set'] ) ?: strcmp( $b['date'], $a['date'] ) ?: strcmp( $b['set'], $a['set'] ) ?: ( $a['rang'] - $b['rang'] ) ?: strcmp( $a['numero'], $b['numero'] );
}

/* ---------- Lecture ---------- */

function encre_carte( $slug ) {
	global $wpdb;
	$brut = $wpdb->get_var( $wpdb->prepare( 'SELECT donnees FROM ' . encre_cartes_table() . ' WHERE slug = %s', $slug ) );
	return $brut ? json_decode( $brut, true ) : null;
}

function encre_cartes_page( $page, $par_page ) {
	global $wpdb;
	$lignes = $wpdb->get_col( $wpdb->prepare(
		'SELECT donnees FROM ' . encre_cartes_table() . ' ORDER BY (set_code + 0 > 0) DESC, set_date DESC, set_code DESC, rang ASC, numero ASC LIMIT %d OFFSET %d',
		$par_page,
		( $page - 1 ) * $par_page
	) );
	return array_map( function ( $l ) {
		return json_decode( $l, true );
	}, $lignes );
}

/** Sets présents dans le catalogue : code => [nom, date, nombre]. */
function encre_cartes_sets() {
	global $wpdb;
	$sets = array();
	foreach ( $wpdb->get_results( 'SELECT set_code, MIN(set_date) AS d, COUNT(*) AS n, MIN(donnees) AS ex FROM ' . encre_cartes_table() . ' GROUP BY set_code ORDER BY (set_code + 0 > 0) DESC, d DESC, set_code DESC' ) as $s ) {
		$ex                     = json_decode( $s->ex, true );
		$sets[ $s->set_code ] = array( 'nom' => encre_nom_set( $s->set_code, $ex['set_nom'] ), 'date' => $s->d, 'nombre' => (int) $s->n );
	}
	return $sets;
}

function encre_prix( $n ) {
	return null === $n ? 'n.c.' : number_format( $n, 2, ',', ' ' ) . ' €';
}

/* ---------- Adresses /cartes/<fiche>/ ---------- */

function encre_page_url( $cle ) {
	$pages = get_option( 'encre_pages', array() );
	$url   = ! empty( $pages[ $cle ] ) ? get_permalink( $pages[ $cle ] ) : false;
	return $url ? $url : home_url( '/' . $cle . '/' );
}

function encre_carte_url( $slug ) {
	$base = encre_page_url( 'cartes' );
	return get_option( 'permalink_structure' ) ? trailingslashit( $base ) . $slug . '/' : add_query_arg( 'fiche_carte', $slug, $base );
}

function encre_cartes_regles() {
	$pages = get_option( 'encre_pages', array() );
	$uri   = ! empty( $pages['cartes'] ) ? get_page_uri( $pages['cartes'] ) : '';
	$uri   = $uri ? $uri : 'cartes';
	add_rewrite_rule( '^' . preg_quote( $uri, '#' ) . '/([^/]+)/?$', 'index.php?pagename=' . $uri . '&fiche_carte=$matches[1]', 'top' );
}
add_action( 'init', 'encre_cartes_regles' );

add_filter( 'query_vars', function ( $vars ) {
	$vars[] = 'fiche_carte';
	return $vars;
} );

/** Carte demandée par l'adresse, ou null. */
function encre_carte_demandee() {
	static $cache = array();
	$slug = (string) get_query_var( 'fiche_carte' );
	if ( '' === $slug ) {
		return null;
	}
	if ( ! array_key_exists( $slug, $cache ) ) {
		$cache[ $slug ] = encre_carte( sanitize_title( $slug ) );
	}
	return $cache[ $slug ];
}

add_action( 'template_redirect', function () {
	if ( '' !== (string) get_query_var( 'fiche_carte' ) && ! encre_carte_demandee() ) {
		global $wp_query;
		$wp_query->set_404();
		status_header( 404 );
		nocache_headers();
	}
}, 1 );

add_filter( 'redirect_canonical', function ( $url ) {
	return get_query_var( 'fiche_carte' ) ? false : $url;
} );

add_filter( 'get_canonical_url', function ( $url ) {
	$c = encre_carte_demandee();
	return $c ? encre_carte_url( $c['slug'] ) : $url;
} );

add_filter( 'document_title_parts', function ( $parties ) {
	$c = encre_carte_demandee();
	if ( $c ) {
		$parties['title'] = $c['nom'] . ( $c['version'] ? ' – ' . $c['version'] : '' ) . ' (' . encre_nom_set( $c['set'], $c['set_nom'] ) . ')';
	}
	return $parties;
} );
