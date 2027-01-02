<?php
/** Logo de l'en-tête : un des trois logos du thème, une image de la médiathèque, ou le nom du site. */

defined( 'ABSPATH' ) || exit;

function encre_et_or_logos() {
	return array( 'a' => 'La plume', 'b' => 'Le grimoire-journal', 'c' => 'Les six encres' );
}

/** Choix en cours : a, b, c, image ou texte. */
function encre_et_or_logo_choix() {
	$choix = get_option( 'encre_et_or_logo', 'b' );
	if ( 'image' === $choix && ! wp_attachment_is_image( (int) get_option( 'encre_et_or_logo_image' ) ) ) {
		return 'texte';
	}
	return isset( encre_et_or_logos()[ $choix ] ) || in_array( $choix, array( 'image', 'texte' ), true ) ? $choix : 'b';
}

/** Logo ou nom du site, avec le lien vers l'accueil. */
function encre_et_or_nom() {
	$choix = encre_et_or_logo_choix();
	$nom   = get_bloginfo( 'name' );
	if ( 'texte' === $choix ) {
		$dedans = esc_html( $nom );
	} elseif ( 'image' === $choix ) {
		$dedans = wp_get_attachment_image( (int) get_option( 'encre_et_or_logo_image' ), 'medium_large', false, array( 'alt' => $nom, 'loading' => 'eager', 'sizes' => '260px' ) );
	} else {
		$dedans = '<img src="' . esc_url( get_theme_file_uri( 'assets/logo-' . $choix . '.svg' ) ) . '" alt="' . esc_attr( $nom ) . '" width="415" height="100">';
	}
	return '<a class="' . ( 'texte' === $choix ? 'eo-nom' : 'eo-logo' ) . '" href="' . esc_url( home_url( '/' ) ) . '" rel="home">' . $dedans . '</a>';
}

/** Remplace le bloc « Titre du site », même si l'en-tête a été modifié dans l'éditeur. */
add_filter( 'render_block_core/site-title', function ( $html ) {
	return 'texte' === encre_et_or_logo_choix() ? $html : encre_et_or_nom();
} );

/* ---------- Apparence > Logo ---------- */

add_action( 'admin_menu', function () {
	$page = add_theme_page( 'Logo', 'Logo', 'manage_options', 'encre-et-or-logo', 'encre_et_or_page_logo' );
	add_action( 'load-' . $page, function () {
		add_action( 'admin_enqueue_scripts', 'wp_enqueue_media' );
	} );
} );

function encre_et_or_page_logo() {
	$choix = encre_et_or_logo_choix();
	$image = (int) get_option( 'encre_et_or_logo_image' );
	$fond  = 'display:flex;align-items:center;justify-content:center;width:240px;height:80px;background:#231c30;color:#fff;font-size:22px;font-weight:700';
	?>
	<div class="wrap">
		<h1>Logo</h1>
		<?php if ( isset( $_GET['ok'] ) ) : // phpcs:ignore ?><div class="notice notice-success"><p>C’est enregistré. Si tu utilises un cache, vide-le pour voir le changement.</p></div><?php endif; ?>
		<p>Choisis ce qui s’affiche en haut du site, à gauche du menu.</p>
		<form method="post" action="<?php echo esc_url( admin_url( 'admin-post.php' ) ); ?>">
			<input type="hidden" name="action" value="encre_et_or_logo"><?php wp_nonce_field( 'encre_et_or_logo' ); ?>
			<input type="hidden" name="image" id="eo-image" value="<?php echo (int) $image; ?>">
			<div style="display:flex;flex-wrap:wrap;gap:20px;margin:20px 0">
				<?php foreach ( encre_et_or_logos() as $cle => $titre ) : ?>
					<label><span style="<?php echo esc_attr( $fond ); ?>"><img src="<?php echo esc_url( get_theme_file_uri( 'assets/logo-' . $cle . '.svg' ) ); ?>" alt="" width="183" height="44"></span><br><input type="radio" name="logo" value="<?php echo esc_attr( $cle ); ?>"<?php checked( $choix, $cle ); ?>> <?php echo esc_html( $titre ); ?></label>
				<?php endforeach; ?>
				<label><span style="<?php echo esc_attr( $fond ); ?>"><?php echo esc_html( get_bloginfo( 'name' ) ); ?></span><br><input type="radio" name="logo" value="texte"<?php checked( $choix, 'texte' ); ?>> Le nom du site</label>
				<div><label><span id="eo-apercu" style="<?php echo esc_attr( $fond ); ?>"><?php echo $image ? wp_get_attachment_image( $image, 'medium', false, array( 'style' => 'max-width:200px;max-height:60px;width:auto;height:auto' ) ) : ''; ?></span><br><input type="radio" name="logo" value="image" id="eo-choix-image"<?php checked( $choix, 'image' ); ?>> Mon image</label><br><button type="button" class="button" id="eo-choisir" style="margin-top:8px">Choisir une image</button></div>
			</div>
			<p>Pour ton image, prends un PNG ou un WebP à fond transparent, lisible sur un fond sombre.</p>
			<?php submit_button( 'Enregistrer' ); ?>
		</form>
	</div>
	<script>
	document.getElementById('eo-choisir').addEventListener('click', () => {
		const cadre = wp.media({ title: 'Logo', library: { type: 'image' }, multiple: false });
		cadre.on('select', () => {
			const i = cadre.state().get('selection').first().toJSON();
			document.getElementById('eo-image').value = i.id;
			document.getElementById('eo-choix-image').checked = true;
			const v = document.createElement('img');
			v.src = i.url; v.alt = ''; v.style.cssText = 'max-width:200px;max-height:60px';
			document.getElementById('eo-apercu').replaceChildren(v);
		});
		cadre.open();
	});
	</script>
	<?php
}

add_action( 'admin_post_encre_et_or_logo', function () {
	if ( ! current_user_can( 'manage_options' ) ) {
		wp_die( 'Accès refusé.', 403 );
	}
	check_admin_referer( 'encre_et_or_logo' );
	$choix = isset( $_POST['logo'] ) ? sanitize_key( $_POST['logo'] ) : 'b';
	$image = isset( $_POST['image'] ) ? (int) $_POST['image'] : 0;
	update_option( 'encre_et_or_logo_image', wp_attachment_is_image( $image ) ? $image : 0 );
	update_option( 'encre_et_or_logo', isset( encre_et_or_logos()[ $choix ] ) || in_array( $choix, array( 'image', 'texte' ), true ) ? $choix : 'b' );
	wp_safe_redirect( admin_url( 'themes.php?page=encre-et-or-logo&ok=1' ) );
	exit;
} );
