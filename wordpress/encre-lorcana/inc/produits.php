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

/** Photos officielles d'une page de produit : liste de [ légende, chemin sur le site officiel ]. */
function encre_photos( $page ) {
	if ( ! encre_images_actives() ) {
		return array();
	}
	$cle = get_post_meta( $page, '_encre_cle', true );
	foreach ( encre_produits() as $p ) {
		if ( 'produit-' . $p['cle'] === $cle ) {
			return isset( $p['photos'] ) ? $p['photos'] : array();
		}
	}
	return array();
}

/** Version réduite servie par le site officiel ; l'original prend le relais si elle manque. */
function encre_photo( $chemin, $alt = '', $largeur = 600 ) {
	$source = 'disneylorcana.com/wp-content/uploads/' . $chemin;
	return '<img src="' . esc_url( 'https://i0.wp.com/' . $source . '?w=' . (int) $largeur . '&ssl=1' ) . '" alt="' . esc_attr( $alt ) . '" loading="lazy" data-original="' . esc_url( 'https://' . $source ) . '" onerror="if(this.dataset.original){this.src=this.dataset.original;delete this.dataset.original}else{(this.closest(\'.encre-photo\')||this).remove()}">';
}

function encre_boite( $code, $alt = '', $photo = '' ) {
	$boites = $photo ? array() : encre_boites();
	return '<span class="encre-boite"><b aria-hidden="true">' . esc_html( $code ) . '</b>'
		. ( isset( $boites[ $code ] ) ? '<img src="' . esc_url( $boites[ $code ] ) . '" alt="' . esc_attr( $alt ) . '" loading="lazy" onerror="this.remove()">' : '' )
		. ( $photo ? encre_photo( $photo, $alt, 400 ) : '' ) . '</span>';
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
		$vues = encre_photos( $p->ID );
		$vue  = $vues ? $vues[0][1] : '';
		if ( '' !== $set ) {
			$chaps .= '<li><a href="' . $lien . '">' . encre_boite( $set, '', $vue ) . '<b>' . $nom . '</b><span>' . $info . '</span></a></li>';
		} else {
			$types .= '<li><a href="' . $lien . '">' . ( $vue ? encre_boite( '', '', $vue ) : '' ) . '<b>' . $nom . '</b><span>' . $info . '</span></a></li>';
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
		$vues   = encre_photos( $p->ID );
		$boites = '' !== $set && ! $vues ? encre_boites() : array();
		$photos = '';
		foreach ( $vues as $v ) {
			$photos .= '<li class="encre-photo"><figure><span class="encre-boite">' . encre_photo( $v[1], $v[0] ) . '</span><figcaption>' . esc_html( $v[0] ) . '</figcaption></figure></li>';
		}
		return '<div class="encre-produit"><p class="encre-retour"><a href="' . esc_url( encre_page_url( 'produits' ) ) . '">Tous les produits</a></p>'
			. ( isset( $boites[ $set ] ) ? encre_boite( $set, 'Display ' . get_the_title( $p ) ) : '' )
			. '<p class="encre-produit-resume">' . ( '' !== $set ? '<b>Sortie :</b> ' : '' ) . esc_html( $p->post_excerpt ) . '</p>'
			. ( $photos ? '<ul class="encre-photos">' . $photos . '</ul><p class="encre-source">Photos : Ravensburger. © Disney</p>' : '' ) . '</div>';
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
		$code = "<!-- wp:shortcode -->\n[%s]\n<!-- /wp:shortcode -->\n\n";
		$set  = isset( $p['set'] ) ? $p['set'] : '';
		$texte = sprintf( $code, 'encre-produit' ) . encre_paragraphes( $p['texte'] ) . ( $set ? sprintf( $code, 'encre-produit-cartes' ) : '' );
		$deja  = encre_deja_la( 'produit-' . $p['cle'] );
		if ( $deja ) {
			// Une page que personne n'a modifiée suit les corrections de l'extension.
			$page  = get_post( $deja );
			$somme = get_post_meta( $deja, '_encre_somme', true );
			$neuve = $somme ? md5( $page->post_content ) === $somme : $page->post_date === $page->post_modified;
			if ( $neuve && 'publish' === $page->post_status && trim( $page->post_content ) !== trim( $texte ) ) {
				wp_update_post( wp_slash( array( 'ID' => $deja, 'post_content' => $texte ) ) );
				update_post_meta( $deja, '_encre_somme', md5( get_post( $deja )->post_content ) );
			}
			continue;
		}
		$id   = encre_creer( 'produit-' . $p['cle'], array(
			'post_type'    => 'page',
			'post_parent'  => $parent,
			'menu_order'   => $rang + 1,
			'post_title'   => $p['titre'],
			'post_name'    => $p['cle'],
			'post_excerpt' => $p['resume'],
			'post_content' => $texte,
		) );
		if ( $id ) {
			if ( $set ) {
				update_post_meta( $id, '_encre_set', $set );
			}
			update_post_meta( $id, '_encre_somme', md5( get_post( $id )->post_content ) );
			$n++;
		}
	}
	return $n;
}

/* Le résumé des pages est modifiable dans l'éditeur. */
add_action( 'init', function () {
	add_post_type_support( 'page', 'excerpt' );
} );
