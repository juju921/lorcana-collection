<?php
/** Image d'un article tirée de l'illustration d'une carte. Une image mise en avant choisie à la main passe toujours avant. */

defined( 'ABSPATH' ) || exit;

/** « 13-106 » ou « 13-106 20 » (hauteur du cadrage, en % de la carte) : la carte et son cadrage. */
function encre_couverture( $ref ) {
	global $wpdb;
	if ( ! preg_match( '/^([\w]+)-([\w]+)(?:\s+(\d{1,2}))?$/', trim( (string) $ref ), $m ) ) {
		return null;
	}
	$brut = $wpdb->get_var( $wpdb->prepare( 'SELECT donnees FROM ' . encre_cartes_table() . ' WHERE set_code = %s AND numero = %s', $m[1], $m[2] ) );
	$c    = $brut ? json_decode( $brut, true ) : null;
	return $c && $c['image']['normal'] ? array( 'carte' => $c, 'haut' => isset( $m[3] ) ? min( 60, (int) $m[3] ) : 15 ) : null;
}

add_filter( 'render_block_core/post-featured-image', function ( $html, $bloc, $instance ) {
	$id = isset( $instance->context['postId'] ) ? (int) $instance->context['postId'] : 0;
	if ( 'post' !== get_post_type( $id ) ) {
		return $html;
	}
	// L'ancien dessin posé par l'installation ne compte pas comme un choix.
	$image = (int) get_post_thumbnail_id( $id );
	if ( $image && $image !== (int) get_post_meta( $id, '_encre_image', true ) ) {
		return $html;
	}
	$ref  = trim( (string) get_post_meta( $id, '_encre_couverture', true ) );
	$lien = ! empty( $bloc['attrs']['isLink'] );
	// « officielle:2026/09/image.webp » : une illustration du site officiel, déjà au bon format.
	if ( encre_images_actives() && preg_match( '#^officielle:([\w./-]+\.(?:webp|png|jpg))$#', $ref, $m ) ) {
		wp_enqueue_style( 'encre' );
		$img = encre_photo( $m[1], $lien ? '' : 'Illustration officielle : ' . get_the_title( $id ), $lien ? 900 : 1400 );
		return $lien
			? '<figure class="wp-block-post-featured-image encre-couverture encre-couverture--officielle encre-photo"><a href="' . esc_url( get_permalink( $id ) ) . '" tabindex="-1" aria-hidden="true">' . $img . '</a></figure>'
			: '<figure class="wp-block-post-featured-image encre-couverture encre-couverture--article encre-couverture--officielle encre-photo"><div>' . $img . '</div><figcaption>Illustration : Ravensburger. © Disney</figcaption></figure>';
	}
	$v = encre_images_actives() ? encre_couverture( $ref ) : null;
	if ( ! $v ) {
		return '';
	}
	wp_enqueue_style( 'encre' );
	$c      = $v['carte'];
	$nom    = $c['nom'] . ( $c['version'] ? ', ' . $c['version'] : '' );
	$petite = $lien && 'large' !== ( isset( $bloc['attrs']['sizeSlug'] ) ? $bloc['attrs']['sizeSlug'] : '' );
	$src    = $petite ? $c['image']['normal'] : str_replace( '/digital/normal/', '/digital/large/', $c['image']['normal'] );
	$img    = '<img src="' . esc_url( $src ) . '" alt="' . ( $lien ? '' : esc_attr( 'Illustration de la carte ' . $nom ) ) . '" style="--haut:' . (int) $v['haut'] . '%"' . ( $petite ? ' loading="lazy"' : '' ) . ' onerror="this.closest(\'figure\').remove()">';
	if ( $lien ) {
		return '<figure class="wp-block-post-featured-image encre-couverture"><a href="' . esc_url( get_permalink( $id ) ) . '" tabindex="-1" aria-hidden="true">' . $img . '</a></figure>';
	}
	return '<figure class="wp-block-post-featured-image encre-couverture encre-couverture--article"><div>' . $img . '</div><figcaption>Illustration de la carte <a href="' . esc_url( encre_carte_url( $c['slug'] ) ) . '">' . esc_html( $nom ) . '</a>. © Disney</figcaption></figure>';
}, 10, 3 );

/* Choix de la carte dans l'éditeur d'article. */
add_action( 'add_meta_boxes_post', function () {
	add_meta_box( 'encre-couverture', 'Image tirée d’une carte', function ( $post ) {
		wp_nonce_field( 'encre_couverture', 'encre_couverture_jeton' );
		echo '<p><label for="encre-couverture-ref">Chapitre et numéro de la carte</label></p>'
			. '<p><input type="text" id="encre-couverture-ref" name="encre_couverture" class="widefat" placeholder="13-106" value="' . esc_attr( get_post_meta( $post->ID, '_encre_couverture', true ) ) . '"></p>'
			. '<p class="description">L’illustration de cette carte sert d’image à l’article. Si tu choisis une image mise en avant, c’est elle qui s’affiche.</p>';
	}, 'post', 'side' );
} );

add_action( 'save_post_post', function ( $id ) {
	if ( ! isset( $_POST['encre_couverture_jeton'], $_POST['encre_couverture'] ) || ! wp_verify_nonce( sanitize_key( $_POST['encre_couverture_jeton'] ), 'encre_couverture' ) || ! current_user_can( 'edit_post', $id ) ) {
		return;
	}
	update_post_meta( $id, '_encre_couverture', sanitize_text_field( wp_unslash( $_POST['encre_couverture'] ) ) );
} );

/** Articles de départ déjà en ligne : la mise à jour leur donne leur carte sans rien avoir à cliquer. */
add_action( 'admin_init', function () {
	if ( get_option( 'encre_couvertures' ) || ! get_option( 'encre_pages' ) ) {
		return;
	}
	foreach ( json_decode( file_get_contents( ENCRE_DOSSIER . 'data/articles.json' ), true ) as $a ) {
		$id = encre_deja_la( 'article-' . $a['cle'] );
		if ( $id && ! metadata_exists( 'post', $id, '_encre_couverture' ) ) {
			update_post_meta( $id, '_encre_couverture', $a['couverture'] );
		}
	}
	update_option( 'encre_couvertures', 1 );
} );
