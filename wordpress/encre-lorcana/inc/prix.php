<?php
/** Évolution des prix : historique quotidien de l'appli, hausses et baisses de la semaine, courbe des fiches. */

defined( 'ABSPATH' ) || exit;

function encre_historique_chemin( $set ) {
	$dossier = wp_upload_dir();
	return $dossier['basedir'] . '/encre-lorcana/historique-' . sanitize_key( $set ) . '.json';
}

/** Relit l'historique de chaque chapitre, garde 90 relevés et calcule les mouvements sur 7 jours. */
function encre_prix_suivre() {
	global $wpdb;
	$cartes = array();
	$sets   = array();
	foreach ( $wpdb->get_results( 'SELECT slug, carte_id, set_code FROM ' . encre_cartes_table() ) as $l ) {
		$cartes[ $l->carte_id ] = $l->slug;
		if ( ctype_digit( $l->set_code ) ) {
			$sets[ $l->set_code ] = true;
		}
	}
	$releves = array();
	$dernier = '';
	foreach ( array_keys( $sets ) as $set ) {
		$lu = encre_lire_source( 'history/' . $set . '.json', '', true );
		if ( is_wp_error( $lu ) ) {
			continue; // Ce chapitre garde sa courbe de la veille.
		}
		$propre = array();
		foreach ( $lu as $id => $points ) {
			if ( ! isset( $cartes[ $id ] ) || ! is_array( $points ) ) {
				continue;
			}
			foreach ( array_slice( $points, -90 ) as $p ) {
				if ( is_array( $p ) && isset( $p[0], $p[1] ) && is_string( $p[0] ) && preg_match( '/^\d{4}-\d\d-\d\d$/', $p[0] ) && is_numeric( $p[1] ) ) {
					$propre[ $id ][] = array( $p[0], (float) $p[1], isset( $p[2] ) && is_numeric( $p[2] ) ? (float) $p[2] : null );
					$dernier         = max( $dernier, $p[0] );
				}
			}
		}
		if ( $propre && wp_mkdir_p( dirname( encre_historique_chemin( $set ) ) ) ) {
			file_put_contents( encre_historique_chemin( $set ), wp_json_encode( $propre ), LOCK_EX );
		}
		$releves += $propre;
	}
	if ( ! $releves ) {
		return new WP_Error( 'encre_historique', 'L’historique des prix ne répond pas.' );
	}

	$cible = gmdate( 'Y-m-d', strtotime( $dernier . ' -7 days' ) );
	$avant = '';
	foreach ( $releves as $points ) {
		foreach ( $points as $p ) {
			if ( $p[0] <= $cible ) {
				$avant = max( $avant, $p[0] );
			}
		}
	}
	// Sans relevé vers J-7, pas de comparaison honnête sur une semaine.
	if ( ! $avant || $avant < gmdate( 'Y-m-d', strtotime( $dernier . ' -10 days' ) ) ) {
		return new WP_Error( 'encre_historique', 'Pas assez de relevés pour comparer deux semaines.' );
	}
	$semaine = array( 'du' => $avant, 'au' => $dernier );
	foreach ( array( 'normale' => 1, 'foil' => 2 ) as $version => $col ) {
		$bouge = array();
		foreach ( $releves as $id => $points ) {
			$prix = array_column( $points, $col, 0 );
			if ( empty( $prix[ $avant ] ) || empty( $prix[ $dernier ] ) ) {
				continue;
			}
			$a = $prix[ $avant ];
			$b = $prix[ $dernier ];
			// Sous 3 €, quelques centimes suffisent à faire un gros pourcentage.
			if ( max( $a, $b ) >= 3 && abs( $b - $a ) >= 0.5 ) {
				$bouge[] = array( $cartes[ $id ], $a, $b, ( $b - $a ) / $a );
			}
		}
		usort( $bouge, function ( $x, $y ) {
			return $y[3] <=> $x[3];
		} );
		$semaine[ $version ] = array(
			'hausses' => array_slice( array_values( array_filter( $bouge, function ( $x ) {
				return $x[3] > 0;
			} ) ), 0, 15 ),
			'baisses' => array_slice( array_reverse( array_values( array_filter( $bouge, function ( $x ) {
				return $x[3] < 0;
			} ) ) ), 0, 15 ),
		);
	}
	update_option( 'encre_semaine', $semaine, false );
	return $semaine;
}
// Juste après la mise à jour quotidienne des cartes.
add_action( 'encre_maj_cartes', 'encre_prix_suivre', 20 );

function encre_pourcent( $x ) {
	return ( $x > 0 ? '+' : '−' ) . number_format( abs( $x ) * 100, 0, ',', ' ' ) . ' %';
}

function encre_bloc_prix() {
	global $wpdb;
	$s = get_option( 'encre_semaine' );
	if ( ! is_array( $s ) ) {
		return '<p class="encre-vide">Les mouvements de prix arrivent avec la prochaine mise à jour quotidienne.</p>';
	}
	$foil  = isset( $_GET['version'] ) && 'foil' === $_GET['version'];
	$choix = $s[ $foil ? 'foil' : 'normale' ];
	$slugs = array_merge( array_column( $choix['hausses'], 0 ), array_column( $choix['baisses'], 0 ) );
	$cartes = array();
	if ( $slugs ) {
		foreach ( $wpdb->get_col( $wpdb->prepare( 'SELECT donnees FROM ' . encre_cartes_table() . ' WHERE slug IN (' . implode( ',', array_fill( 0, count( $slugs ), '%s' ) ) . ')', $slugs ) ) as $brut ) {
			$c = json_decode( $brut, true );
			$cartes[ $c['slug'] ] = $c;
		}
	}
	$colonne = function ( $titre, $vide, $lignes ) use ( $cartes ) {
		$html = '';
		foreach ( $lignes as $l ) {
			if ( isset( $cartes[ $l[0] ] ) ) {
				$c     = $cartes[ $l[0] ];
				$html .= '<li><a href="' . esc_url( encre_carte_url( $c['slug'] ) ) . '">' . encre_mini( array( 'encres' => $c['encres'], 'image' => $c['image']['small'] ) )
					. '<span><b>' . esc_html( $c['nom'] ) . '</b>' . esc_html( $c['version'] ) . '<i>' . esc_html( encre_nom_set( $c['set'], $c['set_nom'] ) . ', n° ' . $c['numero'] ) . '</i></span>'
					. '<strong>' . esc_html( encre_pourcent( $l[3] ) ) . '<i>' . esc_html( encre_prix( $l[1] ) . ' puis ' . encre_prix( $l[2] ) ) . '</i></strong></a></li>';
			}
		}
		return '<section class="encre-vedettes"><h2>' . esc_html( $titre ) . '</h2>' . ( $html ? '<ol>' . $html . '</ol>' : '<p>' . esc_html( $vide ) . '</p>' ) . '</section>';
	};
	$url = encre_page_url( 'prix' );
	return '<div class="encre-page-prix"><nav class="encre-onglets" aria-label="Version de la carte"><a href="' . esc_url( $url ) . '"' . ( $foil ? '' : ' aria-current="true"' ) . '>Normales</a><a href="' . esc_url( add_query_arg( 'version', 'foil', $url ) ) . '"' . ( $foil ? ' aria-current="true"' : '' ) . '>Brillantes</a></nav>'
		. '<p class="encre-compte">Du ' . esc_html( encre_dates( $s['du'], $s['au'] ) ) . '</p>'
		. '<div class="encre-mouvements">' . $colonne( 'En hausse', 'Aucune hausse nette cette semaine.', $choix['hausses'] ) . $colonne( 'En baisse', 'Aucune baisse nette cette semaine.', $choix['baisses'] ) . '</div>'
		. '<p class="encre-source">Prix tendance Cardmarket, relevés chaque jour. Seules les cartes à 3 € ou plus qui ont bougé d’au moins 50 centimes sont classées. Une carte rare se vend peu : une seule vente peut faire bouger son prix. Clique sur une carte pour voir sa courbe.</p></div>';
}

/** Courbe du prix d'une carte, sur sa fiche. */
function encre_courbe( $c ) {
	$chemin = encre_historique_chemin( $c['set'] );
	if ( ! ctype_digit( $c['set'] ) || ! is_readable( $chemin ) ) {
		return '';
	}
	$tout   = json_decode( file_get_contents( $chemin ), true );
	$points = isset( $tout[ $c['id'] ] ) ? $tout[ $c['id'] ] : array();
	$col    = null !== $c['prix'] ? 1 : 2; // Les cartes sans version normale suivent leur prix brillant.
	$points = array_values( array_filter( $points, function ( $p ) use ( $col ) {
		return ! empty( $p[ $col ] );
	} ) );
	if ( count( $points ) < 5 ) {
		return '';
	}
	$prix  = array_column( $points, $col );
	$min   = min( $prix );
	$max   = max( $prix );
	$debut = strtotime( $points[0][0] );
	$fin   = strtotime( end( $points )[0] );
	$l     = 600;
	$h     = 140;
	$trace = array();
	$zones = '';
	$x     = function ( $date ) use ( $debut, $fin, $l ) {
		return round( 6 + ( strtotime( $date ) - $debut ) / max( 1, $fin - $debut ) * ( $l - 12 ), 1 );
	};
	foreach ( $points as $i => $p ) {
		$y       = round( $max > $min ? 10 + ( $max - $p[ $col ] ) / ( $max - $min ) * ( $h - 20 ) : $h / 2, 1 );
		$trace[] = $x( $p[0] ) . ',' . $y;
		$gauche  = $i ? ( $x( $points[ $i - 1 ][0] ) + $x( $p[0] ) ) / 2 : 0;
		$droite  = isset( $points[ $i + 1 ] ) ? ( $x( $points[ $i + 1 ][0] ) + $x( $p[0] ) ) / 2 : $l;
		$zones  .= '<g><rect x="' . $gauche . '" y="0" width="' . ( $droite - $gauche ) . '" height="' . $h . '"/><circle cx="' . $x( $p[0] ) . '" cy="' . $y . '" r="5"/><title>' . esc_html( encre_dates( $p[0], $p[0] ) . ' : ' . encre_prix( $p[ $col ] ) ) . '</title></g>';
	}
	$premier = $prix[0];
	$dernier = end( $prix );
	$resume  = 'De ' . encre_prix( $premier ) . ' à ' . encre_prix( $dernier ) . ', entre ' . encre_prix( $min ) . ' et ' . encre_prix( $max ) . ' sur la période.';
	return '<section class="encre-courbe"><h2>Évolution du prix' . ( 2 === $col ? ' (brillante)' : '' ) . '</h2><p>' . esc_html( $resume ) . '</p>'
		. '<svg viewBox="0 0 ' . $l . ' ' . $h . '" role="img" aria-label="' . esc_attr( 'Courbe du prix. ' . $resume ) . '"><polyline points="' . esc_attr( implode( ' ', $trace ) ) . '"/>' . $zones . '</svg>'
		. '<p class="encre-courbe-dates"><span>' . esc_html( encre_dates( $points[0][0], $points[0][0] ) ) . '</span><span>' . esc_html( encre_dates( end( $points )[0], end( $points )[0] ) ) . '</span></p></section>';
}
