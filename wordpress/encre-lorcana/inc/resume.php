<?php
/**
 * Résumé de la semaine : un brouillon préparé chaque lundi avec les articles,
 * les tournois joués, les prix et les dates à venir. Il n'est jamais publié seul.
 */

defined( 'ABSPATH' ) || exit;

function encre_resume_liste( $titre, $lignes ) {
	if ( ! $lignes ) {
		return '';
	}
	return "<!-- wp:heading -->\n<h2 class=\"wp-block-heading\">" . esc_html( $titre ) . "</h2>\n<!-- /wp:heading -->\n\n<!-- wp:list -->\n<ul class=\"wp-block-list\">"
		. implode( '', array_map( function ( $l ) {
			return '<!-- wp:list-item --><li>' . $l . '</li><!-- /wp:list-item -->';
		}, $lignes ) ) . "</ul>\n<!-- /wp:list -->\n\n";
}

function encre_resume_lien( $url, $texte ) {
	return '<a href="' . esc_url( $url ) . '">' . esc_html( $texte ) . '</a>';
}

/** Contenu du résumé pour les sept jours qui finissent à $fin. */
function encre_resume_contenu( $fin ) {
	$debut  = gmdate( 'Y-m-d', strtotime( $fin . ' -6 days' ) );
	$ensuite = gmdate( 'Y-m-d', strtotime( $fin . ' +14 days' ) );
	$html   = '';
	$carte  = '';

	$posts = array_filter( get_posts( array( 'numberposts' => 30, 'post_status' => 'publish', 'date_query' => array( array( 'after' => $debut, 'before' => $fin, 'inclusive' => true ) ) ) ), function ( $p ) {
		return 0 !== strpos( (string) get_post_meta( $p->ID, '_encre_cle', true ), 'article-resume-' );
	} );
	$html .= encre_resume_liste( 'À lire cette semaine', array_map( function ( $p ) {
		return encre_resume_lien( get_permalink( $p ), html_entity_decode( get_the_title( $p ), ENT_QUOTES, 'UTF-8' ) ) . ( $p->post_excerpt ? '. ' . esc_html( $p->post_excerpt ) : '' );
	}, $posts ) );
	if ( $posts ) {
		$carte = (string) get_post_meta( reset( $posts )->ID, '_encre_couverture', true );
	}

	$joues = array();
	$venir = array();
	foreach ( encre_tournois() as $t ) {
		$grand  = 'boutique' !== $t['type'];
		$nom    = encre_resume_lien( $t['url'], html_entity_decode( $t['titre'], ENT_QUOTES, 'UTF-8' ) );
		$lieu   = implode( ', ', array_filter( array( false === mb_stripos( $t['titre'], $t['ville'] ? $t['ville'] : '-' ) ? $t['ville'] : '', $t['pays'] ) ) );
		$gagne  = $t['vainqueur'] ? ' Vainqueur : ' . $t['vainqueur'] . ( $t['deck'] ? ' (' . $t['deck'] . ')' : '' ) . '.' : '';
		if ( $t['fin'] >= $debut && $t['fin'] <= $fin && ( $grand || $gagne ) ) {
			$joues[] = $nom . ( $lieu ? ', ' . esc_html( $lieu ) : '' ) . '.' . esc_html( $gagne );
		} elseif ( $t['debut'] > $fin && $t['debut'] <= $ensuite && ( $grand || 'France' === $t['pays'] ) ) {
			$venir[] = array( $grand ? 0 : 1, $t['debut'], esc_html( encre_dates( $t['debut'], $t['fin'], false ) ) . ' : ' . $nom . ( $lieu ? ', ' . esc_html( $lieu ) : '' ) );
		}
	}
	$html .= encre_resume_liste( 'Les tournois joués', $joues );

	$s = get_option( 'encre_semaine' );
	// Des prix d'une autre semaine tromperaient le lecteur.
	if ( is_array( $s ) && $s['au'] >= gmdate( 'Y-m-d', strtotime( $fin . ' -2 days' ) ) && $s['au'] <= gmdate( 'Y-m-d', strtotime( $fin . ' +2 days' ) ) ) {
		$prix = array();
		foreach ( array( 'hausses' => 3, 'baisses' => 3 ) as $sens => $n ) {
			foreach ( array_slice( $s['normale'][ $sens ], 0, $n ) as $l ) {
				$c = encre_carte( $l[0] );
				if ( $c ) {
					$prix[] = encre_resume_lien( encre_carte_url( $c['slug'] ), $c['nom'] . ( $c['version'] ? ' - ' . $c['version'] : '' ) ) . esc_html( ' : ' . encre_pourcent( $l[3] ) . ', de ' . encre_prix( $l[1] ) . ' à ' . encre_prix( $l[2] ) );
					$carte  = $carte ? $carte : $c['set'] . '-' . $c['numero'];
				}
			}
		}
		if ( $prix ) {
			$html .= encre_resume_liste( 'Les prix qui bougent', $prix )
				. "<!-- wp:paragraph -->\n<p>" . esc_html( 'Prix tendance Cardmarket, du ' . encre_dates( $s['du'], $s['au'] ) . '. ' ) . encre_resume_lien( encre_page_url( 'prix' ), 'Voir toutes les hausses et les baisses' ) . ".</p>\n<!-- /wp:paragraph -->\n\n";
		}
	}

	// Huit tournois au plus, les grands en priorité, affichés dans l'ordre des dates.
	$dates = array();
	foreach ( encre_roadmap()['dates'] as $e ) {
		if ( $e['debut'] > $fin && $e['debut'] <= $ensuite ) {
			$dates[] = esc_html( encre_dates( $e['debut'], $e['fin'], false ) . ' : ' . $e['titre'] );
		}
	}
	usort( $venir, function ( $a, $b ) {
		return $a[0] <=> $b[0];
	} );
	$venir = array_slice( $venir, 0, 8 );
	usort( $venir, function ( $a, $b ) {
		return strcmp( $a[1], $b[1] );
	} );
	$html .= encre_resume_liste( 'Dans les deux semaines à venir', array_merge( $dates, array_column( $venir, 2 ) ) );
	if ( $dates || $venir ) {
		$html .= "<!-- wp:paragraph -->\n<p>" . encre_resume_lien( encre_page_url( 'tournois' ), 'Voir tous les tournois sur la carte' ) . ".</p>\n<!-- /wp:paragraph -->\n\n";
	}
	return array( 'texte' => $html, 'carte' => $carte, 'debut' => $debut );
}

/** Crée le brouillon. Renvoie son identifiant, 0 s'il existe déjà, null s'il n'y a rien à dire. */
function encre_resume_creer( $fin ) {
	$cle = 'article-resume-' . $fin;
	if ( encre_deja_la( $cle ) ) {
		return 0;
	}
	$r = encre_resume_contenu( $fin );
	if ( ! $r['texte'] ) {
		return null;
	}
	$dates    = encre_dates( $r['debut'], $fin );
	$rubrique = term_exists( 'La semaine', 'category' );
	$rubrique = $rubrique ? $rubrique : wp_insert_term( 'La semaine', 'category' );
	$auteurs  = get_users( array( 'role' => 'administrator', 'number' => 1, 'orderby' => 'ID', 'fields' => 'ID' ) );
	$id       = encre_creer( $cle, array(
		'post_type'     => 'post',
		'post_status'   => 'draft',
		'post_author'   => $auteurs ? (int) $auteurs[0] : 0,
		'post_title'    => 'La semaine Lorcana du ' . $dates,
		'post_name'     => 'semaine-lorcana-' . $fin,
		'post_excerpt'  => 'Les articles, les tournois, les prix qui bougent et les dates à venir.',
		'post_content'  => $r['texte'],
		'post_category' => is_wp_error( $rubrique ) ? array() : array( (int) $rubrique['term_id'] ),
	) );
	if ( $id && $r['carte'] ) {
		update_post_meta( $id, '_encre_couverture', $r['carte'] );
	}
	return (int) $id;
}

/** Après la recherche quotidienne : le dernier dimanche passé, une seule fois, même si le brouillon est supprimé ensuite. */
add_action( 'encre_actus', function () {
	$dimanche = gmdate( 'Y-m-d', strtotime( wp_date( 'Y-m-d' ) . ' -' . (int) wp_date( 'N' ) . ' days' ) );
	if ( get_option( 'encre_resume' ) >= $dimanche ) {
		return;
	}
	encre_resume_creer( $dimanche );
	update_option( 'encre_resume', $dimanche, false );
}, 30 );

function encre_resume_admin() {
	echo '<h2>Résumé de la semaine</h2><p>Chaque lundi, un brouillon rassemble les articles, les tournois, les prix et les dates à venir. Ajoute ton avis, puis publie.</p>';
	encre_bouton_admin( 'resume', 'Préparer celui des sept derniers jours', false );
}

encre_action_admin( 'resume', function () {
	$id = encre_resume_creer( wp_date( 'Y-m-d' ) );
	if ( $id ) {
		return array( 'success', 'Le résumé est prêt dans Articles > Brouillons.' );
	}
	return 0 === $id ? array( 'success', 'Le résumé du jour existe déjà dans tes articles.' ) : array( 'error', 'Rien à résumer sur les sept derniers jours.' );
} );
