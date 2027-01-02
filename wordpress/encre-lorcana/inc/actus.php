<?php
/**
 * Brouillons d'actualité. Une liste d'articles préparés est lue une fois par
 * jour ; chaque nouvel article arrive en brouillon et n'est jamais publié seul.
 */

defined( 'ABSPATH' ) || exit;

const ENCRE_ACTUS = array(
	'https://raw.githubusercontent.com/juju921/lorcana-collection/main/wordpress/actus.json',
	'https://raw.githubusercontent.com/juju921/lorcana-collection/claude/project-thread-nh13ya/wordpress/actus.json',
);

/** Articles proposés, nettoyés. Erreur seulement si aucune adresse ne répond. */
function encre_actus_lire() {
	$lus    = 0;
	$actus  = array();
	$erreur = 'pas de réponse';
	foreach ( apply_filters( 'encre_actus_adresses', ENCRE_ACTUS ) as $url ) {
		$rep = wp_remote_get( $url, array( 'timeout' => 15, 'limit_response_size' => 2 * MB_IN_BYTES ) );
		if ( is_wp_error( $rep ) || 200 !== wp_remote_retrieve_response_code( $rep ) ) {
			$erreur = is_wp_error( $rep ) ? $rep->get_error_message() : 'réponse ' . wp_remote_retrieve_response_code( $rep );
			continue;
		}
		$liste = json_decode( wp_remote_retrieve_body( $rep ), true );
		if ( ! is_array( $liste ) ) {
			$erreur = 'fichier illisible';
			continue;
		}
		$lus++;
		foreach ( $liste as $a ) {
			if ( ! is_array( $a ) || empty( $a['cle'] ) || empty( $a['titre'] ) || empty( $a['texte'] ) || ! is_string( $a['cle'] ) || ! is_string( $a['titre'] ) || ! is_array( $a['texte'] ) ) {
				continue;
			}
			$texte = function ( $cle ) use ( $a ) {
				return isset( $a[ $cle ] ) && is_string( $a[ $cle ] ) ? sanitize_text_field( $a[ $cle ] ) : '';
			};
			$cle           = sanitize_title( $a['cle'] );
			$actus[ $cle ] = array(
				'cle'        => $cle,
				'titre'      => $texte( 'titre' ),
				'chapo'      => $texte( 'chapo' ),
				'rubrique'   => $texte( 'rubrique' ) ? $texte( 'rubrique' ) : 'Chapitres',
				'couverture' => preg_match( '/^\w+-\w+( \d{1,2})?$/', $texte( 'couverture' ) ) ? $texte( 'couverture' ) : '',
				'texte'      => $a['texte'],
				'cartes'     => isset( $a['cartes'] ) && is_array( $a['cartes'] ) ? preg_grep( '/^\w+-\w+$/', array_filter( $a['cartes'], 'is_string' ) ) : array(),
				'apres'      => isset( $a['apres'] ) ? (int) $a['apres'] : 1,
				'legende'    => str_replace( array( '"', '[', ']' ), '', $texte( 'legende' ) ),
			);
		}
	}
	return $lus ? $actus : new WP_Error( 'encre_actus', $erreur );
}

/** Ajoute les nouveaux brouillons. Un brouillon supprimé ne revient pas. */
function encre_actus_importer() {
	$actus = encre_actus_lire();
	if ( is_wp_error( $actus ) ) {
		return $actus;
	}
	$vus     = (array) get_option( 'encre_actus_vues', array() );
	$auteurs = get_users( array( 'role' => 'administrator', 'number' => 1, 'orderby' => 'ID', 'fields' => 'ID' ) );
	$ajoutes = 0;
	foreach ( $actus as $cle => $a ) {
		if ( in_array( $cle, $vus, true ) || encre_deja_la( 'article-' . $cle ) ) {
			continue;
		}
		if ( encre_creer_article( $a, array( 'post_status' => 'draft', 'post_author' => $auteurs ? (int) $auteurs[0] : 0 ) ) ) {
			$vus[] = $cle;
			$ajoutes++;
		}
	}
	update_option( 'encre_actus_vues', $vus, false );
	return $ajoutes;
}

add_action( 'encre_actus', 'encre_actus_importer' );
add_action( 'admin_init', function () {
	if ( get_option( 'encre_pages' ) && ! wp_next_scheduled( 'encre_actus' ) ) {
		wp_schedule_event( time() + 60, 'daily', 'encre_actus' );
	}
} );

function encre_actus_admin() {
	$n = (int) wp_count_posts( 'post' )->draft;
	echo '<h2>Actualités à relire</h2><p>Le site cherche de nouveaux articles une fois par jour. Ils arrivent en brouillon : rien n’est publié sans toi.</p>';
	echo '<p><a href="' . esc_url( admin_url( 'edit.php?post_status=draft&post_type=post' ) ) . '">' . esc_html( $n ? sprintf( '%d brouillon%s à relire', $n, $n > 1 ? 's' : '' ) : 'Aucun brouillon pour l’instant' ) . '</a></p>';
	encre_bouton_admin( 'actus', 'Chercher maintenant', false );
}

encre_action_admin( 'actus', function () {
	$r = encre_actus_importer();
	if ( is_wp_error( $r ) ) {
		return array( 'error', 'Recherche impossible : ' . $r->get_error_message() );
	}
	return array( 'success', $r ? sprintf( '%d nouveau%s à relire.', $r, $r > 1 ? 'x brouillons' : ' brouillon' ) : 'Rien de nouveau pour l’instant.' );
} );
