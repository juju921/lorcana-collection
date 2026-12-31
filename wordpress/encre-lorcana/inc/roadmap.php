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
			foreach ( array( 'debut', 'fin', 'genre', 'titre', 'nom', 'texte', 'quand', 'produit', 'page', 'carte', 'source' ) as $cle ) {
				$x[ $cle ] = isset( $e[ $cle ] ) && is_string( $e[ $cle ] ) ? sanitize_text_field( $e[ $cle ] ) : '';
			}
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

	$sorties = array_values( array_filter( $dates, function ( $e ) {
		return $e['principal'];
	} ) );
	if ( $sorties ) {
		$s     = $sorties[0];
		$reste = (int) round( ( strtotime( $s['debut'] ) - strtotime( $jour ) ) / DAY_IN_SECONDS );
		$v     = encre_images_actives() && $s['carte'] ? encre_couverture( $s['carte'] ) : null;
		$avant = array_values( array_filter( $dates, function ( $e ) use ( $s ) {
			return 'sortie' === $e['genre'] && ! empty( $e['produit'] ) && $e['produit'] === $s['produit'] && $e['debut'] < $s['debut'];
		} ) );
		echo '<section class="encre-roadmap-une">';
		if ( $v ) {
			$image = str_replace( '/digital/normal/', '/digital/large/', $v['carte']['image']['normal'] );
			echo '<figure class="encre-couverture"><div><img src="' . esc_url( $image ) . '" alt="" style="--haut:' . (int) $v['haut'] . '%" onerror="this.closest(\'figure\').remove()"></div></figure>';
		}
		echo '<div><p>Prochaine sortie</p><h2>' . esc_html( $s['nom'] ? $s['nom'] : $s['titre'] ) . '</h2>';
		echo '<p class="encre-roadmap-jour"><b>' . esc_html( encre_dates( $s['debut'], $s['debut'] ) ) . '</b> ' . esc_html( $reste > 1 ? 'dans ' . $reste . ' jours' : ( 1 === $reste ? 'demain' : 'aujourd’hui' ) ) . '</p>';
		echo '<p>' . ( $avant ? esc_html( 'Dès le ' . encre_dates( $avant[0]['debut'], $avant[0]['debut'], false ) . ' en boutique spécialisée. ' ) : '' ) . esc_html( $s['texte'] ) . '</p>';
		$url = encre_roadmap_lien( $s );
		echo $url ? '<p><a class="encre-bouton" href="' . esc_url( $url ) . '">Voir les produits</a></p>' : '';
		echo '</div></section>';
	}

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
	echo '<p class="encre-source">Dates vérifiées le ' . esc_html( encre_dates( $r['maj'], $r['maj'] ) ) . '. Elles peuvent encore changer.</p></div>';
	return ob_get_clean();
}
