<?php
/**
 * Elementor : pages, accueil, en-tête et bas de page modifiables, avec la version gratuite.
 * Sans Elementor, rien de tout ceci ne s'exécute et le thème reste le même.
 */

defined( 'ABSPATH' ) || exit;

function encre_et_or_elementor() {
	return did_action( 'elementor/loaded' ) && class_exists( '\Elementor\Plugin' );
}

/** La page est faite avec Elementor, ou on est en train de l'ouvrir dans Elementor. */
function encre_et_or_page_elementor( $id ) {
	if ( ! $id || ! encre_et_or_elementor() ) {
		return false;
	}
	if ( 'builder' === get_post_meta( $id, '_elementor_edit_mode', true ) ) {
		return true;
	}
	return isset( $_GET['elementor-preview'] ) && (int) $_GET['elementor-preview'] === (int) $id && current_user_can( 'edit_post', $id );
}

/** Une page Elementor prend toute la largeur, sans titre imposé, même si le thème a un modèle pour elle. */
foreach ( array( 'frontpage', 'page' ) as $encre_et_or_type ) {
	add_filter( $encre_et_or_type . '_template_hierarchy', function ( $modeles ) {
		$id = get_queried_object_id();
		return is_page( $id ) && encre_et_or_page_elementor( $id ) ? array_merge( array( 'pleine-largeur' ), $modeles ) : $modeles;
	} );
}
unset( $encre_et_or_type );

/** Un modèle d'en-tête ou de bas de page s'ouvre en pleine largeur, comme sur le site. */
add_filter( 'single_template_hierarchy', function ( $modeles ) {
	return is_singular( 'elementor_library' ) ? array_merge( array( 'pleine-largeur' ), $modeles ) : $modeles;
} );

/** Dans l'éditeur, les éléments arrivent après le chargement de la page : leurs styles doivent déjà y être. */
add_action( 'elementor/preview/enqueue_styles', function () {
	wp_enqueue_style( 'encre' );
	wp_enqueue_style( 'wp-block-library' );
	foreach ( array( 'post-featured-image', 'post-title', 'post-template', 'query', 'post-excerpt', 'post-terms', 'post-date' ) as $bloc ) {
		wp_enqueue_style( 'wp-block-' . $bloc );
	}
} );

/** Modèle choisi dans Apparence > Elementor pour « header » ou « footer ». */
function encre_et_or_modele( $zone ) {
	$choix = get_option( 'encre_et_or_elementor', array() );
	$id    = isset( $choix[ $zone ] ) ? (int) $choix[ $zone ] : 0;
	return $id && 'publish' === get_post_status( $id ) && encre_et_or_page_elementor( $id ) ? $id : 0;
}

/** HTML de remplacement d'une zone, ou chaîne vide pour garder celle du thème. */
function encre_et_or_zone( $zone ) {
	// Elementor Pro : le créateur de thème passe en premier.
	if ( function_exists( 'elementor_theme_do_location' ) ) {
		ob_start();
		$fait = elementor_theme_do_location( $zone );
		$html = ob_get_clean();
		if ( $fait ) {
			return $html;
		}
	}
	$id = encre_et_or_modele( $zone );
	return ! $id ? '' : \Elementor\Plugin::$instance->frontend->get_builder_content_for_display( $id, true );
}

add_filter( 'pre_render_block', function ( $deja, $bloc ) {
	if ( null !== $deja || 'core/template-part' !== $bloc['blockName'] || ! encre_et_or_elementor() || empty( $bloc['attrs']['slug'] ) || ! in_array( $bloc['attrs']['slug'], array( 'header', 'footer' ), true ) ) {
		return $deja;
	}
	// Un modèle s'ouvre seul dans l'éditeur, sans l'en-tête ni le bas de page du site autour.
	if ( is_singular( 'elementor_library' ) ) {
		return '';
	}
	$zone = $bloc['attrs']['slug'];
	$html = encre_et_or_zone( $zone );
	return '' === trim( $html ) ? $deja : '<' . $zone . ' class="wp-block-template-part eo-zone">' . $html . '</' . $zone . '>';
}, 10, 2 );

add_action( 'elementor/theme/register_locations', function ( $gestion ) {
	$gestion->register_all_core_location();
} );

/* ---------- Éditeur ---------- */

add_action( 'elementor/elements/categories_registered', function ( $gestion ) {
	$gestion->add_category( 'encre-et-or', array( 'title' => 'Encre et Or', 'icon' => 'eicon-star' ) );
} );

add_action( 'elementor/widgets/register', function ( $gestion ) {
	require_once get_theme_file_path( 'inc/elementor-widgets.php' );
	foreach ( encre_et_or_widgets() as $classe ) {
		$gestion->register( new $classe() );
	}
} );

/** Les polices du thème dans la liste d'Elementor : elles viennent du site, pas de Google. */
add_filter( 'elementor/fonts/groups', function ( $groupes ) {
	return array( 'encre-et-or' => 'Encre et Or' ) + $groupes;
} );
add_filter( 'elementor/fonts/additional_fonts', function ( $polices ) {
	return array( 'Sofia Sans Condensed' => 'encre-et-or', 'Sofia Sans' => 'encre-et-or' ) + $polices;
} );

/* ---------- Apparence > Elementor ---------- */

add_action( 'admin_menu', function () {
	add_theme_page( 'Elementor', 'Elementor', 'manage_options', 'encre-et-or-elementor', 'encre_et_or_page_reglages' );
} );

/** Pages ou modèles faits avec Elementor. */
function encre_et_or_faits( $type ) {
	$faits = get_posts( array( 'post_type' => $type, 'post_status' => 'page' === $type ? array( 'publish', 'draft' ) : 'publish', 'numberposts' => 100, 'orderby' => 'title', 'order' => 'ASC', 'meta_key' => '_elementor_edit_mode', 'meta_value' => 'builder' ) ); // phpcs:ignore
	// Le « kit » d'Elementor contient ses réglages, ce n'est pas un modèle à afficher.
	return array_values( array_filter( $faits, function ( $p ) {
		return 'kit' !== get_post_meta( $p->ID, '_elementor_template_type', true );
	} ) );
}

function encre_et_or_page_reglages() {
	$message = get_transient( 'encre_et_or_message' );
	delete_transient( 'encre_et_or_message' );
	$choix    = get_option( 'encre_et_or_elementor', array() );
	$accueil  = (int) get_option( 'page_on_front' );
	$pages    = encre_et_or_elementor() ? encre_et_or_faits( 'page' ) : array();
	$modeles  = encre_et_or_elementor() ? encre_et_or_faits( 'elementor_library' ) : array();
	$liste    = function ( $nom, $titre, $items, $actuel ) {
		echo '<tr><th><label for="eo-' . esc_attr( $nom ) . '">' . esc_html( $titre ) . '</label></th><td><select id="eo-' . esc_attr( $nom ) . '" name="' . esc_attr( $nom ) . '"><option value="0">Celui du thème</option>';
		foreach ( $items as $p ) {
			echo '<option value="' . (int) $p->ID . '"' . selected( $actuel, $p->ID, false ) . '>' . esc_html( $p->post_title . ( 'draft' === $p->post_status ? ' (brouillon)' : '' ) ) . '</option>';
		}
		echo '</select>';
		if ( $actuel && in_array( $actuel, wp_list_pluck( $items, 'ID' ), true ) ) {
			echo ' <a href="' . esc_url( admin_url( 'post.php?post=' . $actuel . '&action=elementor' ) ) . '">Modifier avec Elementor</a>';
		}
		echo '</td></tr>';
	};
	?>
	<div class="wrap">
		<h1>Elementor</h1>
		<?php if ( $message ) : ?><div class="notice notice-<?php echo esc_attr( $message[0] ); ?>"><p><?php echo esc_html( $message[1] ); ?></p></div><?php endif; ?>
		<?php if ( ! encre_et_or_elementor() ) : ?>
			<p>Elementor n’est pas activé. Installe-le depuis <a href="<?php echo esc_url( admin_url( 'plugin-install.php?s=elementor&tab=search&type=term' ) ); ?>">Extensions &gt; Ajouter</a>, active-le, puis reviens ici.</p>
		<?php else : ?>
			<h2>1. Partir du design actuel</h2>
			<p>Ce bouton crée une copie modifiable de l’accueil, de l’en-tête et du bas de page. Ton site ne change pas tant que tu ne les choisis pas ci-dessous.</p>
			<form method="post" action="<?php echo esc_url( admin_url( 'admin-post.php' ) ); ?>">
				<input type="hidden" name="action" value="encre_et_or_modeles"><?php wp_nonce_field( 'encre_et_or_modeles' ); ?>
				<?php submit_button( 'Créer les modèles', 'primary', 'submit', false ); ?>
			</form>
			<h2>2. Choisir ce qui s’affiche</h2>
			<form method="post" action="<?php echo esc_url( admin_url( 'admin-post.php' ) ); ?>">
				<input type="hidden" name="action" value="encre_et_or_zones"><?php wp_nonce_field( 'encre_et_or_zones' ); ?>
				<table class="form-table" role="presentation"><tbody>
					<?php
					$liste( 'accueil', 'Accueil', $pages, in_array( $accueil, wp_list_pluck( $pages, 'ID' ), true ) ? $accueil : 0 );
					$liste( 'header', 'En-tête', $modeles, isset( $choix['header'] ) ? (int) $choix['header'] : 0 );
					$liste( 'footer', 'Bas de page', $modeles, isset( $choix['footer'] ) ? (int) $choix['footer'] : 0 );
					?>
				</tbody></table>
				<?php submit_button( 'Enregistrer', 'primary', 'submit', false ); ?>
			</form>
			<h2>Les autres pages</h2>
			<p>Ouvre une page et clique sur « Modifier avec Elementor ». Les éléments du site, comme la carte des tournois ou les decks, sont dans la rubrique « Encre et Or » du panneau d’Elementor.</p>
		<?php endif; ?>
	</div>
	<?php
}

function encre_et_or_retour( $type, $texte ) {
	set_transient( 'encre_et_or_message', array( $type, $texte ), 60 );
	wp_safe_redirect( admin_url( 'themes.php?page=encre-et-or-elementor' ) );
	exit;
}

function encre_et_or_verifier( $action ) {
	if ( ! current_user_can( 'manage_options' ) ) {
		wp_die( 'Accès refusé.', 403 );
	}
	check_admin_referer( $action );
	if ( ! encre_et_or_elementor() ) {
		encre_et_or_retour( 'error', 'Active d’abord Elementor.' );
	}
}

add_action( 'admin_post_encre_et_or_zones', function () {
	encre_et_or_verifier( 'encre_et_or_zones' );
	$lu = function ( $nom, $type ) {
		$id = isset( $_POST[ $nom ] ) ? (int) $_POST[ $nom ] : 0; // phpcs:ignore
		return $id && in_array( $id, wp_list_pluck( encre_et_or_faits( $type ), 'ID' ), true ) ? $id : 0;
	};
	update_option( 'encre_et_or_elementor', array( 'header' => $lu( 'header', 'elementor_library' ), 'footer' => $lu( 'footer', 'elementor_library' ) ) );

	$actuel = (int) get_option( 'page_on_front' );
	$voulu  = $lu( 'accueil', 'page' );
	if ( $voulu && $voulu !== $actuel ) {
		if ( ! encre_et_or_page_elementor( $actuel ) ) {
			update_option( 'encre_et_or_accueil_theme', $actuel );
		}
		wp_update_post( array( 'ID' => $voulu, 'post_status' => 'publish' ) );
		update_option( 'show_on_front', 'page' );
		update_option( 'page_on_front', $voulu );
	} elseif ( ! $voulu && encre_et_or_page_elementor( $actuel ) ) {
		$theme = (int) get_option( 'encre_et_or_accueil_theme' );
		if ( ! $theme || 'publish' !== get_post_status( $theme ) || encre_et_or_page_elementor( $theme ) ) {
			encre_et_or_retour( 'warning', 'L’en-tête et le bas de page sont enregistrés. Pour revenir à l’accueil du thème, choisis une page qui n’est pas faite avec Elementor dans Réglages > Lecture.' );
		}
		update_option( 'page_on_front', $theme );
	}
	encre_et_or_retour( 'success', 'C’est enregistré. Si tu utilises un cache, vide-le pour voir le changement.' );
} );

/* ---------- Copies modifiables du design ---------- */

function encre_et_or_element( $type, $reglages, $enfants = array() ) {
	$e = array( 'id' => substr( md5( wp_generate_uuid4() ), 0, 7 ), 'settings' => $reglages, 'elements' => $enfants, 'isInner' => false );
	return 'container' === $type ? $e + array( 'elType' => 'container' ) : $e + array( 'elType' => 'widget', 'widgetType' => $type );
}

function encre_et_or_espace( $haut, $cote ) {
	return array( 'unit' => 'px', 'top' => (string) $haut, 'right' => (string) $cote, 'bottom' => (string) $haut, 'left' => (string) $cote, 'isLinked' => false );
}

function encre_et_or_contenus() {
	$bande = array( 'content_width' => 'boxed', 'boxed_width' => array( 'unit' => 'px', 'size' => 1200 ), 'background_background' => 'classic', 'background_color' => '#231c30' );
	$ecart = function ( $n ) {
		return array( 'unit' => 'px', 'size' => $n, 'column' => (string) $n, 'row' => (string) $n, 'isLinked' => true );
	};
	$large = function ( $n ) {
		return array( 'unit' => '%', 'size' => $n );
	};
	return array(
		'header' => array( 'Encre et Or : en-tête', array(
			encre_et_or_element( 'container', $bande + array( 'flex_direction' => 'row', 'flex_direction_mobile' => 'row', 'flex_wrap' => 'nowrap', 'flex_justify_content' => 'space-between', 'flex_align_items' => 'center', 'padding' => encre_et_or_espace( 14, 20 ), 'border_border' => 'solid', 'border_width' => array( 'unit' => 'px', 'top' => '0', 'right' => '0', 'bottom' => '4', 'left' => '0', 'isLinked' => false ), 'border_color' => '#d9aa45' ), array(
				encre_et_or_element( 'encre-nom', array() ),
				encre_et_or_element( 'encre-menu', array() ),
			) ),
		) ),
		'footer' => array( 'Encre et Or : bas de page', array(
			encre_et_or_element( 'container', $bande + array( 'flex_direction' => 'column', 'flex_gap' => $ecart( 8 ), 'padding' => encre_et_or_espace( 26, 20 ) ), array(
				encre_et_or_element( 'encre-pied', array() ),
				encre_et_or_element( 'text-editor', array( 'editor' => '<p>Site gratuit, ni publié, ni approuvé, ni sponsorisé par Disney ou Ravensburger. Disney Lorcana et ses images appartiennent à leurs propriétaires. Site officiel : <a style="color: inherit;" href="https://www.disneylorcana.com/">disneylorcana.com</a>.</p>', 'align' => 'center', 'text_color' => '#c9c4d3', 'typography_typography' => 'custom', 'typography_font_size' => array( 'unit' => 'px', 'size' => 14 ) ) ),
			) ),
		) ),
		'accueil' => array( 'Accueil avec Elementor', array(
			encre_et_or_element( 'container', array( 'content_width' => 'boxed', 'boxed_width' => array( 'unit' => 'px', 'size' => 1200 ), 'flex_direction' => 'row', 'flex_direction_tablet' => 'column', 'flex_wrap' => 'nowrap', 'flex_gap' => $ecart( 50 ), 'padding' => encre_et_or_espace( 32, 20 ) ), array(
				array( 'isInner' => true ) + encre_et_or_element( 'container', array( 'content_width' => 'full', 'width' => $large( 72 ), 'width_tablet' => $large( 100 ), 'flex_gap' => $ecart( 28 ), 'padding' => encre_et_or_espace( 0, 0 ) ), array(
					encre_et_or_element( 'encre-articles', array( 'presentation' => 'grand', 'nombre' => 1, 'sauter' => 0 ) ),
					encre_et_or_element( 'encre-articles', array( 'presentation' => 'liste', 'nombre' => 5, 'sauter' => 1, 'lien' => 'yes' ) ),
				) ),
				array( 'isInner' => true ) + encre_et_or_element( 'container', array( 'content_width' => 'full', 'width' => $large( 28 ), 'width_tablet' => $large( 100 ), 'flex_gap' => $ecart( 40 ), 'padding' => encre_et_or_espace( 0, 0 ) ), array(
					encre_et_or_element( 'encre-accueil-tournois', array() ),
					encre_et_or_element( 'encre-cartes-vedettes', array() ),
				) ),
			) ),
			encre_et_or_element( 'container', array( 'content_width' => 'boxed', 'boxed_width' => array( 'unit' => 'px', 'size' => 1200 ), 'padding' => encre_et_or_espace( 32, 20 ) ), array(
				encre_et_or_element( 'encre-chapitres', array() ),
			) ),
		) ),
	);
}

add_action( 'admin_post_encre_et_or_modeles', function () {
	encre_et_or_verifier( 'encre_et_or_modeles' );
	$ids   = get_option( 'encre_et_or_modeles', array() );
	$crees = 0;
	foreach ( encre_et_or_contenus() as $cle => $m ) {
		if ( ! empty( $ids[ $cle ] ) && in_array( get_post_status( $ids[ $cle ] ), array( 'publish', 'draft', 'pending', 'private' ), true ) ) {
			continue;
		}
		$page = 'accueil' === $cle;
		$doc  = \Elementor\Plugin::$instance->documents->create( $page ? 'wp-page' : 'page', array( 'post_title' => $m[0], 'post_status' => $page ? 'draft' : 'publish', 'post_type' => $page ? 'page' : 'elementor_library' ) );
		if ( is_wp_error( $doc ) ) {
			encre_et_or_retour( 'error', 'Elementor n’a pas pu créer « ' . $m[0] . ' » : ' . $doc->get_error_message() );
		}
		$doc->set_is_built_with_elementor( true );
		$doc->save( array( 'elements' => $m[1], 'settings' => array( 'post_status' => $page ? 'draft' : 'publish' ) ) );
		$ids[ $cle ] = $doc->get_main_id();
		update_option( 'encre_et_or_modeles', $ids );
		$crees++;
	}
	// Les couleurs et polices du thème restent la base. Google Fonts enverrait l'adresse IP des visiteurs à Google.
	if ( false === get_option( 'encre_et_or_elementor' ) ) {
		update_option( 'elementor_disable_color_schemes', 'yes' );
		update_option( 'elementor_disable_typography_schemes', 'yes' );
		update_option( 'elementor_google_font', '0' );
		update_option( 'encre_et_or_elementor', array( 'header' => 0, 'footer' => 0 ) );
	}
	encre_et_or_retour( 'success', $crees ? 'Modèles créés. Modifie-les avec Elementor, puis choisis-les ci-dessous.' : 'Les modèles existent déjà.' );
} );
