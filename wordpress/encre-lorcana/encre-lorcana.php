<?php
/**
 * Plugin Name:       Encre Lorcana
 * Description:       Tournois Lorcana (carte du monde, liste, fiches) et catalogue des cartes avec prix en euros. Extension de fan, non officielle.
 * Version:           2.12.0
 * Requires at least: 6.6
 * Requires PHP:      7.4
 * License:           GPL-2.0-or-later
 * Text Domain:       encre-lorcana
 */

defined( 'ABSPATH' ) || exit;

define( 'ENCRE_VERSION', '2.12.0' );
define( 'ENCRE_FICHIER', __FILE__ );
define( 'ENCRE_DOSSIER', plugin_dir_path( __FILE__ ) );
define( 'ENCRE_URL', plugin_dir_url( __FILE__ ) );

require ENCRE_DOSSIER . 'inc/tournois.php';
require ENCRE_DOSSIER . 'inc/cartes.php';
require ENCRE_DOSSIER . 'inc/blocs.php';
require ENCRE_DOSSIER . 'inc/couvertures.php';
require ENCRE_DOSSIER . 'inc/installation.php';
require ENCRE_DOSSIER . 'inc/produits.php';
require ENCRE_DOSSIER . 'inc/actus.php';
require ENCRE_DOSSIER . 'inc/evenements.php';
require ENCRE_DOSSIER . 'inc/roadmap.php';
require ENCRE_DOSSIER . 'inc/regles.php';
require ENCRE_DOSSIER . 'inc/liens.php';
require ENCRE_DOSSIER . 'inc/resume.php';
require ENCRE_DOSSIER . 'inc/revenus.php';
require ENCRE_DOSSIER . 'inc/decks.php';
require ENCRE_DOSSIER . 'inc/prix.php';
require ENCRE_DOSSIER . 'inc/proposer.php';

register_activation_hook( __FILE__, function () {
	encre_cartes_creer_table();
	encre_tournois_declarer();
	encre_cartes_regles();
	flush_rewrite_rules();
	if ( ! wp_next_scheduled( 'encre_maj_cartes' ) ) {
		wp_schedule_event( time() + HOUR_IN_SECONDS, 'daily', 'encre_maj_cartes' );
	}
	set_transient( 'encre_bienvenue', 1, HOUR_IN_SECONDS );
} );

register_deactivation_hook( __FILE__, function () {
	wp_clear_scheduled_hook( 'encre_maj_cartes' );
	wp_clear_scheduled_hook( 'encre_actus' );
	flush_rewrite_rules();
} );

/** Lien vers le menu de l'extension depuis la liste des extensions. */
add_filter( 'plugin_action_links_' . plugin_basename( __FILE__ ), function ( $liens ) {
	array_unshift( $liens, '<a href="' . esc_url( admin_url( 'admin.php?page=encre-lorcana' ) ) . '">Réglages</a>' );
	return $liens;
} );

/** Pas de script d'émojis : il garde un test dans le navigateur des visiteurs, et le site n'en a pas besoin. */
add_action( 'init', function () {
	remove_action( 'wp_head', 'print_emoji_detection_script', 7 );
} );
