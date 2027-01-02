<?php
/**
 * Agenda des tournois, mis à jour une fois par jour : la liste vérifiée du
 * projet, puis TopDeck.gg si une clé d'accès gratuite est renseignée.
 */

defined( 'ABSPATH' ) || exit;

const ENCRE_AGENDA = array(
	'https://raw.githubusercontent.com/juju921/lorcana-collection/main/wordpress/encre-lorcana/data/tournois.json',
	'https://raw.githubusercontent.com/juju921/lorcana-collection/claude/project-thread-nh13ya/wordpress/encre-lorcana/data/tournois.json',
);
const ENCRE_TOPDECK = 'https://topdeck.gg/api/v2/tournaments';

/** Tournois déjà créés, corbeille comprise : clé => identifiant. */
function encre_tournois_connus() {
	global $wpdb;
	$connus = array();
	foreach ( $wpdb->get_results( "SELECT post_id, meta_value FROM $wpdb->postmeta WHERE meta_key = '_encre_cle' AND meta_value LIKE 'tournoi-%'" ) as $l ) {
		$connus[ $l->meta_value ] = (int) $l->post_id;
	}
	return $connus;
}

/** Ajoute les tournois absents. Un tournoi supprimé ne revient pas. */
function encre_tournois_ajouter( $liste ) {
	$connus  = encre_tournois_connus();
	$ajoutes = 0;
	foreach ( $liste as $t ) {
		$cle = 'tournoi-' . $t['cle'];
		if ( isset( $connus[ $cle ] ) ) {
			continue;
		}
		$id = encre_creer( $cle, array( 'post_type' => 'tournoi', 'post_title' => $t['titre'], 'post_name' => $t['cle'], 'post_content' => empty( $t['texte'] ) ? '' : encre_paragraphes( $t['texte'] ) ) );
		if ( $id ) {
			encre_enregistrer_tournoi( $id, $t );
			$connus[ $cle ] = $id;
			$ajoutes++;
		}
	}
	return $ajoutes;
}

function encre_json_distant( $url, $reglages = array() ) {
	$rep = wp_remote_get( $url, $reglages + array( 'timeout' => 20, 'limit_response_size' => 4 * MB_IN_BYTES ) );
	if ( is_wp_error( $rep ) ) {
		return $rep;
	}
	$code = wp_remote_retrieve_response_code( $rep );
	if ( 200 !== $code ) {
		return new WP_Error( 'encre_' . $code, in_array( $code, array( 401, 403 ), true ) ? 'la clé est refusée' : 'réponse ' . $code );
	}
	$json = json_decode( wp_remote_retrieve_body( $rep ), true );
	return is_array( $json ) ? $json : new WP_Error( 'encre_json', 'réponse illisible' );
}

/** Liste du projet : nombre de tournois ajoutés. */
function encre_agenda_projet() {
	$lus     = 0;
	$ajoutes = 0;
	$erreur  = null;
	foreach ( apply_filters( 'encre_agenda_adresses', ENCRE_AGENDA ) as $url ) {
		$json = encre_json_distant( $url );
		if ( is_wp_error( $json ) ) {
			$erreur = $json;
			continue;
		}
		$lus++;
		$propres = array();
		foreach ( $json as $t ) {
			if ( ! is_array( $t ) || empty( $t['cle'] ) || empty( $t['titre'] ) || empty( $t['debut'] ) || ! is_string( $t['cle'] ) || ! is_string( $t['titre'] ) ) {
				continue;
			}
			$t['cle']   = sanitize_title( $t['cle'] );
			$t['titre'] = encre_sans_codes( sanitize_text_field( $t['titre'] ) );
			$t['texte'] = ''; // Le texte long vient seulement de l'extension installée.
			$propres[]  = $t;
		}
		$ajoutes += encre_tournois_ajouter( $propres );
	}
	return $lus ? $ajoutes : $erreur;
}

/* ---------- TopDeck.gg ---------- */

function encre_pays_francais( $pays ) {
	$noms = array(
		'Germany' => 'Allemagne', 'Belgium' => 'Belgique', 'Switzerland' => 'Suisse', 'Italy' => 'Italie', 'Spain' => 'Espagne', 'Netherlands' => 'Pays-Bas', 'The Netherlands' => 'Pays-Bas',
		'United Kingdom' => 'Royaume-Uni', 'UK' => 'Royaume-Uni', 'Ireland' => 'Irlande', 'Austria' => 'Autriche', 'Poland' => 'Pologne', 'Denmark' => 'Danemark', 'Sweden' => 'Suède',
		'Norway' => 'Norvège', 'Finland' => 'Finlande', 'Czechia' => 'Tchéquie', 'Czech Republic' => 'Tchéquie', 'Hungary' => 'Hongrie', 'United States' => 'États-Unis',
		'United States of America' => 'États-Unis', 'USA' => 'États-Unis', 'US' => 'États-Unis', 'Mexico' => 'Mexique', 'Brazil' => 'Brésil', 'Australia' => 'Australie',
		'New Zealand' => 'Nouvelle-Zélande', 'Japan' => 'Japon', 'China' => 'Chine', 'Taiwan' => 'Taïwan', 'Singapore' => 'Singapour', 'Thailand' => 'Thaïlande',
	);
	return isset( $noms[ $pays ] ) ? $noms[ $pays ] : $pays;
}

/** Un tournoi TopDeck au format du site, ou null s'il ne peut pas aller sur la carte. */
function encre_topdeck_tournoi( $t ) {
	if ( ! is_array( $t ) || empty( $t['tid'] ) || empty( $t['name'] ) || empty( $t['startDate'] ) || empty( $t['location'] ) || ! is_array( $t['location'] )
		|| ! is_string( $t['tid'] ) || ! preg_match( '/^[\w-]{1,120}$/', $t['tid'] ) || ! is_string( $t['name'] ) || ! is_numeric( $t['startDate'] ) ) {
		return null;
	}
	$l     = $t['location'];
	$texte = function ( $cle ) use ( $l ) {
		return isset( $l[ $cle ] ) && is_string( $l[ $cle ] ) ? encre_sans_codes( sanitize_text_field( $l[ $cle ] ) ) : '';
	};
	if ( ! isset( $l['lat'], $l['lng'] ) || ! is_numeric( $l['lat'] ) || ! is_numeric( $l['lng'] ) || ( ! (float) $l['lat'] && ! (float) $l['lng'] ) ) {
		return null;
	}
	$pays = encre_pays_francais( $texte( 'country' ) );
	$ici  = in_array( $pays, array( 'France', 'Belgique', 'Suisse', 'Luxembourg', 'Allemagne', 'Italie', 'Espagne', 'Pays-Bas', 'Autriche' ), true );
	// Ailleurs, le fuseau du lieu est inconnu : la longitude suffit pour le jour, pas pour l'heure.
	$zone  = $ici ? new DateTimeZone( 'Europe/Paris' ) : new DateTimeZone( sprintf( '%+03d:00', (int) round( $l['lng'] / 15 ) ) );
	$debut = ( new DateTime( '@' . (int) $t['startDate'] ) )->setTimezone( $zone );
	$url   = 'https://topdeck.gg/event/' . $t['tid'];
	return array(
		'cle'      => 'topdeck-' . sanitize_title( $t['tid'] ) . '-' . substr( md5( $t['tid'] ), 0, 6 ),
		'titre'    => encre_sans_codes( sanitize_text_field( $t['name'] ) ),
		'type'     => 'boutique',
		'debut'    => $debut->format( 'Y-m-d' ),
		'fin'      => $debut->format( 'Y-m-d' ),
		'heure'    => $ici ? $debut->format( 'H:i' ) : '',
		'lieu'     => $texte( 'name' ),
		'ville'    => $texte( 'city' ),
		'pays'     => $pays,
		'lat'      => $l['lat'],
		'lng'      => $l['lng'],
		'format'   => isset( $t['format'] ) && is_string( $t['format'] ) ? $t['format'] : '',
		'capacite' => ! empty( $t['capacity'] ) && is_numeric( $t['capacity'] ) ? (string) (int) $t['capacity'] : '',
		'lien'     => $url,
		'source'   => $url,
	);
}

/** Même jour et même endroit, à un kilomètre près. */
function encre_meme_tournoi( $a, $b ) {
	return $a['debut'] === $b['debut'] && '' !== $b['lat'] && '' !== $b['lng']
		&& abs( $a['lat'] - $b['lat'] ) < 0.01 && abs( $a['lng'] - $b['lng'] ) < 0.015;
}

/** Met à jour les tournois TopDeck : ajoute, corrige, retire ceux qui ont disparu. */
function encre_agenda_topdeck() {
	$cle = (string) get_option( 'encre_topdeck', '' );
	if ( '' === $cle ) {
		return 0;
	}
	$recus = array();
	$lus   = 0;
	$total = 0;
	for ( $page = 1; $page <= 10; $page++ ) {
		$json = encre_json_distant(
			add_query_arg( array( 'game' => 'Lorcana', 'online' => 'false', 'collapseSeries' => 'true', 'end' => time() + 180 * DAY_IN_SECONDS, 'perPage' => 50, 'page' => $page ), ENCRE_TOPDECK ),
			array( 'headers' => array( 'Authorization' => $cle ) )
		);
		if ( is_wp_error( $json ) ) {
			return $json;
		}
		$lot   = isset( $json['tournaments'] ) && is_array( $json['tournaments'] ) ? $json['tournaments'] : array();
		$total = isset( $json['found'] ) ? (int) $json['found'] : 0;
		$lus  += count( $lot );
		foreach ( array_filter( array_map( 'encre_topdeck_tournoi', $lot ) ) as $t ) {
			$recus[ $t['cle'] ] = $t;
		}
		if ( ! $lot || $lus >= $total ) {
			break;
		}
	}

	$connus = encre_tournois_connus();
	$autres = array();
	foreach ( $connus as $c => $id ) {
		if ( 0 !== strpos( $c, 'tournoi-topdeck-' ) && 'publish' === get_post_status( $id ) ) {
			$autres[] = encre_tournoi( $id );
		}
	}
	$nouveaux = array();
	foreach ( $recus as $c => $t ) {
		$id = isset( $connus[ 'tournoi-' . $c ] ) ? $connus[ 'tournoi-' . $c ] : 0;
		if ( $id ) {
			if ( 'publish' === get_post_status( $id ) ) {
				encre_enregistrer_tournoi( $id, array_intersect_key( $t, array_flip( array( 'debut', 'fin', 'heure', 'capacite' ) ) ) );
			}
			continue;
		}
		foreach ( $autres as $a ) {
			if ( encre_meme_tournoi( $t, $a ) ) {
				continue 2;
			}
		}
		$nouveaux[] = $t;
	}
	$ajoutes = encre_tournois_ajouter( $nouveaux );

	// Retire les tournois annulés (seulement si toute la liste a été lue) et les anciens.
	$demain = wp_date( 'Y-m-d', time() + 2 * DAY_IN_SECONDS );
	$vieux  = wp_date( 'Y-m-d', time() - 30 * DAY_IN_SECONDS );
	foreach ( $connus as $c => $id ) {
		if ( 0 !== strpos( $c, 'tournoi-topdeck-' ) || 'publish' !== get_post_status( $id ) ) {
			continue;
		}
		$debut  = (string) get_post_meta( $id, '_encre_debut', true );
		$annule = $total > 0 && $lus >= $total && $debut > $demain && ! isset( $recus[ substr( $c, 8 ) ] );
		if ( $annule || $debut < $vieux ) {
			wp_trash_post( $id );
		}
	}
	return $ajoutes;
}

function encre_agenda_maj() {
	$projet  = encre_agenda_projet();
	$topdeck = encre_agenda_topdeck();
	$erreurs = array();
	if ( is_wp_error( $projet ) ) {
		$erreurs[] = 'liste du projet, ' . $projet->get_error_message();
	}
	if ( is_wp_error( $topdeck ) ) {
		$erreurs[] = 'TopDeck.gg, ' . $topdeck->get_error_message();
	}
	$etat = array( 'le' => time(), 'erreur' => implode( ' ; ', $erreurs ) );
	update_option( 'encre_agenda', $etat, false );
	return $etat + array( 'ajoutes' => ( is_wp_error( $projet ) ? 0 : $projet ) + ( is_wp_error( $topdeck ) ? 0 : $topdeck ) );
}
add_action( 'encre_actus', 'encre_agenda_maj', 20 );

/** Mention demandée par TopDeck.gg, affichée dès qu'un de ses tournois est à l'écran. */
function encre_credit_agenda( $tournois ) {
	foreach ( $tournois as $t ) {
		if ( 0 === strpos( $t['source'], 'https://topdeck.gg/' ) ) {
			return '<p class="encre-source">Une partie des tournois est fournie par <a href="https://topdeck.gg" rel="noopener">TopDeck.gg</a>.</p>';
		}
	}
	return '';
}

function encre_agenda_admin() {
	$etat = (array) get_option( 'encre_agenda', array() );
	$cle  = '' !== (string) get_option( 'encre_topdeck', '' );
	echo '<h2>Tournois</h2><p>Le site ajoute les nouveaux tournois une fois par jour.' . ( ! empty( $etat['le'] ) ? ' Dernière vérification le ' . esc_html( wp_date( 'd/m/Y à H:i', $etat['le'] ) ) . '.' : '' ) . '</p>';
	if ( ! empty( $etat['erreur'] ) ) {
		echo '<div class="notice notice-warning inline"><p>Problème : ' . esc_html( $etat['erreur'] ) . '</p></div>';
	}
	encre_bouton_admin( 'agenda', 'Chercher des tournois maintenant', false );
	echo '<form method="post" action="' . esc_url( admin_url( 'admin-post.php' ) ) . '"><input type="hidden" name="action" value="encre_topdeck">';
	wp_nonce_field( 'encre_topdeck' );
	echo '<p><label for="encre-topdeck"><b>Clé TopDeck.gg</b> (facultatif)</label><br><input type="password" id="encre-topdeck" name="topdeck" class="regular-text" autocomplete="off" placeholder="' . ( $cle ? 'Clé enregistrée' : '' ) . '"></p>';
	echo '<p class="description">Elle ajoute les tournois Lorcana publiés sur TopDeck.gg, partout dans le monde. La clé est gratuite, à créer sur <a href="https://topdeck.gg/developers">topdeck.gg/developers</a>. ' . ( $cle ? 'Enregistre un champ vide pour la retirer.' : '' ) . '</p>';
	submit_button( 'Enregistrer la clé', 'secondary', 'submit', false );
	echo '</form>';
}

function encre_agenda_message() {
	$r = encre_agenda_maj();
	if ( $r['erreur'] ) {
		return array( 'error', sprintf( 'Tournois ajoutés : %d. Problème : %s.', $r['ajoutes'], $r['erreur'] ) );
	}
	return array( 'success', $r['ajoutes'] ? 'Tournois ajoutés : ' . $r['ajoutes'] . '.' : 'Aucun nouveau tournoi pour l’instant.' );
}
encre_action_admin( 'agenda', 'encre_agenda_message' );
encre_action_admin( 'topdeck', function () {
	$cle = isset( $_POST['topdeck'] ) ? preg_replace( '/[^\x21-\x7e]/', '', (string) wp_unslash( $_POST['topdeck'] ) ) : '';
	update_option( 'encre_topdeck', $cle, false );
	return '' === $cle ? array( 'success', 'Clé retirée.' ) : encre_agenda_message();
} );
