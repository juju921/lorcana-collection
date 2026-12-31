<?php
/**
 * Parrainage Cardmarket, liens partenaires CardNexus, dons Ko-fi et encarts vendus en direct. Rien ne s'affiche tant que
 * les réglages sont vides. Aucun cookie, aucun script d'un autre site.
 */

defined( 'ABSPATH' ) || exit;

/* ---------- Parrainage ---------- */

function encre_parrainage() {
	$pseudo = (string) get_option( 'encre_parrain', '' );
	if ( '' === $pseudo ) {
		return '';
	}
	wp_enqueue_style( 'encre' );
	return '<aside class="encre-parrain" aria-label="Parrainage Cardmarket"><p><b>Pas encore de compte Cardmarket ?</b> Indique <strong>' . esc_html( $pseudo ) . '</strong> comme parrain à l’inscription.</p>'
		. '<p class="encre-source">Publicité pour Cardmarket : si tu t’inscris avec ce pseudo, l’éditeur du site reçoit un crédit Cardmarket sur tes premiers échanges et tes achats.</p></aside>';
}

/* ---------- Liens partenaires CardNexus ---------- */

/** Numéro partenaire tiré de ce que l'éditeur colle : « 1234 » ou « af.cardnexus.link/1234/… ». */
function encre_cardnexus_numero( $saisie ) {
	return preg_match( '~^(?:(?:https?://)?af\.cardnexus\.link/)?(\d{1,12})(?:[/?#].*)?$~i', trim( $saisie ), $m ) ? $m[1] : '';
}

function encre_cardnexus_bouton( $chemin, $texte, $classe = '' ) {
	return '<a class="encre-bouton' . $classe . '" href="' . esc_url( 'https://af.cardnexus.link/' . get_option( 'encre_cardnexus' ) . '/' . $chemin ) . '" rel="sponsored noopener">' . esc_html( $texte ) . '</a>';
}

function encre_cardnexus_mention() {
	return '<span class="encre-mention">Publicité pour CardNexus : lien affilié, le site touche une commission si tu achètes.</span>';
}

/** Le lien cherche la carte par son numéro Cardmarket, puis par son nom si CardNexus ne le connaît pas. */
function encre_cardnexus_carte( $c ) {
	if ( ! get_option( 'encre_cardnexus' ) ) {
		return '';
	}
	$nom = rawurlencode( str_replace( '/', ' ', $c['nom_en'] ? $c['nom_en'] : encre_nom_complet( $c ) ) );
	return encre_cardnexus_bouton( $c['cm'] ? 'cm/' . (int) $c['cm'] . '/' . $nom : $nom, 'Acheter sur CardNexus', ' encre-bouton--vide' ) . encre_cardnexus_mention();
}

/** Tout le deck dans leur assistant d'achat. Rien si une carte manque : le panier serait incomplet. */
function encre_cardnexus_deck( $liste, $cartes ) {
	if ( ! $liste || ! get_option( 'encre_cardnexus' ) ) {
		return '';
	}
	$lignes = array();
	foreach ( $liste as $l ) {
		if ( empty( $cartes[ $l[1] ]['cm'] ) ) {
			return '';
		}
		$lignes[] = (int) $cartes[ $l[1] ]['cm'] . '.' . $l[0];
	}
	return encre_cardnexus_bouton( 'products/cm/' . implode( '~', $lignes ), 'Acheter le deck sur CardNexus', ' encre-bouton--vide' ) . encre_cardnexus_mention();
}

/* ---------- Dons ---------- */

/** Nom de la page tiré de ce que l'éditeur colle : « monsite » ou « https://ko-fi.com/monsite ». */
function encre_kofi_nom( $saisie ) {
	return preg_match( '~^(?:(?:https?://)?(?:www\.)?ko-fi\.com/)?@?([a-z0-9_]{2,60})/?(?:[?#].*)?$~i', trim( $saisie ), $m ) ? $m[1] : '';
}

/** Un simple lien : le widget de Ko-fi chargerait un script d'un autre site. */
function encre_kofi_lien( $classe ) {
	return '<a class="' . esc_attr( $classe ) . '" href="' . esc_url( 'https://ko-fi.com/' . get_option( 'encre_kofi' ) ) . '" rel="noopener">Soutenir le site sur Ko-fi</a>';
}

add_filter( 'render_block_core/template-part', function ( $html, $bloc ) {
	$fin = strrpos( $html, '</div>' );
	// Le thème affiche déjà ce lien depuis sa version 2.6.0.
	if ( strpos( $html, 'eo-pied-ligne' ) || ! isset( $bloc['attrs']['slug'] ) || 'footer' !== $bloc['attrs']['slug'] || false === $fin || ! get_option( 'encre_kofi' ) ) {
		return $html;
	}
	wp_enqueue_style( 'encre' );
	return substr_replace( $html, '<p class="alignwide encre-don-pied">' . encre_kofi_lien( '' ) . '</p>', $fin, 0 );
}, 10, 2 );

function encre_don_article() {
	if ( ! get_option( 'encre_kofi' ) ) {
		return '';
	}
	wp_enqueue_style( 'encre' );
	return '<aside class="encre-parrain encre-don" aria-label="Soutenir le site"><p><b>Cet article t’a été utile ?</b> Tu peux aider à payer les frais du site avec un don, du montant de ton choix.</p>' . encre_kofi_lien( 'encre-bouton encre-bouton--vide' ) . '</aside>';
}

/* ---------- Encarts ---------- */

/** Emplacements : clé => [nom, où il s'affiche, format d'image conseillé]. */
function encre_emplacements() {
	return array(
		'cote'    => array( 'Colonne de droite', 'Accueil, Nouveautés et articles, sous la carte des tournois. Sur téléphone, il passe sous les articles.', '600 × 500 pixels' ),
		'article' => array( 'Fin d’article', 'Sous le texte de chaque article.', '1200 × 300 pixels' ),
		'pages'   => array( 'Bas des grandes pages', 'Decks, Tournois, Cartes, Prix, Produits et Roadmap.', '1200 × 300 pixels' ),
	);
}

/** Un encart nettoyé, avec son état : vide, incomplet, programme, fini ou ligne. */
function encre_encart_lire( $cle ) {
	$tous = get_option( 'encre_encarts', array() );
	$e    = ( is_array( $tous ) && isset( $tous[ $cle ] ) && is_array( $tous[ $cle ] ) ? $tous[ $cle ] : array() ) + array( 'annonceur' => '', 'lien' => '', 'image' => '', 'texte' => '', 'debut' => '', 'fin' => '' );
	$jour = wp_date( 'Y-m-d' );
	if ( '' === implode( '', $e ) ) {
		$e['etat'] = 'vide';
	} elseif ( '' === $e['annonceur'] || '' === $e['lien'] || ( '' === $e['image'] && '' === $e['texte'] ) ) {
		$e['etat'] = 'incomplet';
	} elseif ( $e['fin'] && $e['fin'] < $jour ) {
		$e['etat'] = 'fini';
	} else {
		$e['etat'] = $e['debut'] && $e['debut'] > $jour ? 'programme' : 'ligne';
	}
	return $e;
}

function encre_encart( $cle ) {
	$e = encre_encart_lire( $cle );
	if ( 'ligne' !== $e['etat'] ) {
		return '';
	}
	wp_enqueue_style( 'encre' );
	// Sans texte, l'image porte le nom de l'annonceur pour les lecteurs d'écran.
	return '<aside class="encre-encart encre-encart--' . esc_attr( $cle ) . '" aria-label="Publicité"><p>Publicité pour ' . esc_html( $e['annonceur'] ) . '</p>'
		. '<a href="' . esc_url( $e['lien'] ) . '" rel="sponsored noopener">'
		. ( $e['image'] ? '<img src="' . esc_url( $e['image'] ) . '" alt="' . esc_attr( $e['texte'] ? '' : $e['annonceur'] ) . '" loading="lazy">' : '' )
		. ( $e['texte'] ? '<span>' . esc_html( $e['texte'] ) . '</span>' : '' ) . '</a></aside>';
}

add_filter( 'render_block_encre/accueil-tournois', function ( $html ) {
	return $html . ( is_front_page() || is_home() || is_singular( 'post' ) || is_archive() ? encre_encart( 'cote' ) : '' );
} );

add_filter( 'render_block_core/post-content', function ( $html ) {
	if ( is_singular( 'post' ) && get_the_ID() === get_queried_object_id() ) {
		return $html . encre_don_article() . encre_encart( 'article' );
	}
	if ( ! is_page() ) {
		return $html;
	}
	$pages = get_option( 'encre_pages', array() );
	$ici   = get_queried_object_id();
	$cle   = array_search( $ici, array_map( 'intval', (array) $pages ), true );
	if ( in_array( $cle, array( 'debuter', 'prix', 'decks' ), true ) ) {
		$html .= encre_parrainage();
	}
	if ( in_array( $cle, array( 'decks', 'tournois', 'cartes', 'prix', 'produits', 'roadmap' ), true ) || ( ! empty( $pages['produits'] ) && wp_get_post_parent_id( $ici ) === (int) $pages['produits'] ) ) {
		$html .= encre_encart( 'pages' );
	}
	return $html;
} );

/* ---------- Administration ---------- */

add_action( 'admin_enqueue_scripts', function ( $page ) {
	if ( 'toplevel_page_encre-lorcana' === $page ) {
		wp_enqueue_media();
		wp_enqueue_script( 'encre-encarts', ENCRE_URL . 'assets/encarts.js', array( 'media-editor' ), ENCRE_VERSION, true );
	}
} );

function encre_revenus_admin() {
	$etats = array( 'vide' => 'Vide, rien ne s’affiche', 'incomplet' => 'Incomplet : il faut un annonceur, un lien, et une image ou un texte', 'programme' => 'Programmé', 'fini' => 'Terminé, plus affiché', 'ligne' => 'En ligne' );
	?>
	<h2 id="encre-revenus">Parrainage et publicité</h2>
	<p>Avant de publier une pub ou de toucher un crédit : déclare ton activité, complète tes mentions légales et vérifie que Ravensburger accepte la publicité à côté de ses images.</p>
	<form method="post" action="<?php echo esc_url( admin_url( 'admin-post.php' ) ); ?>">
		<input type="hidden" name="action" value="encre_revenus">
		<?php wp_nonce_field( 'encre_revenus' ); ?>
		<h3>Parrainage Cardmarket</h3>
		<p><label for="encre-parrain">Ton pseudo Cardmarket</label><br><input type="text" class="regular-text" id="encre-parrain" name="parrain" maxlength="40" value="<?php echo esc_attr( get_option( 'encre_parrain', '' ) ); ?>"></p>
		<p class="description">Il s’affiche sur les fiches cartes et sur les pages Prix, Decks et Débuter, avec une mention « Publicité ». Laisse vide pour ne rien afficher.</p>
		<h3>Liens partenaires CardNexus</h3>
		<p><label for="encre-cardnexus">Ton numéro partenaire, ou ton lien af.cardnexus.link</label><br><input type="text" class="regular-text" id="encre-cardnexus" name="cardnexus" maxlength="300" value="<?php echo esc_attr( get_option( 'encre_cardnexus', '' ) ); ?>"></p>
		<p class="description">Tu le reçois quand <a href="https://cardnexus.com/en/partner-program">CardNexus accepte ta demande</a>. Il ajoute un bouton « Acheter sur CardNexus » aux fiches cartes et aux decks, avec une mention « Publicité ». Laisse vide pour ne rien afficher.</p>
		<h3>Dons avec Ko-fi</h3>
		<p><label for="encre-kofi">L’adresse de ta page Ko-fi</label><br><input type="text" class="regular-text" id="encre-kofi" name="kofi" maxlength="200" placeholder="https://ko-fi.com/tonnom" value="<?php echo esc_attr( get_option( 'encre_kofi' ) ? 'https://ko-fi.com/' . get_option( 'encre_kofi' ) : '' ); ?>"></p>
		<p class="description">Elle ajoute « Soutenir le site sur Ko-fi » à la fin des articles et en bas de toutes les pages. Laisse vide pour ne rien afficher.</p>
		<?php foreach ( encre_emplacements() as $cle => $lieu ) : ?>
			<?php
			$e  = encre_encart_lire( $cle );
			$id = 'encre-encart-' . $cle;
			?>
			<h3>Encart : <?php echo esc_html( $lieu[0] ); ?></h3>
			<p><b><?php echo esc_html( $etats[ $e['etat'] ] ); ?>.</b> <?php echo esc_html( $lieu[1] ); ?></p>
			<table class="form-table" role="presentation"><tbody>
				<tr><th><label for="<?php echo esc_attr( $id ); ?>-annonceur">Annonceur</label></th><td><input type="text" class="regular-text" id="<?php echo esc_attr( $id ); ?>-annonceur" name="encarts[<?php echo esc_attr( $cle ); ?>][annonceur]" value="<?php echo esc_attr( $e['annonceur'] ); ?>"><p class="description">Affiché : « Publicité pour » suivi de ce nom.</p></td></tr>
				<tr><th><label for="<?php echo esc_attr( $id ); ?>-lien">Lien</label></th><td><input type="url" class="regular-text" id="<?php echo esc_attr( $id ); ?>-lien" name="encarts[<?php echo esc_attr( $cle ); ?>][lien]" value="<?php echo esc_attr( $e['lien'] ); ?>" placeholder="https://"></td></tr>
				<tr><th><label for="<?php echo esc_attr( $id ); ?>-image">Image</label></th><td><input type="url" class="regular-text" id="<?php echo esc_attr( $id ); ?>-image" name="encarts[<?php echo esc_attr( $cle ); ?>][image]" value="<?php echo esc_attr( $e['image'] ); ?>"> <button type="button" class="button" data-encre-image="<?php echo esc_attr( $id ); ?>-image">Choisir une image</button><p class="description">Taille conseillée : <?php echo esc_html( $lieu[2] ); ?>. L’image doit être dans ta médiathèque.</p></td></tr>
				<tr><th><label for="<?php echo esc_attr( $id ); ?>-texte">Texte</label></th><td><input type="text" class="large-text" maxlength="160" id="<?php echo esc_attr( $id ); ?>-texte" name="encarts[<?php echo esc_attr( $cle ); ?>][texte]" value="<?php echo esc_attr( $e['texte'] ); ?>"></td></tr>
				<tr><th>Dates</th><td><label>Du <input type="date" name="encarts[<?php echo esc_attr( $cle ); ?>][debut]" value="<?php echo esc_attr( $e['debut'] ); ?>"></label> <label>au <input type="date" name="encarts[<?php echo esc_attr( $cle ); ?>][fin]" value="<?php echo esc_attr( $e['fin'] ); ?>"></label><p class="description">L’encart disparaît tout seul après le dernier jour. Sans date, il reste affiché.</p></td></tr>
			</tbody></table>
		<?php endforeach; ?>
		<?php submit_button( 'Enregistrer', 'secondary', 'submit', false ); ?>
	</form>
	<?php
}

encre_action_admin( 'revenus', function () {
	$post = wp_unslash( $_POST );
	$mot  = function ( $v, $max ) {
		return is_string( $v ) ? mb_substr( sanitize_text_field( $v ), 0, $max ) : '';
	};
	update_option( 'encre_parrain', $mot( isset( $post['parrain'] ) ? $post['parrain'] : '', 40 ) );
	$saisie    = $mot( isset( $post['cardnexus'] ) ? $post['cardnexus'] : '', 300 );
	$cardnexus = encre_cardnexus_numero( $saisie );
	if ( '' === $saisie || $cardnexus ) {
		update_option( 'encre_cardnexus', $cardnexus );
	}
	$don  = $mot( isset( $post['kofi'] ) ? $post['kofi'] : '', 200 );
	$kofi = encre_kofi_nom( $don );
	if ( '' === $don || $kofi ) {
		update_option( 'encre_kofi', $kofi );
	}
	$propre  = array();
	$refuses = 0;
	foreach ( array_keys( encre_emplacements() ) as $cle ) {
		$e   = isset( $post['encarts'][ $cle ] ) && is_array( $post['encarts'][ $cle ] ) ? $post['encarts'][ $cle ] : array();
		$lit = function ( $champ, $max ) use ( $e, $mot ) {
			return $mot( isset( $e[ $champ ] ) ? $e[ $champ ] : '', $max );
		};
		$lien  = esc_url_raw( $lit( 'lien', 500 ), array( 'https', 'http' ) );
		$image = esc_url_raw( $lit( 'image', 500 ), array( 'https', 'http' ) );
		// Une image d'un autre site donnerait l'adresse IP des visiteurs à l'annonceur.
		if ( $image && wp_parse_url( $image, PHP_URL_HOST ) !== wp_parse_url( home_url(), PHP_URL_HOST ) ) {
			$image = '';
			$refuses++;
		}
		$propre[ $cle ] = array( 'annonceur' => $lit( 'annonceur', 80 ), 'lien' => $lien, 'image' => $image, 'texte' => $lit( 'texte', 160 ) );
		foreach ( array( 'debut', 'fin' ) as $d ) {
			$v                    = $lit( $d, 10 );
			$propre[ $cle ][ $d ] = preg_match( '/^\d{4}-\d\d-\d\d$/', $v ) ? $v : '';
		}
	}
	update_option( 'encre_encarts', $propre );
	$soucis = array();
	if ( '' !== $saisie && ! $cardnexus ) {
		$soucis[] = 'Le numéro CardNexus n’a pas été reconnu : colle le numéro seul, ou un lien qui commence par af.cardnexus.link.';
	}
	if ( '' !== $don && ! $kofi ) {
		$soucis[] = 'L’adresse Ko-fi n’a pas été reconnue : elle ressemble à https://ko-fi.com/tonnom.';
	}
	if ( $refuses ) {
		$soucis[] = 'Une image n’a pas été gardée : ajoute-la d’abord dans ta médiathèque.';
	}
	return $soucis ? array( 'warning', implode( ' ', $soucis ) . ' Le reste est enregistré.' ) : array( 'success', 'Réglages enregistrés. Si tu utilises un cache, vide-le pour voir le changement.' );
} );
