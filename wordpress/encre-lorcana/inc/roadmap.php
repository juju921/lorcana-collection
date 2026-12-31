<?php
/**
 * Roadmap : sorties, grands tournois et événements à venir. Les tournois
 * viennent de la page Tournois ; le reste, de data/roadmap.json, relu en
 * ligne une fois par jour pour suivre les annonces.
 */

defined( 'ABSPATH' ) || exit;

const ENCRE_ROADMAP = array(
	'https://raw.githubusercontent.com/juju921/lorcana-collection/main/wordpress/encre-lorcana/data/roadmap.json',
	'https://raw.githubusercontent.com/juju921/lorcana-collection/claude/project-thread-nh13ya/wordpress/encre-lorcana/data/roadmap.json',
);

/** Garde les seuls champs connus, en texte simple. */
function encre_roadmap_nettoyer( $json ) {
	$date = '/^\d{4}-\d\d-\d\d$/';
	if ( ! is_array( $json ) || empty( $json['maj'] ) || ! is_string( $json['maj'] ) || ! preg_match( $date, $json['maj'] ) ) {
		return null;
	}
	$propre = array( 'maj' => $json['maj'], 'dates' => array(), 'annonces' => array() );
	foreach ( array( 'dates', 'annonces' ) as $liste ) {
		foreach ( isset( $json[ $liste ] ) && is_array( $json[ $liste ] ) ? $json[ $liste ] : array() as $e ) {
			if ( ! is_array( $e ) ) {
				continue;
			}
			$x = array();
			foreach ( array( 'debut', 'fin', 'genre', 'titre', 'nom', 'texte', 'quand', 'produit', 'page', 'logo', 'fond', 'tri', 'source' ) as $cle ) {
				$x[ $cle ] = isset( $e[ $cle ] ) && is_string( $e[ $cle ] ) ? sanitize_text_field( $e[ $cle ] ) : '';
			}
			foreach ( array( 'logo', 'fond' ) as $cle ) {
				$x[ $cle ] = preg_match( '#^\d{4}/\d\d/[\w-]+\.(webp|png|jpg)$#', $x[ $cle ] ) ? $x[ $cle ] : '';
			}
			$x['tri']       = preg_match( $date, $x['tri'] ) ? $x['tri'] : '';
			$x['principal'] = ! empty( $e['principal'] );
			if ( '' === $x['titre'] || ( 'dates' === $liste ? ! preg_match( $date, $x['debut'] ) || ! preg_match( $date, $x['fin'] ) : '' === $x['quand'] ) ) {
				continue;
			}
			$propre[ $liste ][] = $x;
		}
	}
	return $propre;
}

/** La version la plus récente entre celle de l'extension et celle lue en ligne. */
function encre_roadmap() {
	$livree = encre_roadmap_nettoyer( json_decode( file_get_contents( ENCRE_DOSSIER . 'data/roadmap.json' ), true ) );
	$lue    = get_option( 'encre_roadmap' );
	return is_array( $lue ) && ! empty( $lue['maj'] ) && $lue['maj'] > $livree['maj'] ? $lue : $livree;
}

add_action( 'encre_actus', function () {
	foreach ( apply_filters( 'encre_roadmap_adresses', ENCRE_ROADMAP ) as $url ) {
		$json = encre_json_distant( $url );
		$r    = is_wp_error( $json ) ? null : encre_roadmap_nettoyer( $json );
		$lue  = get_option( 'encre_roadmap' );
		if ( $r && ( ! is_array( $lue ) || $r['maj'] > $lue['maj'] ) ) {
			update_option( 'encre_roadmap', $r, false );
		}
	}
}, 30 );

function encre_roadmap_lien( $e ) {
	if ( $e['produit'] ) {
		$pages = get_option( 'encre_pages', array() );
		$p     = empty( $pages['produits'] ) ? null : get_page_by_path( get_page_uri( (int) $pages['produits'] ) . '/' . $e['produit'] );
		return $p && 'publish' === $p->post_status ? get_permalink( $p ) : '';
	}
	return $e['page'] ? encre_page_url( $e['page'] ) : '';
}

/** Logo officiel du chapitre, ou son nom si les images sont coupées. */
function encre_roadmap_logo( $e ) {
	$nom = $e['nom'] ? $e['nom'] : $e['titre'];
	if ( ! $e['logo'] || ! encre_images_actives() ) {
		return '<span class="encre-roadmap-nom">' . esc_html( $nom ) . '</span>';
	}
	// Si le logo ne charge pas, le nom écrit le remplace.
	return '<span class="encre-roadmap-nom encre-photo-suivie">' . esc_html( $nom ) . '</span><span class="encre-photo">' . encre_photo( $e['logo'], $nom, 648 ) . '</span>';
}

/** Frise : les chapitres en haut, avec leur logo ; les grands tournois alternent dessus et dessous. */
function encre_roadmap_frise( $chapitres, $dates, $jour ) {
	$points = array();
	foreach ( $chapitres as $c ) {
		$reste    = $c['debut'] ? (int) round( ( strtotime( $c['debut'] ) - strtotime( $jour ) ) / DAY_IN_SECONDS ) : 0;
		$points[] = array(
			'tri'   => $c['debut'] ? $c['debut'] : ( $c['tri'] ? $c['tri'] : '9999' ),
			'haut'  => true,
			'titre' => encre_roadmap_logo( $c ),
			'genre' => 'Nouveau chapitre',
			'quand' => $c['debut'] ? encre_dates( $c['debut'], $c['debut'] ) : $c['quand'],
			'reste' => $c['debut'] ? ( $reste > 1 ? 'dans ' . $reste . ' jours' : ( 1 === $reste ? 'demain' : 'aujourd’hui' ) ) : '',
		);
	}
	foreach ( $dates as $e ) {
		if ( 'tournoi' !== $e['genre'] ) {
			continue;
		}
		$mots     = preg_match( '/^(Challenge|Championnat) (?:de |d’|du )?(.+?)(?: 20\d\d)?$/u', $e['titre'], $m ) ? $m : array( '', 'Grand tournoi', $e['titre'] );
		$points[] = array(
			'tri'   => $e['debut'],
			'haut'  => false,
			'titre' => '<a href="' . esc_url( $e['url'] ) . '">' . esc_html( $mots[2] ) . '</a>',
			'genre' => $mots[1],
			'quand' => encre_dates( $e['debut'], $e['fin'] ),
			'reste' => '',
		);
	}
	if ( ! $points ) {
		return '';
	}
	usort( $points, function ( $a, $b ) {
		return strcmp( $a['tri'], $b['tri'] );
	} );
	wp_enqueue_script( 'encre-roadmap' );

	// Chaque point occupe deux colonnes ; deux voisins du même côté sont écartés d'une colonne de plus.
	$html    = '';
	$colonne = 1;
	$cote    = null;
	foreach ( $points as $p ) {
		$haut = $p['haut'] || false === $cote;
		if ( null !== $cote ) {
			$colonne += $haut === $cote ? 2 : 1;
		}
		$cote  = $haut;
		$html .= '<li class="' . ( $haut ? 'encre-haut' : 'encre-bas' ) . ( $p['haut'] ? ' encre-chapitre' : '' ) . '" style="grid-column:' . $colonne . ' / span 2"><div>'
			. '<h3>' . $p['titre'] . '</h3><p><b>' . esc_html( $p['genre'] ) . '</b></p><p>' . esc_html( $p['quand'] ) . '</p>'
			. ( $p['reste'] ? '<p class="encre-reste">' . esc_html( $p['reste'] ) . '</p>' : '' ) . '</div></li>';
	}
	return '<section class="encre-frise" aria-label="Frise des prochaines dates"><div class="encre-frise-piste" tabindex="0" role="group" aria-label="Frise à faire défiler"><ol>' . $html . '</ol></div>'
		. '<p class="encre-frise-boutons" hidden><button type="button" data-sens="-1" aria-label="Dates précédentes">‹</button><button type="button" data-sens="1" aria-label="Dates suivantes">›</button></p></section>';
}

function encre_bloc_roadmap() {
	$r      = encre_roadmap();
	$jour   = wp_date( 'Y-m-d' );
	$genres = array( 'sortie' => 'Sortie', 'tournoi' => 'Grand tournoi', 'boutique' => 'En boutique', 'evenement' => 'Événement' );
	$dates  = $r['dates'];
	foreach ( encre_tournois() as $t ) {
		if ( in_array( $t['type'], array( 'challenge', 'championnat' ), true ) ) {
			$dates[] = array( 'debut' => $t['debut'], 'fin' => $t['fin'], 'genre' => 'tournoi', 'titre' => html_entity_decode( $t['titre'], ENT_QUOTES, 'UTF-8' ), 'texte' => encre_lieu( $t ), 'url' => $t['url'], 'source' => '', 'principal' => false );
		}
	}
	$dates = array_filter( $dates, function ( $e ) use ( $jour ) {
		return $e['fin'] >= $jour;
	} );
	usort( $dates, function ( $a, $b ) {
		return strcmp( $a['debut'] . $a['titre'], $b['debut'] . $b['titre'] );
	} );
	$source = function ( $e ) {
		return $e['source'] ? ' <a class="encre-roadmap-source" href="' . esc_url( $e['source'] ) . '" rel="noopener">Source<span class="encre-sr"> : ' . esc_html( $e['titre'] ) . '</span></a>' : '';
	};
	$titre = function ( $e ) {
		$url = isset( $e['url'] ) ? $e['url'] : encre_roadmap_lien( $e );
		return $url ? '<a href="' . esc_url( $url ) . '">' . esc_html( $e['titre'] ) . '</a>' : esc_html( $e['titre'] );
	};

	ob_start();
	echo '<div class="encre-roadmap">';

	// Les chapitres à venir : datés, puis annoncés sans jour précis.
	$chapitres = array();
	foreach ( array_merge( $dates, $r['annonces'] ) as $e ) {
		if ( $e['principal'] ) {
			$chapitres[] = $e + array( 'debut' => '' );
		}
	}
	echo encre_roadmap_frise( $chapitres, $dates, $jour ); // Déjà échappé.

	echo '<div class="encre-roadmap-chapitres">';
	foreach ( $chapitres as $c ) {
		if ( ! $c['fond'] || ! encre_images_actives() ) {
			continue;
		}
		$url = encre_roadmap_lien( $c );
		echo '<section><div class="encre-roadmap-fond">' . encre_photo( $c['fond'], '', 1200 ) . '</div><div class="encre-roadmap-carton">'
			. '<h2>' . encre_roadmap_logo( $c ) . '</h2>'
			. '<p><b>' . esc_html( $c['debut'] ? encre_dates( $c['debut'], $c['debut'] ) : $c['quand'] ) . '</b></p><p>' . esc_html( $c['texte'] ) . '</p>'
			. ( $url ? '<p><a class="encre-bouton" href="' . esc_url( $url ) . '">' . ( $c['debut'] ? 'Voir les produits' : 'En savoir plus' ) . '<span class="encre-sr"> : ' . esc_html( $c['nom'] ) . '</span></a></p>' : '' ) . '</div></section>';
	}
	echo '</div><div class="encre-roadmap-liste">';

	$mois = '';
	foreach ( $dates as $e ) {
		// Un événement déjà commencé reste dans le mois en cours.
		$m = substr( max( $e['debut'], $jour ), 0, 7 );
		if ( $m !== $mois ) {
			echo $mois ? '</ol></section>' : '';
			echo '<section class="encre-roadmap-mois"><h2>' . esc_html( ucfirst( encre_mois( substr( $m, 5, 2 ) ) ) . ' ' . substr( $m, 0, 4 ) ) . '</h2><ol>';
			$mois = $m;
		}
		$genre = isset( $genres[ $e['genre'] ] ) ? $e['genre'] : 'evenement';
		echo '<li class="encre-r-' . esc_attr( $genre ) . '"><p class="encre-roadmap-quand"><b>' . esc_html( encre_dates( $e['debut'], $e['fin'], false ) ) . '</b><span>' . encre_hexagone( 'currentColor' ) . esc_html( $genres[ $genre ] ) . '</span></p>'
			. '<div><h3>' . $titre( $e ) . '</h3><p>' . esc_html( $e['texte'] ) . $source( $e ) . '</p></div></li>';
	}
	echo $mois ? '</ol></section>' : '';

	if ( $r['annonces'] ) {
		echo '<section class="encre-roadmap-mois"><h2>Annoncé, sans date précise</h2><ol>';
		foreach ( $r['annonces'] as $e ) {
			$genre = isset( $genres[ $e['genre'] ] ) ? $e['genre'] : 'evenement';
			echo '<li class="encre-r-' . esc_attr( $genre ) . '"><p class="encre-roadmap-quand"><b>' . esc_html( $e['quand'] ) . '</b><span>' . encre_hexagone( 'currentColor' ) . esc_html( $genres[ $genre ] ) . '</span></p>'
				. '<div><h3>' . $titre( $e ) . '</h3><p>' . esc_html( $e['texte'] ) . $source( $e ) . '</p></div></li>';
		}
		echo '</ol></section>';
	}
	echo '<p class="encre-source">Dates vérifiées le ' . esc_html( encre_dates( $r['maj'], $r['maj'] ) ) . '. Elles peuvent encore changer. Logos et images : © Disney, Ravensburger.</p></div></div>';
	return ob_get_clean();
}
