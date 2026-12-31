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
	foreach ( array( 'nouveautes' => 'Nouveautés', 'roadmap' => 'Roadmap', 'decks' => 'Decks', 'tournois' => 'Tournois', 'cartes' => 'Cartes', 'prix' => 'Prix', 'produits' => 'Produits', 'debuter' => 'Débuter', 'regles' => 'Règles' ) as $cle => $nom ) {
		$id = isset( $pages[ $cle ] ) ? (int) $pages[ $cle ] : 0;
		if ( $id && 'publish' === get_post_status( $id ) ) {
			$actif   = ( 'nouveautes' === $cle && ( is_home() || is_singular( 'post' ) || is_category() ) )
				|| ( 'nouveautes' !== $cle && is_page( $id ) )
				|| ( 'produits' === $cle && is_page() && wp_get_post_parent_id( get_queried_object_id() ) === $id )
				|| ( 'tournois' === $cle && ( is_singular( 'tournoi' ) || is_page( isset( $pages['proposer-un-tournoi'] ) ? (int) $pages['proposer-un-tournoi'] : -1 ) ) );
			$liens[] = '<li><a href="' . esc_url( get_permalink( $id ) ) . '"' . ( $actif ? ' aria-current="page"' : '' ) . '>' . esc_html( $nom ) . '</a></li>';
		}
	}
	return $liens ? '<nav aria-label="Menu principal"><ul>' . implode( '', $liens ) . '</ul></nav>' : '';
}
add_action( 'init', function () {
	add_shortcode( 'encre-et-or-menu', 'encre_et_or_menu' );
} );

/** Première ligne du bas de page : nom du site, pages utiles, don. Une page absente ou en brouillon n'a pas de lien. */
function encre_et_or_pied() {
	$pages = get_option( 'encre_pages', array() );
	$liens = array();
	foreach ( array( 'debuter' => 'Débuter', 'regles' => 'Règles', 'proposer-un-tournoi' => 'Proposer un tournoi', 'mentions-legales' => 'Mentions légales', 'confidentialite' => 'Confidentialité' ) as $cle => $nom ) {
		$id = isset( $pages[ $cle ] ) ? (int) $pages[ $cle ] : 0;
		if ( $id && 'publish' === get_post_status( $id ) ) {
			$liens[] = '<li><a href="' . esc_url( get_permalink( $id ) ) . '">' . esc_html( $nom ) . '</a></li>';
		}
	}
	if ( get_option( 'encre_kofi' ) ) {
		$liens[] = '<li><a href="' . esc_url( 'https://ko-fi.com/' . get_option( 'encre_kofi' ) ) . '" rel="noopener">Soutenir le site</a></li>';
	}
	return '<div class="eo-pied-ligne"><p><a href="' . esc_url( home_url( '/' ) ) . '"><b>' . esc_html( get_bloginfo( 'name' ) ) . '</b></a> <span>Site de fan non officiel sur Disney Lorcana</span></p>'
		. ( $liens ? '<nav aria-label="Bas de page"><ul>' . implode( '', $liens ) . '</ul></nav>' : '' ) . '</div>';
}
add_action( 'init', function () {
	add_shortcode( 'encre-et-or-pied', 'encre_et_or_pied' );
} );

/** Lien vers toutes les nouveautés, sous les articles de l'accueil. */
add_action( 'init', function () {
	add_shortcode( 'encre-et-or-toutes-nouveautes', function () {
		$id = (int) get_option( 'page_for_posts' );
		return $id ? '<p class="eo-toutes"><a href="' . esc_url( get_permalink( $id ) ) . '">Toutes les nouveautés</a></p>' : '';
	} );
} );

/** Icône d'onglet, tant qu'aucune n'est choisie dans les réglages du site. */
add_action( 'wp_head', function () {
	if ( ! has_site_icon() ) {
		echo '<link rel="icon" type="image/svg+xml" href="' . esc_url( get_theme_file_uri( 'assets/logo.svg' ) ) . '">' . "\n";
	}
} );
