<?php
/** Page Produits : sommaire, sous-pages et photos des boîtes. */

defined( 'ABSPATH' ) || exit;

function encre_produits() {
	static $liste = null;
	if ( null === $liste ) {
		$liste = json_decode( file_get_contents( ENCRE_DOSSIER . 'data/produits.json' ), true );
	}
	return $liste;
}

/** Photos des displays préparées par l'appli : code du chapitre => adresse. Relues une fois par jour. */
function encre_boites() {
	if ( ! encre_images_actives() ) {
		return array();
	}
	$boites = get_transient( 'encre_boites' );
	if ( is_array( $boites ) ) {
		return $boites;
	}
	$rep    = wp_remote_get( ENCRE_SOURCE . 'displays.json', array( 'timeout' => 6, 'limit_response_size' => MB_IN_BYTES ) );
	$lu     = is_wp_error( $rep ) || 200 !== wp_remote_retrieve_response_code( $rep ) ? null : json_decode( wp_remote_retrieve_body( $rep ), true );
	$boites = array();
	if ( isset( $lu['displays'] ) && is_array( $lu['displays'] ) ) {
		foreach ( $lu['displays'] as $code => $chemin ) {
			if ( is_string( $chemin ) && preg_match( '#^[\w./?=-]+$#', $chemin ) ) {
				$boites[ (string) $code ] = ENCRE_SOURCE . $chemin;
			}
		}
		update_option( 'encre_boites_copie', $boites, false );
	} else {
		$boites = get_option( 'encre_boites_copie', array() );
	}
	set_transient( 'encre_boites', $boites, $lu ? DAY_IN_SECONDS : HOUR_IN_SECONDS );
	return $boites;
}

function encre_boite( $code, $alt = '' ) {
	$boites = encre_boites();
	return '<span class="encre-boite"><b aria-hidden="true">' . esc_html( $code ) . '</b>'
		. ( isset( $boites[ $code ] ) ? '<img src="' . esc_url( $boites[ $code ] ) . '" alt="' . esc_attr( $alt ) . '" loading="lazy" onerror="this.remove()">' : '' ) . '</span>';
}

/** Sommaire : les sous-pages publiées, avec leur titre et leur résumé actuels. */
function encre_bloc_produits() {
	$parent = encre_deja_la( 'page-produits' );
	$pages  = get_option( 'encre_pages', array() );
	$parent = ! empty( $pages['produits'] ) ? (int) $pages['produits'] : $parent;
	$enfants = $parent ? get_pages( array( 'parent' => $parent, 'child_of' => $parent, 'sort_column' => 'menu_order,post_title' ) ) : array();
	$types  = '';
	$chaps  = '';
	foreach ( $enfants as $p ) {
		$set  = (string) get_post_meta( $p->ID, '_encre_set', true );
		$nom  = esc_html( get_the_title( $p ) );
		$lien = esc_url( get_permalink( $p ) );
		$info = esc_html( $p->post_excerpt );
		if ( '' !== $set ) {
			$chaps .= '<li><a href="' . $lien . '">' . encre_boite( $set ) . '<b>' . $nom . '</b><span>' . $info . '</span></a></li>';
		} else {
			$types .= '<li><a href="' . $lien . '"><b>' . $nom . '</b><span>' . $info . '</span></a></li>';
		}
	}
	return '<div class="encre-produits">'
		. ( $types ? '<h2>Par type de produit</h2><ul class="encre-produits-types">' . $types . '</ul>' : '' )
		. ( $chaps ? '<h2>Par chapitre</h2><ul class="encre-produits-chapitres">' . $chaps . '</ul>' : '' ) . '</div>';
}

add_action( 'init', function () {
	// En haut d'une sous-page : retour, résumé et photo de la boîte.
	add_shortcode( 'encre-produit', function () {
		$p = get_post();
		if ( ! $p || 'page' !== $p->post_type ) {
			return '';
		}
		wp_enqueue_style( 'encre' );
		$set    = (string) get_post_meta( $p->ID, '_encre_set', true );
		$boites = '' !== $set ? encre_boites() : array();
		return '<div class="encre-produit"><p class="encre-retour"><a href="' . esc_url( encre_page_url( 'produits' ) ) . '">Tous les produits</a></p>'
			. ( isset( $boites[ $set ] ) ? encre_boite( $set, 'Display ' . get_the_title( $p ) ) : '' )
			. '<p class="encre-produit-resume">' . ( '' !== $set ? '<b>Sortie :</b> ' : '' ) . esc_html( $p->post_excerpt ) . '</p></div>';
	} );
	// En bas d'une page de chapitre : ses cartes les plus chères.
	add_shortcode( 'encre-produit-cartes', function () {
		$set = (string) get_post_meta( (int) get_the_ID(), '_encre_set', true );
		wp_enqueue_style( 'encre' );
		return '' !== $set ? encre_bloc_vedettes( $set ) : '';
	} );
} );

function encre_creer_produits( $parent ) {
	$n = 0;
	if ( ! $parent ) {
		return $n;
	}
	foreach ( encre_produits() as $rang => $p ) {
		if ( encre_deja_la( 'produit-' . $p['cle'] ) ) {
			continue;
		}
		$code = "<!-- wp:shortcode -->\n[%s]\n<!-- /wp:shortcode -->\n\n";
		$set  = isset( $p['set'] ) ? $p['set'] : '';
		$id   = encre_creer( 'produit-' . $p['cle'], array(
			'post_type'    => 'page',
			'post_parent'  => $parent,
			'menu_order'   => $rang + 1,
			'post_title'   => $p['titre'],
			'post_name'    => $p['cle'],
			'post_excerpt' => $p['resume'],
			'post_content' => sprintf( $code, 'encre-produit' ) . encre_paragraphes( $p['texte'] ) . ( $set ? sprintf( $code, 'encre-produit-cartes' ) : '' ),
		) );
		if ( $id ) {
			if ( $set ) {
				update_post_meta( $id, '_encre_set', $set );
			}
			$n++;
		}
	}
	return $n;
}

/* Le résumé des pages est modifiable dans l'éditeur. */
add_action( 'init', function () {
	add_post_type_support( 'page', 'excerpt' );
} );
