<?php
/**
 * Formulaire public « Propose ton tournoi ».
 * Chaque envoi crée un tournoi en attente : rien n'est publié sans validation.
 */

defined( 'ABSPATH' ) || exit;

function encre_jeton( $temps ) {
	return $temps . '-' . substr( wp_hash( 'encre-proposer-' . $temps ), 0, 20 );
}

/** WordPress exécute les [codes courts] présents dans une page : ceux d'un visiteur doivent rester du texte. */
function encre_sans_codes( $texte ) {
	return str_replace( array( '[', ']' ), array( '(', ')' ), $texte );
}

/** Champs publics : clé => [libellé, type, obligatoire, longueur, aide]. */
function encre_champs_proposition() {
	return array(
		'titre'    => array( 'Nom du tournoi', 'text', true, 120, '' ),
		'debut'    => array( 'Date', 'date', true, 10, '' ),
		'heure'    => array( 'Heure de début', 'time', false, 5, '' ),
		'lieu'     => array( 'Boutique ou salle', 'text', true, 120, '' ),
		'adresse'  => array( 'Adresse', 'text', false, 160, 'Numéro, rue et code postal' ),
		'ville'    => array( 'Ville', 'text', true, 80, '' ),
		'pays'     => array( 'Pays', 'text', true, 60, '' ),
		'format'   => array( 'Format de jeu', 'text', false, 80, 'Exemple : Core, Infinity, paquet scellé' ),
		'capacite' => array( 'Nombre de places', 'text', false, 40, '' ),
		'prix'     => array( 'Prix d’entrée', 'text', false, 60, '' ),
		'lien'     => array( 'Page d’inscription', 'url', false, 300, 'Adresse complète, avec https://' ),
	);
}

/** Traite l'envoi avant l'affichage de la page. Rend la liste des erreurs. */
function encre_proposer_recevoir() {
	$recu = isset( $_POST['encre_p'] ) && is_array( $_POST['encre_p'] ) ? wp_unslash( $_POST['encre_p'] ) : array();
	$lire = function ( $cle, $max ) use ( $recu ) {
		return isset( $recu[ $cle ] ) && is_string( $recu[ $cle ] ) ? mb_substr( trim( encre_sans_codes( sanitize_text_field( $recu[ $cle ] ) ) ), 0, $max ) : '';
	};
	// Champ invisible : seuls les robots le remplissent. On répond comme si tout allait bien.
	if ( '' !== $lire( 'site', 50 ) ) {
		return array();
	}
	$jeton = isset( $_POST['encre_jeton'] ) && is_string( $_POST['encre_jeton'] ) ? $_POST['encre_jeton'] : '';
	$temps = (int) $jeton;
	if ( ! hash_equals( encre_jeton( $temps ), $jeton ) || time() - $temps < 4 || time() - $temps > 30 * DAY_IN_SECONDS ) {
		return array( 'L’envoi n’a pas été accepté. Attends quelques secondes et renvoie le formulaire.' );
	}
	$erreurs = array();
	$valeurs = array( 'type' => 'boutique' );
	foreach ( encre_champs_proposition() as $cle => $c ) {
		$v = $lire( $cle, $c[3] );
		if ( $c[2] && '' === $v ) {
			$erreurs[] = 'Remplis le champ « ' . $c[0] . ' ».';
		}
		$valeurs[ $cle ] = $v;
	}
	$jour = encre_nettoyer_champ( 'debut', $valeurs['debut'] );
	if ( $valeurs['debut'] && ( ! $jour || $jour < wp_date( 'Y-m-d' ) || $jour > wp_date( 'Y-m-d', time() + 550 * DAY_IN_SECONDS ) ) ) {
		$erreurs[] = 'La date doit être à venir, dans les 18 prochains mois.';
	}
	if ( $valeurs['lien'] && ! preg_match( '#^https?://[^\s/]+\.[^\s/]+#i', $valeurs['lien'] ) ) {
		$erreurs[] = 'L’adresse de la page d’inscription doit commencer par https://.';
	}
	$contact = isset( $recu['contact'] ) && is_string( $recu['contact'] ) ? trim( $recu['contact'] ) : '';
	if ( '' !== $contact && ! is_email( $contact ) ) {
		$erreurs[] = 'L’adresse e-mail n’est pas valable. Tu peux aussi la laisser vide.';
	}
	if ( $erreurs ) {
		return $erreurs;
	}

	// Cinq envois par heure et par connexion ; l'adresse IP n'est gardée que sous forme d'empreinte, une heure.
	$cle = 'encre_envois_' . substr( wp_hash( isset( $_SERVER['REMOTE_ADDR'] ) ? (string) $_SERVER['REMOTE_ADDR'] : '' ), 0, 16 );
	$n   = (int) get_transient( $cle );
	$attente = wp_count_posts( 'tournoi' );
	if ( $n >= 5 || $attente->pending >= 60 ) {
		return array( 'Trop de tournois ont été proposés pour l’instant. Réessaie plus tard.' );
	}
	set_transient( $cle, $n + 1, HOUR_IN_SECONDS );

	$infos = isset( $recu['infos'] ) && is_string( $recu['infos'] ) ? mb_substr( encre_sans_codes( sanitize_textarea_field( $recu['infos'] ) ), 0, 1000 ) : '';
	$id    = wp_insert_post( wp_slash( array(
		'post_type'      => 'tournoi',
		'post_status'    => 'pending',
		'post_title'     => $valeurs['titre'],
		'post_content'   => $infos ? encre_paragraphes( array_map( 'esc_html', preg_split( '/\R+/', $infos, -1, PREG_SPLIT_NO_EMPTY ) ) ) : '',
		'comment_status' => 'closed',
		'ping_status'    => 'closed',
	) ), true );
	if ( is_wp_error( $id ) ) {
		return array( 'Le tournoi n’a pas pu être enregistré. Réessaie dans un moment.' );
	}
	encre_enregistrer_tournoi( $id, $valeurs );
	update_post_meta( $id, '_encre_propose', 1 );
	if ( $contact ) {
		update_post_meta( $id, '_encre_contact', sanitize_email( $contact ) );
	}
	wp_mail(
		get_option( 'admin_email' ),
		'Un tournoi à valider : ' . $valeurs['titre'],
		$valeurs['titre'] . "\n" . encre_dates( $jour, $jour ) . ', ' . $valeurs['ville'] . "\n\nÀ relire avant publication :\n" . admin_url( 'post.php?post=' . $id . '&action=edit' )
	);
	return array();
}

add_action( 'template_redirect', function () {
	$pages = get_option( 'encre_pages', array() );
	if ( 'POST' !== $_SERVER['REQUEST_METHOD'] || ! isset( $_POST['encre_p'] ) || empty( $pages['proposer-un-tournoi'] ) || ! is_page( (int) $pages['proposer-un-tournoi'] ) ) {
		return;
	}
	nocache_headers();
	$erreurs = encre_proposer_recevoir();
	if ( ! $erreurs ) {
		wp_safe_redirect( add_query_arg( 'envoi', 'ok', get_permalink( (int) $pages['proposer-un-tournoi'] ) ), 303 );
		exit;
	}
	$GLOBALS['encre_erreurs'] = $erreurs;
} );

function encre_bloc_proposer() {
	if ( isset( $_GET['envoi'] ) && 'ok' === $_GET['envoi'] && empty( $GLOBALS['encre_erreurs'] ) ) {
		return '<div class="encre-proposer"><p class="encre-avis" role="status"><b>Merci, ton tournoi est bien arrivé.</b> Il sera relu, puis il apparaîtra sur la carte.</p><p><a href="' . esc_url( encre_page_url( 'tournois' ) ) . '">Voir les tournois</a></p></div>';
	}
	$erreurs = isset( $GLOBALS['encre_erreurs'] ) ? $GLOBALS['encre_erreurs'] : array();
	$recu    = $erreurs && isset( $_POST['encre_p'] ) ? wp_unslash( (array) $_POST['encre_p'] ) : array( 'pays' => 'France' );
	$valeur  = function ( $cle ) use ( $recu ) {
		return isset( $recu[ $cle ] ) && is_string( $recu[ $cle ] ) ? encre_sans_codes( $recu[ $cle ] ) : '';
	};
	ob_start();
	?>
	<form class="encre-proposer" method="post" action="<?php echo esc_url( encre_page_url( 'proposer-un-tournoi' ) ); ?>">
		<?php if ( $erreurs ) : ?>
			<div class="encre-avis encre-avis--erreur" role="alert"><ul><?php foreach ( $erreurs as $e ) { echo '<li>' . esc_html( $e ) . '</li>'; } ?></ul></div>
		<?php endif; ?>
		<div class="encre-proposer-champs">
			<?php foreach ( encre_champs_proposition() as $cle => $c ) : ?>
				<p><label for="encre-p-<?php echo esc_attr( $cle ); ?>"><?php echo esc_html( $c[0] . ( $c[2] ? '' : ' (facultatif)' ) ); ?></label>
				<input type="<?php echo esc_attr( $c[1] ); ?>" id="encre-p-<?php echo esc_attr( $cle ); ?>" name="encre_p[<?php echo esc_attr( $cle ); ?>]" value="<?php echo esc_attr( $valeur( $cle ) ); ?>" maxlength="<?php echo (int) $c[3]; ?>"<?php echo ( $c[2] ? ' required' : '' ) . ( 'debut' === $cle ? ' min="' . esc_attr( wp_date( 'Y-m-d' ) ) . '"' : '' ) . ( $c[4] ? ' aria-describedby="encre-a-' . esc_attr( $cle ) . '"' : '' ); ?>>
				<?php if ( $c[4] ) : ?><small id="encre-a-<?php echo esc_attr( $cle ); ?>"><?php echo esc_html( $c[4] ); ?></small><?php endif; ?></p>
			<?php endforeach; ?>
		</div>
		<p><label for="encre-p-infos">Infos utiles (facultatif)</label><textarea id="encre-p-infos" name="encre_p[infos]" rows="4" maxlength="1000"><?php echo esc_textarea( $valeur( 'infos' ) ); ?></textarea></p>
		<p><label for="encre-p-contact">Ton e-mail (facultatif)</label><input type="email" id="encre-p-contact" name="encre_p[contact]" value="<?php echo esc_attr( $valeur( 'contact' ) ); ?>" autocomplete="email" aria-describedby="encre-a-contact"><small id="encre-a-contact">Il sert seulement si une info manque. Il n’est jamais publié, et il est effacé dès que le tournoi est accepté ou refusé, au plus tard après 90 jours.</small></p>
		<p class="encre-sr" aria-hidden="true"><label>Ne remplis pas ce champ <input type="text" name="encre_p[site]" tabindex="-1" autocomplete="off"></label></p>
		<input type="hidden" name="encre_jeton" value="<?php echo esc_attr( encre_jeton( time() ) ); ?>">
		<?php
		$pages = get_option( 'encre_pages', array() );
		if ( ! empty( $pages['confidentialite'] ) && 'publish' === get_post_status( $pages['confidentialite'] ) ) :
			?>
			<p class="encre-source"><a href="<?php echo esc_url( get_permalink( $pages['confidentialite'] ) ); ?>">Ce que devient ton e-mail et comment le faire effacer</a></p>
		<?php endif; ?>
		<p><button class="encre-bouton">Proposer le tournoi</button></p>
	</form>
	<?php
	return ob_get_clean();
}

/* ---------- Relecture ---------- */

function encre_effacer_contact( $id ) {
	delete_post_meta( $id, '_encre_contact' );
}

add_action( 'transition_post_status', function ( $nouveau, $ancien, $post ) {
	if ( 'tournoi' === $post->post_type && 'pending' === $ancien && in_array( $nouveau, array( 'publish', 'future', 'private', 'trash' ), true ) ) {
		encre_effacer_contact( $post->ID );
	}
}, 10, 3 );

add_action( 'encre_maj_cartes', function () {
	foreach ( get_posts( array(
		'post_type'   => 'tournoi',
		'post_status' => array( 'publish', 'draft', 'pending', 'private', 'future', 'trash' ),
		'meta_key'    => '_encre_contact',
		'date_query'  => array( array( 'before' => '90 days ago', 'column' => 'post_modified' ) ),
		'numberposts' => 100,
		'fields'      => 'ids',
	) ) as $id ) {
		encre_effacer_contact( $id );
	}
} );

add_action( 'add_meta_boxes_tournoi', function ( $post ) {
	if ( get_post_meta( $post->ID, '_encre_propose', true ) && 'pending' === $post->post_status ) {
		add_meta_box( 'encre-propose', 'Tournoi proposé par un visiteur', function ( $post ) {
			$contact = get_post_meta( $post->ID, '_encre_contact', true );
			echo '<p>Vérifie les infos et le lien, clique sur « Placer sur la carte », puis publie.</p><p>' . ( $contact ? 'Contact : <a href="' . esc_url( 'mailto:' . $contact ) . '">' . esc_html( $contact ) . '</a>. Il sera effacé quand tu publieras ou mettras à la corbeille.' : 'Pas d’e-mail laissé.' ) . '</p>';
		}, 'tournoi', 'side', 'high' );
	}
} );

/** Pastille avec le nombre de tournois à valider dans le menu. */
add_action( 'admin_menu', function () {
	global $menu;
	$n = (int) wp_count_posts( 'tournoi' )->pending;
	if ( ! $n ) {
		return;
	}
	foreach ( $menu as $i => $m ) {
		if ( 'edit.php?post_type=tournoi' === $m[2] ) {
			$menu[ $i ][0] .= ' <span class="awaiting-mod">' . $n . '</span>'; // phpcs:ignore
		}
	}
}, 99 );
