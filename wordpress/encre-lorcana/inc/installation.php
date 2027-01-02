<?php
/** Page d'administration : installation du site de départ, cartes, réglages. */

defined( 'ABSPATH' ) || exit;

add_action( 'admin_menu', function () {
	add_menu_page( 'Encre Lorcana', 'Encre Lorcana', 'manage_options', 'encre-lorcana', 'encre_page_admin', 'dashicons-star-filled', 20 );
} );

add_action( 'admin_init', function () {
	if ( get_transient( 'encre_bienvenue' ) && current_user_can( 'manage_options' ) && ! wp_doing_ajax() && ! isset( $_GET['activate-multi'] ) ) {
		delete_transient( 'encre_bienvenue' );
		wp_safe_redirect( admin_url( 'admin.php?page=encre-lorcana' ) );
		exit;
	}
} );

function encre_page_admin() {
	$etat    = encre_cartes_etat();
	$faite   = (bool) get_option( 'encre_pages' );
	$message = get_transient( 'encre_message' );
	delete_transient( 'encre_message' );
	?>
	<div class="wrap">
		<h1>Encre Lorcana</h1>
		<?php if ( $message ) : ?>
			<div class="notice notice-<?php echo esc_attr( $message[0] ); ?>"><p><?php echo esc_html( $message[1] ); ?></p></div>
		<?php endif; ?>

		<h2><?php echo $faite ? 'Contenu de départ' : 'Installer le site'; ?></h2>
		<p>Ce bouton crée les pages Accueil, Nouveautés, Roadmap, Decks, Tournois, Cartes, Prix, Produits, Débuter et Règles, le formulaire pour proposer un tournoi, les brouillons des mentions légales et de la politique de confidentialité, les tournois 2026 et 2027 et les premiers articles. Il règle aussi la page d’accueil et les adresses du site.</p>
		<?php if ( $faite ) : ?>
			<p>Déjà fait. Tu peux le relancer : il ajoute seulement ce qui manque et ne modifie pas ce que tu as changé.</p>
		<?php endif; ?>
		<?php encre_bouton_admin( 'installer', $faite ? 'Ajouter ce qui manque' : 'Installer le site', ! $faite ); ?>

		<?php encre_actus_admin(); ?>
		<?php encre_resume_admin(); ?>

		<?php encre_agenda_admin(); ?>

		<h2>Cartes et prix</h2>
		<p>
			<?php if ( $etat['nombre'] ) : ?>
				<?php echo esc_html( number_format( $etat['nombre'], 0, ',', ' ' ) . ' cartes, dont ' . number_format( $etat['traduites'], 0, ',', ' ' ) . ' en français. Prix du ' . encre_dates( $etat['date_prix'], $etat['date_prix'] ) . '. Dernière vérification le ' . wp_date( 'd/m/Y à H:i', $etat['verifie_le'] ) . '.' ); ?>
			<?php else : ?>
				Les cartes ne sont pas encore chargées.
			<?php endif; ?>
			Le site les met à jour tout seul une fois par jour.
		</p>
		<?php if ( $etat['erreur'] ) : ?>
			<div class="notice notice-warning inline"><p>La dernière mise à jour a échoué : <?php echo esc_html( $etat['erreur'] ); ?></p></div>
		<?php endif; ?>
		<?php encre_bouton_admin( 'cartes', 'Mettre à jour maintenant', false ); ?>

		<h2>Images des cartes</h2>
		<p>Les images appartiennent à Disney et Ravensburger. Si tu les coupes, le site affiche des vignettes aux couleurs des encres et les articles n’ont plus d’image.</p>
		<form method="post" action="<?php echo esc_url( admin_url( 'admin-post.php' ) ); ?>">
			<input type="hidden" name="action" value="encre_images">
			<?php wp_nonce_field( 'encre_images' ); ?>
			<p><label><input type="checkbox" name="images" value="1" <?php checked( encre_images_actives() ); ?>> Afficher les images des cartes</label></p>
			<?php submit_button( 'Enregistrer', 'secondary', 'submit', false ); ?>
		</form>

		<?php encre_revenus_admin(); ?>
	</div>
	<?php
}

/** Pages légales : rappel tant qu'une page publiée contient un champ vide. */
add_action( 'admin_notices', function () {
	if ( ! current_user_can( 'manage_options' ) ) {
		return;
	}
	$pages = get_option( 'encre_pages', array() );
	foreach ( array( 'mentions-legales', 'confidentialite' ) as $cle ) {
		$p = empty( $pages[ $cle ] ) ? null : get_post( $pages[ $cle ] );
		if ( $p && 'publish' === $p->post_status && false !== strpos( $p->post_content, '[À compléter' ) ) {
			echo '<div class="notice notice-warning"><p>La page « ' . esc_html( $p->post_title ) . ' » est en ligne avec des champs « À compléter ». <a href="' . esc_url( get_edit_post_link( $p->ID ) ) . '">La compléter</a></p></div>';
		}
	}
} );

/** Après une mise à jour : rappel sur toutes les pages de l'administration tant que le nouveau contenu n'est pas ajouté. */
add_action( 'admin_notices', function () {
	$ecran = get_current_screen();
	if ( ! current_user_can( 'manage_options' ) || ENCRE_VERSION === get_option( 'encre_contenu' ) || ( $ecran && 'toplevel_page_encre-lorcana' === $ecran->id ) ) {
		return;
	}
	echo '<div class="notice notice-info"><p><b>Encre Lorcana : du nouveau contenu est prêt.</b> Ce bouton ajoute les pages et les articles qui manquent, sans toucher à ce que tu as modifié.</p>';
	encre_bouton_admin( 'installer', 'Ajouter le nouveau contenu', true );
	echo '<p></p></div>';
} );

function encre_bouton_admin( $action, $texte, $principal ) {
	echo '<form method="post" action="' . esc_url( admin_url( 'admin-post.php' ) ) . '"><input type="hidden" name="action" value="encre_' . esc_attr( $action ) . '">';
	wp_nonce_field( 'encre_' . $action );
	submit_button( $texte, $principal ? 'primary' : 'secondary', 'submit', false );
	echo '</form>';
}

function encre_action_admin( $action, $faire ) {
	add_action( 'admin_post_encre_' . $action, function () use ( $action, $faire ) {
		if ( ! current_user_can( 'manage_options' ) ) {
			wp_die( 'Accès refusé.', 403 );
		}
		check_admin_referer( 'encre_' . $action );
		set_transient( 'encre_message', call_user_func( $faire ), 60 );
		wp_safe_redirect( admin_url( 'admin.php?page=encre-lorcana' ) );
		exit;
	} );
}

encre_action_admin( 'cartes', function () {
	$r = encre_cartes_mettre_a_jour();
	return is_wp_error( $r ) ? array( 'error', 'Mise à jour impossible : ' . $r->get_error_message() ) : array( 'success', number_format( $r['nombre'], 0, ',', ' ' ) . ' cartes à jour.' );
} );

encre_action_admin( 'images', function () {
	update_option( 'encre_images', isset( $_POST['images'] ) ? 1 : 0 );
	return array( 'success', 'Réglage enregistré.' );
} );

encre_action_admin( 'installer', function () {
	$r = encre_installer();
	return array( 'success', 'C’est prêt : ' . $r['tournois'] . ' tournois, ' . $r['articles'] . ' articles et ' . $r['produits'] . ' pages de produits ajoutés, ' . $r['completes'] . ' articles complétés, ' . $r['guides'] . ' guides de decks en brouillon à faire relire, ' . number_format( $r['cartes'], 0, ',', ' ' ) . ' cartes au catalogue.' );
} );

/** Contenu déjà créé par l'installation, même mis à la corbeille. */
function encre_deja_la( $cle ) {
	$ids = get_posts( array(
		'post_type'   => array( 'tournoi', 'post', 'page' ),
		'post_status' => array( 'publish', 'draft', 'pending', 'private', 'future', 'trash' ),
		'meta_key'    => '_encre_cle',
		'meta_value'  => $cle,
		'numberposts' => 1,
		'fields'      => 'ids',
	) );
	return $ids ? $ids[0] : 0;
}

function encre_creer( $cle, $donnees ) {
	$id = wp_insert_post( wp_slash( $donnees + array( 'post_status' => 'publish', 'meta_input' => array( '_encre_cle' => $cle ), 'comment_status' => 'closed', 'ping_status' => 'closed' ) ), true );
	return is_wp_error( $id ) ? 0 : $id;
}

function encre_liste_liens( $liens, $classe = '' ) {
	return '<!-- wp:list' . ( $classe ? ' {"className":"' . $classe . '"}' : '' ) . " -->\n<ul class=\"wp-block-list" . ( $classe ? ' ' . $classe : '' ) . '">' . implode( '', array_map( function ( $x ) {
		return '<!-- wp:list-item --><li><a href="' . esc_url( $x[1] ) . '">' . esc_html( $x[0] ) . '</a></li><!-- /wp:list-item -->';
	}, $liens ) ) . "</ul>\n<!-- /wp:list -->\n\n";
}

function encre_paragraphes( $lignes ) {
	$html   = '';
	$lignes = (array) $lignes;
	foreach ( $lignes as $l ) {
		if ( isset( $l['sommaire'] ) && is_array( $l ) ) {
			$liens = array();
			foreach ( $lignes as $t ) {
				if ( is_string( $t ) && 0 === strpos( $t, '## ' ) ) {
					$liens[] = array( substr( $t, 3 ), '#' . sanitize_title( substr( $t, 3 ) ) );
				}
			}
			$html .= encre_liste_liens( $liens, 'encre-sommaire' );
			continue;
		}
		if ( isset( $l['liens'] ) && is_array( $l ) ) {
			$html .= encre_liste_liens( $l['liens'] );
			continue;
		}
		if ( isset( $l['galerie'] ) && is_array( $l ) ) {
			$html .= "<!-- wp:shortcode -->\n[encre-galerie nom=\"" . sanitize_key( $l['galerie'] ) . "\"]\n<!-- /wp:shortcode -->\n\n";
			continue;
		}
		if ( isset( $l['regle'] ) && is_array( $l ) ) {
			$html .= "<!-- wp:shortcode -->\n[encre-regle nom=\"" . sanitize_key( $l['regle'] ) . "\"]\n<!-- /wp:shortcode -->\n\n";
			continue;
		}
		if ( isset( $l['mots'] ) && is_array( $l ) ) {
			$html .= "<!-- wp:table {\"className\":\"encre-mots\"} -->\n<figure class=\"wp-block-table encre-mots\"><table class=\"has-fixed-layout\"><tbody>" . implode( '', array_map( function ( $x ) {
				return '<tr><td><strong>' . esc_html( $x[0] ) . '</strong></td><td>' . esc_html( $x[1] ) . '</td></tr>';
			}, $l['mots'] ) ) . "</tbody></table></figure>\n<!-- /wp:table -->\n\n";
			continue;
		}
		if ( isset( $l['cartes'] ) && is_array( $l ) ) {
			$html .= "<!-- wp:shortcode -->\n[encre-montrer cartes=\"" . esc_attr( implode( ', ', $l['cartes'] ) ) . '" legende="' . esc_attr( $l['legende'] ) . "\"]\n<!-- /wp:shortcode -->\n\n";
			continue;
		}
		if ( isset( $l['deck'] ) && is_array( $l ) ) {
			$propre = function ( $x ) {
				return str_replace( array( '"', '[', ']', '<', '>' ), '', (string) $x );
			};
			$html .= "<!-- wp:shortcode -->\n[encre-deck titre=\"" . $propre( $l['deck'] ) . '" liste="' . $propre( isset( $l['liste'] ) ? $l['liste'] : '' ) . '"' . ( isset( $l['compter'] ) && 'non' === $l['compter'] ? ' compter="non"' : '' ) . "]\n<!-- /wp:shortcode -->\n\n";
		} elseif ( is_array( $l ) ) {
			$html .= "<!-- wp:list -->\n<ul class=\"wp-block-list\">" . implode( '', array_map( function ( $x ) {
				return '<!-- wp:list-item --><li>' . esc_html( $x ) . '</li><!-- /wp:list-item -->';
			}, $l ) ) . "</ul>\n<!-- /wp:list -->\n\n";
		} elseif ( 0 === strpos( $l, '## ' ) ) {
			$html .= "<!-- wp:heading -->\n<h2 class=\"wp-block-heading\" id=\"" . sanitize_title( substr( $l, 3 ) ) . "\">" . esc_html( substr( $l, 3 ) ) . "</h2>\n<!-- /wp:heading -->\n\n";
		} elseif ( '' !== $l ) {
			$html .= "<!-- wp:paragraph -->\n<p>" . wp_kses( $l, array( 'a' => array( 'href' => array() ) ) ) . "</p>\n<!-- /wp:paragraph -->\n\n";
		}
	}
	return $html;
}

/** Texte d'un article de départ ; les cartes citées viennent après le paragraphe « apres ». */
function encre_contenu_article( $a ) {
	if ( empty( $a['cartes'] ) ) {
		return encre_paragraphes( $a['texte'] );
	}
	$code = '[encre-montrer cartes="' . implode( ', ', $a['cartes'] ) . '" legende="' . $a['legende'] . '"]';
	return encre_paragraphes( array_slice( $a['texte'], 0, $a['apres'] ) )
		. "<!-- wp:shortcode -->\n" . $code . "\n<!-- /wp:shortcode -->\n\n"
		. encre_paragraphes( array_slice( $a['texte'], $a['apres'] ) );
}

/** Crée un article au format de data/articles.json, avec sa rubrique et la carte qui l'illustre. */
function encre_creer_article( $a, $reglages ) {
	$rubrique = term_exists( $a['rubrique'], 'category' );
	$rubrique = $rubrique ? $rubrique : wp_insert_term( $a['rubrique'], 'category' );
	$id       = encre_creer( 'article-' . $a['cle'], $reglages + array(
		'post_type'     => 'post',
		'post_title'    => $a['titre'],
		'post_name'     => $a['cle'],
		'post_excerpt'  => $a['chapo'],
		'post_content'  => encre_contenu_article( $a ),
		'post_category' => is_wp_error( $rubrique ) ? array() : array( (int) $rubrique['term_id'] ),
	) );
	if ( $id && ! empty( $a['couverture'] ) ) {
		update_post_meta( $id, '_encre_couverture', $a['couverture'] );
	}
	return $id;
}

function encre_installer() {
	if ( function_exists( 'set_time_limit' ) ) {
		@set_time_limit( 300 );
	}
	$fait = array( 'tournois' => 0, 'articles' => 0, 'completes' => 0, 'cartes' => 0, 'produits' => 0 );

	// Pages. Une page du même nom déjà présente est réutilisée.
	$pages = get_option( 'encre_pages', array() );
	$legal = json_decode( file_get_contents( ENCRE_DOSSIER . 'data/legal.json' ), true );
	$modeles = array(
		'accueil'    => array( 'Accueil', '', 'publish' ),
		'tournois'   => array( 'Tournois', '<!-- wp:encre/tournois {"align":"full"} /-->', 'publish' ),
		'roadmap'    => array( 'Roadmap Lorcana', '<!-- wp:encre/roadmap {"align":"full"} /-->', 'publish' ),
		'cartes'     => array( 'Cartes', '<!-- wp:encre/cartes {"align":"wide"} /-->', 'publish' ),
		'produits'   => array( 'Produits', encre_paragraphes( array( 'Boosters, coffrets, decks et livres : ce qu’il y a dans chaque boîte, à qui elle convient et quand elle est sortie. Ce site ne vend rien. Les prix sont indicatifs.' ) ) . '<!-- wp:encre/produits {"align":"wide"} /-->', 'publish' ),
		'regles'     => array( 'Règles', encre_paragraphes( json_decode( file_get_contents( ENCRE_DOSSIER . 'data/regles.json' ), true ) ), 'publish' ),
		'decks'      => array( 'Decks et méta', encre_paragraphes( array( 'Les decks qui ont marqué les tournois, avec leur prix du jour et la liste à copier.' ) ) . '<!-- wp:encre/decks {"align":"wide"} /-->', 'publish' ),
		'prix'       => array( 'Prix de la semaine', encre_paragraphes( array( 'Les cartes qui montent et celles qui baissent depuis sept jours.' ) ) . '<!-- wp:encre/prix {"align":"wide"} /-->', 'publish' ),
		'debuter'    => array( 'Débuter à Lorcana', encre_paragraphes( json_decode( file_get_contents( ENCRE_DOSSIER . 'data/debuter.json' ), true ) ), 'publish' ),
		'proposer-un-tournoi' => array( 'Propose ton tournoi', encre_paragraphes( array( 'Boutique, association ou groupe de joueurs : ajoute ton tournoi à la carte. Chaque proposition est relue avant d’être publiée.' ) ) . '<!-- wp:encre/proposer /-->', 'publish' ),
		'nouveautes' => array( 'Nouveautés', '', 'publish' ),
		'mentions-legales' => array( 'Mentions légales', encre_paragraphes( $legal['mentions-legales'] ), 'draft' ),
		'confidentialite'  => array( 'Politique de confidentialité', encre_paragraphes( $legal['confidentialite'] ), 'draft' ),
	);
	foreach ( $modeles as $cle => $m ) {
		if ( ! empty( $pages[ $cle ] ) && get_post( $pages[ $cle ] ) && 'trash' !== get_post_status( $pages[ $cle ] ) ) {
			continue;
		}
		$existe = get_page_by_path( $cle );
		if ( $existe ) {
			$pages[ $cle ] = $existe->ID;
			$bloc          = 'encre/' . ( 'proposer-un-tournoi' === $cle ? 'proposer' : $cle );
			if ( $m[1] && in_array( $cle, array( 'tournois', 'roadmap', 'cartes', 'produits', 'decks', 'prix', 'proposer-un-tournoi' ), true ) && ! has_block( $bloc, $existe ) ) {
				wp_update_post( wp_slash( array( 'ID' => $existe->ID, 'post_content' => $existe->post_content . "\n\n" . $m[1] ) ) );
			}
			continue;
		}
		$pages[ $cle ] = encre_creer( 'page-' . $cle, array( 'post_type' => 'page', 'post_title' => $m[0], 'post_name' => $cle, 'post_content' => $m[1], 'post_status' => $m[2] ) );
	}
	update_option( 'encre_pages', $pages );

	// Le premier brouillon de mentions légales (avant la version 2.11) : remplacé, sauf s'il a été modifié.
	$mentions = get_post( $pages['mentions-legales'] );
	if ( $mentions && 'draft' === $mentions->post_status && trim( $mentions->post_content ) === trim( encre_paragraphes( array(
			'Brouillon à compléter avant la mise en ligne.',
			'Éditeur du site : [nom ou pseudonyme, adresse e-mail de contact].',
			'Hébergeur : [nom, adresse, téléphone].',
			'Ce site est un site de fan, non officiel. Il n’est ni publié, ni approuvé, ni sponsorisé par Disney ou Ravensburger. Disney Lorcana, ses cartes et ses images appartiennent à leurs propriétaires. L’accès au site est gratuit.',
			'Prix : Cardmarket, indicatifs. Données des cartes : Lorcast et LorcanaJSON. Fond de carte : Natural Earth.',
	) ) ) ) {
		wp_update_post( wp_slash( array( 'ID' => $mentions->ID, 'post_content' => $modeles['mentions-legales'][1] ) ) );
	}
	// Page de confidentialité déclarée à WordPress, sauf si une autre est déjà publiée.
	$declaree = (int) get_option( 'wp_page_for_privacy_policy' );
	if ( ! $declaree || 'publish' !== get_post_status( $declaree ) ) {
		update_option( 'wp_page_for_privacy_policy', (int) $pages['confidentialite'] );
	}

	// La première version de la roadmap avait une introduction : la frise la remplace, sauf si la page a été modifiée.
	$ancienne = encre_paragraphes( array( 'Les prochaines extensions, les grands tournois et les événements annoncés, dans l’ordre.' ) ) . '<!-- wp:encre/roadmap {"align":"wide"} /-->';
	$roadmap  = get_post( $pages['roadmap'] );
	if ( $roadmap && trim( $roadmap->post_content ) === trim( $ancienne ) ) {
		wp_update_post( wp_slash( array( 'ID' => $roadmap->ID, 'post_content' => $modeles['roadmap'][1] ) ) );
	}

	// Les règles sans illustrations (version 2.3 à 2.5) : remplacées, sauf si la page a été modifiée.
	$regles = get_post( $pages['regles'] );
	if ( $regles && '7f6bc7822e9967312801120ac3ed1697' === md5( trim( $regles->post_content ) ) ) {
		wp_update_post( wp_slash( array( 'ID' => $regles->ID, 'post_content' => $modeles['regles'][1] ) ) );
	}
	$fait['produits'] = encre_creer_produits( (int) $pages['produits'] );

	if ( 'page' !== get_option( 'show_on_front' ) && $pages['accueil'] && $pages['nouveautes'] ) {
		update_option( 'show_on_front', 'page' );
		update_option( 'page_on_front', $pages['accueil'] );
		update_option( 'page_for_posts', $pages['nouveautes'] );
	}

	// L'article et la page d'exemple de WordPress, seulement s'ils n'ont jamais été modifiés.
	foreach ( array( 1, 2 ) as $id ) {
		$p = get_post( $id );
		if ( $p && $p->post_date === $p->post_modified && in_array( $p->post_name, array( 'hello-world', 'bonjour-tout-le-monde', 'sample-page', 'page-d-exemple' ), true ) ) {
			wp_trash_post( $id );
		}
	}

	$fait['tournois'] = encre_tournois_ajouter( json_decode( file_get_contents( ENCRE_DOSSIER . 'data/tournois.json' ), true ) );

	foreach ( json_decode( file_get_contents( ENCRE_DOSSIER . 'data/articles.json' ), true ) as $a ) {
		$deja = encre_deja_la( 'article-' . $a['cle'] );
		if ( $deja ) {
			// Les cartes citées arrivent dans un article déjà installé seulement si son texte est resté intact.
			if ( ! empty( $a['cartes'] ) && trim( get_post( $deja )->post_content ) === trim( encre_paragraphes( $a['texte'] ) ) ) {
				wp_update_post( wp_slash( array( 'ID' => $deja, 'post_content' => encre_contenu_article( $a ) ) ) );
				$fait['completes']++;
			} elseif ( ! empty( $a['anciens'] ) && in_array( md5( trim( get_post( $deja )->post_content ) ), $a['anciens'], true ) ) {
				// Un texte réécrit depuis remplace l'ancien, sauf si l'article a été modifié.
				wp_update_post( wp_slash( array( 'ID' => $deja, 'post_content' => encre_contenu_article( $a ) ) ) );
				$fait['completes']++;
			}
			if ( ! empty( $a['ancienne_couverture'] ) && get_post_meta( $deja, '_encre_couverture', true ) === $a['ancienne_couverture'] ) {
				update_post_meta( $deja, '_encre_couverture', $a['couverture'] );
			}
			continue;
		}
		$fait['articles'] += encre_creer_article( $a, array( 'post_date' => $a['date'] . ' 09:00:00' ) ) ? 1 : 0;
	}

	// Les guides restent en brouillon : un joueur doit les relire avant publication.
	$fait['guides'] = 0;
	$auteurs        = get_users( array( 'role' => 'administrator', 'number' => 1, 'orderby' => 'ID', 'fields' => 'ID' ) );
	foreach ( json_decode( file_get_contents( ENCRE_DOSSIER . 'data/guides.json' ), true ) as $a ) {
		if ( ! encre_deja_la( 'article-' . $a['cle'] ) ) {
			$fait['guides'] += encre_creer_article( $a, array( 'post_status' => 'draft', 'post_author' => $auteurs ? (int) $auteurs[0] : 0 ) ) ? 1 : 0;
		}
	}

	// Version 2.4 : l'article sur Melbourne montrait la liste du finaliste à la place de celle du vainqueur.
	$deja = encre_deja_la( 'article-decks-challenge-melbourne-2026' );
	if ( $deja ) {
		$tete  = '[encre-deck titre="Dillon LeDuc, vainqueur, Ambre/Émeraude" liste="';
		$texte = get_post( $deja )->post_content;
		$juste = str_replace( $tete . '4x5-153 4x8-52 4x6-163 4x5-157 1x5-59 4x10-66 4x10-60 4x8-81 4x9-45 4x6-53 3x7-49 4x5-48 4x10-56 4x11-163 4x10-55 4x9-151"', $tete . '4x9-78 4x5-16 4x10-73 4x8-33 2x7-100 4x6-73 4x11-13 4x6-2 3x10-19 3x9-90 4x7-110 3x10-28 4x11-20 3x5-100 4x7-28 4x7-10 2x9-97"', $texte );
		if ( $juste !== $texte ) {
			wp_update_post( wp_slash( array( 'ID' => $deja, 'post_content' => $juste ) ) );
		}
	}

	// Dates à la française si le réglage d'origine n'a pas été changé.
	if ( 'F j, Y' === get_option( 'date_format' ) ) {
		update_option( 'date_format', 'j F Y' );
	}

	encre_cartes_creer_table();
	$etat = encre_cartes_mettre_a_jour();
	// Sans réseau : copie fournie si le catalogue est vide ou date d'une version sans fichier de recherche.
	$dossier = wp_upload_dir();
	if ( is_wp_error( $etat ) && ( ! encre_cartes_etat()['nombre'] || ! file_exists( $dossier['basedir'] . '/encre-lorcana/textes.json' ) ) ) {
		$etat = encre_cartes_mettre_a_jour( false );
	}
	encre_prix_suivre();
	$fait['cartes'] = (int) encre_cartes_etat()['nombre'];

	if ( ! get_option( 'permalink_structure' ) || false !== strpos( get_option( 'permalink_structure' ), '%year%' ) ) {
		global $wp_rewrite;
		$wp_rewrite->set_permalink_structure( '/%postname%/' );
	}
	// Au premier passage, les adresses étaient peut-être encore inactives.
	encre_tournois_declarer();
	encre_cartes_regles();
	flush_rewrite_rules();
	update_option( 'encre_contenu', ENCRE_VERSION );
	return $fait;
}
