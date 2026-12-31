<?php
/** Ce qui relie une fiche carte au reste du site : decks, articles et cartes moins chères. */

defined( 'ABSPATH' ) || exit;

/** Guides publiés, pour la page Decks. */
function encre_guides_liste() {
	$posts = get_posts( array( 'category_name' => 'guides', 'numberposts' => 12, 'post_status' => 'publish' ) );
	if ( ! $posts ) {
		return '';
	}
	return '<section class="encre-guides"><h2>Apprendre à les jouer</h2><ul>' . implode( '', array_map( function ( $p ) {
		return '<li><a href="' . esc_url( get_permalink( $p ) ) . '">' . esc_html( get_the_title( $p ) ) . '</a><span>' . esc_html( $p->post_excerpt ) . '</span></li>';
	}, $posts ) ) . '</ul></section>';
}

/** Les tournois où la carte a été jouée, toutes éditions confondues. */
function encre_carte_jouee( $c ) {
	$tout = encre_decks();
	$noms = encre_encres();
	$vus  = array();
	foreach ( $tout['decks'] as $d ) {
		$n = 0;
		foreach ( $d['liste'] as $l ) {
			$n += isset( $tout['cartes'][ $l[1] ] ) && $tout['cartes'][ $l[1] ]['nom_en'] === $c['nom_en'] ? $l[0] : 0;
		}
		if ( $n ) {
			$vus[] = array( $n, $d );
		}
	}
	if ( ! $vus ) {
		return '';
	}
	$lignes = array_map( function ( $v ) use ( $noms ) {
		list( $n, $d ) = $v;
		$points = implode( '', array_map( function ( $e ) use ( $noms ) {
			return encre_hexagone( $noms[ $e ][1] );
		}, $d['encres'] ) );
		return '<li><a href="' . esc_url( $d['url'] ) . '"><b>' . esc_html( $d['joueur'] ) . '</b></a><span>' . $points . esc_html( encre_deck_encres( $d['encres'] ) . ', ' . ( $d['place'] ? mb_strtolower( $d['place'] ) . ', ' : '' ) . $d['tournoi'] ) . '</span><i>' . (int) $n . ' ex.</i></li>';
	}, $vus );
	$total = count( $tout['decks'] );
	$html  = '<section class="encre-liens"><h2>Jouée en tournoi</h2><p>Présente dans ' . count( $vus ) . ' des ' . $total . ' <a href="' . esc_url( encre_page_url( 'decks' ) ) . '">decks publiés ici</a>.</p><ul>' . implode( '', array_slice( $lignes, 0, 4 ) ) . '</ul>';
	if ( count( $lignes ) > 4 ) {
		$html .= '<details><summary>Voir les ' . ( count( $lignes ) - 4 ) . ' autres</summary><ul>' . implode( '', array_slice( $lignes, 4 ) ) . '</ul></details>';
	}
	return $html . '</section>';
}

/** Articles publiés qui montrent la carte ou la nomment : nom anglais => identifiants. */
function encre_articles_par_carte() {
	global $wpdb;
	$ou     = "p.post_type = 'post' AND p.post_status = 'publish' AND p.post_password = ''";
	$trace  = $wpdb->get_row( "SELECT COUNT(*) AS n, MAX(p.post_modified) AS m FROM $wpdb->posts p WHERE $ou" );
	$marque = md5( $trace->n . $trace->m . encre_cartes_etat()['index'] . ENCRE_VERSION );
	$garde  = get_transient( 'encre_articles_cartes' );
	if ( is_array( $garde ) && $garde['marque'] === $marque ) {
		return $garde['liens'];
	}
	$simple = function ( $t ) {
		return mb_strtolower( str_replace( array( '’', ' ', '–' ), array( "'", ' ', '-' ), $t ) );
	};
	$textes = array();
	$refs   = array();
	foreach ( $wpdb->get_results( "SELECT p.ID, p.post_title, p.post_content FROM $wpdb->posts p WHERE $ou ORDER BY p.post_date DESC LIMIT 300" ) as $p ) {
		if ( 0 === strpos( (string) get_post_meta( $p->ID, '_encre_cle', true ), 'article-resume-' ) ) {
			continue; // Les résumés citent trop de cartes pour être utiles ici.
		}
		preg_match_all( '/\[encre-montrer cartes="([^"]*)"/', $p->post_content, $m );
		foreach ( preg_split( '/[\s,]+/', implode( ' ', $m[1] ), -1, PREG_SPLIT_NO_EMPTY ) as $r ) {
			$refs[ $r ][ $p->ID ] = true;
		}
		$textes[ $p->ID ] = $simple( html_entity_decode( $p->post_title . ' ' . wp_strip_all_tags( strip_shortcodes( $p->post_content ) ), ENT_QUOTES, 'UTF-8' ) );
	}
	$liens = array();
	foreach ( $wpdb->get_col( 'SELECT donnees FROM ' . encre_cartes_table() ) as $brut ) {
		$c   = json_decode( $brut, true );
		$ids = isset( $refs[ $c['set'] . '-' . $c['numero'] ] ) ? $refs[ $c['set'] . '-' . $c['numero'] ] : array();
		// Un prénom seul ne suffit pas : il faut le nom et la version, ou un titre assez long.
		$nom     = $simple( $c['nom'] );
		$version = $simple( $c['version'] );
		if ( $version ? mb_strlen( $version ) >= 6 : mb_strlen( $nom ) >= 14 ) {
			foreach ( $textes as $id => $t ) {
				if ( false !== strpos( $t, $version ? $version : $nom ) && false !== strpos( $t, $nom ) ) {
					$ids[ $id ] = true;
				}
			}
		}
		if ( $ids ) {
			$liens[ $c['nom_en'] ] = ( isset( $liens[ $c['nom_en'] ] ) ? $liens[ $c['nom_en'] ] : array() ) + $ids;
		}
	}
	set_transient( 'encre_articles_cartes', array( 'marque' => $marque, 'liens' => $liens ), WEEK_IN_SECONDS );
	return $liens;
}

function encre_carte_articles( $c ) {
	$liens = encre_articles_par_carte();
	if ( empty( $liens[ $c['nom_en'] ] ) ) {
		return '';
	}
	$posts = get_posts( array( 'post__in' => array_keys( $liens[ $c['nom_en'] ] ), 'numberposts' => 5, 'post_status' => 'publish' ) );
	return $posts ? '<section class="encre-liens"><h2>Dans les articles</h2><ul>' . implode( '', array_map( function ( $p ) {
		return '<li><a href="' . esc_url( get_permalink( $p ) ) . '"><b>' . esc_html( get_the_title( $p ) ) . '</b></a><span>' . esc_html( encre_dates( substr( $p->post_date, 0, 10 ), substr( $p->post_date, 0, 10 ) ) ) . '</span></li>';
	}, $posts ) ) . '</ul></section>' : '';
}

/** Ce que fait une carte, lu dans son texte français ou anglais. */
function encre_effets( $texte ) {
	$effets = array(
		'fait piocher'               => '/\bpioche[zr]\b|ajoute[rz]?(?:-en une|)? (?:la |à )?.{0,20}votre main|\bdraws? (?:a|\d) cards?/iu',
		'bannit'                     => '/bannissez(?! cet)|(?:et le|et) bannir|\bbanish (?:chosen|all)/iu',
		'inflige des dommages'       => '/(?:infligez|placez)[^.]{0,20}dommage|\b(?:deal|put) \d damage/iu',
		'renvoie en main'            => '/renvoyer? dans la main|return chosen [^.]*hand/iu',
		'ajoute de l’encre'          => '/dans votre réserve d.encre|into your inkwell/iu',
		'réduit les coûts'           => '/coûte \d ⬡ de moins|pay \d \{I\} less/iu',
		'épuise un adversaire'       => '/épuisez(?:-le| tous les)|\bexert (?:chosen|all) opposing/iu',
		'fait défausser l’adversaire' => '/révèle sa main et défausse|reveals their hand and discards/iu',
		'soigne'                     => '/(?:retirez|soignez)[^.]{0,20}dommage|remove up to \d damage/iu',
		'renvoie de la défausse'     => '/(?:carte|personnage)[^.]{0,60}de votre défausse|from your discard/iu',
	);
	foreach ( array( 'Rempart' => 'Bodyguard', 'Insaisissable' => 'Evasive', 'Charge' => 'Rush', 'Soutien' => 'Support', 'Hors d’atteinte' => 'Ward', 'Mélomane' => 'Singer', 'Offensif' => 'Challenger', 'Résistance' => 'Resist' ) as $fr => $en ) {
		// Le mot-clé de la carte elle-même ouvre le texte ou une ligne, suivi d'un chiffre ou de son rappel.
		$effets[ 'a ' . $fr ] = '/(?:^|\n)\s*(?:' . str_replace( '’', '.', $fr ) . '|' . $en . ')\b/u';
	}
	return array_keys( array_filter( $effets, function ( $r ) use ( $texte ) {
		return 1 === preg_match( $r, $texte );
	} ) );
}

/** La même carte dans une édition moins chère, puis des cartes proches à moitié prix ou moins. */
function encre_carte_alternatives( $c ) {
	global $wpdb;
	$prix = null !== $c['prix'] ? $c['prix'] : $c['foil'];
	if ( ! $prix || $prix < 2 ) {
		return '';
	}
	$memes   = array();
	$proches = array();
	$effets  = encre_effets( $c['texte'] );
	foreach ( $wpdb->get_col( $wpdb->prepare( 'SELECT donnees FROM ' . encre_cartes_table() . ' WHERE slug <> %s AND donnees LIKE %s', $c['slug'], '%' . $wpdb->esc_like( '"type":' . wp_json_encode( $c['type'] ) ) . '%' ) ) as $brut ) {
		$x = json_decode( $brut, true );
		$p = null !== $x['prix'] ? $x['prix'] : $x['foil'];
		if ( ! $p ) {
			continue;
		}
		if ( $x['nom_en'] === $c['nom_en'] ) {
			if ( $p <= $prix * .8 ) {
				$memes[] = array( $p, $x );
			}
			continue;
		}
		if ( ! $effets || $p > $prix / 2 || $x['encres'] !== $c['encres'] || abs( $x['cout'] - $c['cout'] ) > 1 || ( 'legal' === $c['core'] && 'legal' !== $x['core'] ) ) {
			continue;
		}
		$communs = array_values( array_intersect( $effets, encre_effets( $x['texte'] ) ) );
		if ( $communs && ( ! isset( $proches[ $x['nom_en'] ] ) || $p < $proches[ $x['nom_en'] ][1] ) ) {
			$note                    = count( $communs ) * 3 - abs( $x['cout'] - $c['cout'] ) - abs( (int) $x['force'] - (int) $c['force'] ) * .3 - abs( (int) $x['volonte'] - (int) $c['volonte'] ) * .3 - abs( (int) $x['lore'] - (int) $c['lore'] ) * .5;
			$proches[ $x['nom_en'] ] = array( $note, $p, $x, $communs );
		}
	}
	$ligne = function ( $x, $p, $texte ) {
		return '<li><a href="' . esc_url( encre_carte_url( $x['slug'] ) ) . '">' . encre_mini( array( 'encres' => $x['encres'], 'image' => $x['image']['small'] ) ) . '<span><b>' . esc_html( $x['nom'] ) . '</b>' . esc_html( $x['version'] ) . '<i>' . esc_html( $texte ) . '</i></span><strong>' . esc_html( encre_prix( $p ) ) . '</strong></a></li>';
	};
	$html = '';
	if ( $memes ) {
		usort( $memes, function ( $a, $b ) {
			return $a[0] <=> $b[0];
		} );
		$html .= '<section class="encre-vedettes encre-alternatives"><h2>La même carte, moins chère</h2><ol>' . $ligne( $memes[0][1], $memes[0][0], encre_nom_set( $memes[0][1]['set'], $memes[0][1]['set_nom'] ) . ', n° ' . $memes[0][1]['numero'] ) . '</ol></section>';
		if ( $memes[0][0] < 2 ) {
			return $html; // L'édition courante est déjà bon marché.
		}
	}
	if ( $proches ) {
		usort( $proches, function ( $a, $b ) {
			return $b[0] <=> $a[0] ?: $a[1] <=> $b[1];
		} );
		$html .= '<section class="encre-vedettes encre-alternatives"><h2>Des cartes proches, moins chères</h2><ol>' . implode( '', array_map( function ( $x ) use ( $ligne ) {
			return $ligne( $x[2], $x[1], 'Coût ' . $x[2]['cout'] . ', ' . implode( ', ', array_slice( $x[3], 0, 2 ) ) );
		}, array_slice( $proches, 0, 3 ) ) ) . '</ol><p class="encre-source">Choisies automatiquement : même encre, même type, coût voisin et au moins un effet en commun. Elles ne remplacent pas toujours la carte dans un deck.</p></section>';
	}
	return $html;
}
