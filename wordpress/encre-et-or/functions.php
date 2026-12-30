<?php
/** Thème Encre et Or. */

defined( 'ABSPATH' ) || exit;

add_action( 'wp_enqueue_scripts', function () {
	wp_enqueue_style( 'encre-et-or', get_stylesheet_uri(), array(), wp_get_theme()->get( 'Version' ) );
} );

add_action( 'after_setup_theme', function () {
	add_editor_style( 'style.css' );
} );

/** Liens du menu : adresses réelles des pages créées par l'extension. */
function encre_et_or_menu() {
	$pages = get_option( 'encre_pages', array() );
	$liens = array();
	foreach ( array( 'nouveautes' => 'Nouveautés', 'tournois' => 'Tournois', 'cartes' => 'Cartes' ) as $cle => $nom ) {
		$id = isset( $pages[ $cle ] ) ? (int) $pages[ $cle ] : 0;
		if ( $id && 'publish' === get_post_status( $id ) ) {
			$actif   = ( 'nouveautes' === $cle && ( is_home() || is_singular( 'post' ) || is_category() ) )
				|| ( 'nouveautes' !== $cle && is_page( $id ) )
				|| ( 'tournois' === $cle && is_singular( 'tournoi' ) );
			$liens[] = '<li><a href="' . esc_url( get_permalink( $id ) ) . '"' . ( $actif ? ' aria-current="page"' : '' ) . '>' . esc_html( $nom ) . '</a></li>';
		}
	}
	return $liens ? '<nav aria-label="Menu principal"><ul>' . implode( '', $liens ) . '</ul></nav>' : '';
}
add_action( 'init', function () {
	add_shortcode( 'encre-et-or-menu', 'encre_et_or_menu' );
} );

/** Lien vers les mentions légales une fois la page publiée. */
add_action( 'init', function () {
	add_shortcode( 'encre-et-or-mentions', function () {
		$pages = get_option( 'encre_pages', array() );
		$id    = isset( $pages['mentions-legales'] ) ? (int) $pages['mentions-legales'] : 0;
		return $id && 'publish' === get_post_status( $id ) ? '<p><a href="' . esc_url( get_permalink( $id ) ) . '">Mentions légales</a></p>' : '';
	} );
} );

/** Bouton vers toutes les nouveautés, sous les articles de l'accueil. */
add_action( 'init', function () {
	add_shortcode( 'encre-et-or-toutes-nouveautes', function () {
		$id = (int) get_option( 'page_for_posts' );
		return $id ? '<p class="eo-toutes"><a href="' . esc_url( get_permalink( $id ) ) . '">Toutes les nouveautés</a></p>' : '';
	} );
} );

/** Un article sans image mise en avant reçoit l'illustration du thème. */
add_filter( 'render_block_core/post-featured-image', function ( $html, $bloc, $instance ) {
	$id = isset( $instance->context['postId'] ) ? (int) $instance->context['postId'] : 0;
	if ( '' !== trim( $html ) || 'post' !== get_post_type( $id ) ) {
		return $html;
	}
	$img = '<img src="' . esc_url( get_theme_file_uri( 'assets/defaut.webp' ) ) . '" width="1600" height="900" alt="" loading="lazy">';
	if ( ! empty( $bloc['attrs']['isLink'] ) ) {
		$img = '<a href="' . esc_url( get_permalink( $id ) ) . '" tabindex="-1" aria-hidden="true">' . $img . '</a>';
	}
	return '<figure class="wp-block-post-featured-image">' . $img . '</figure>';
}, 10, 3 );

/** Icône d'onglet, tant qu'aucune n'est choisie dans les réglages du site. */
add_action( 'wp_head', function () {
	if ( ! has_site_icon() ) {
		echo '<link rel="icon" type="image/svg+xml" href="' . esc_url( get_theme_file_uri( 'assets/logo.svg' ) ) . '">' . "\n";
	}
} );
