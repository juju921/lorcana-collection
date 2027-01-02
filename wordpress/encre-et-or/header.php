<?php
/** En-tête pour les pages qui n'utilisent pas les modèles du thème, comme « Elementor pleine largeur ». */

defined( 'ABSPATH' ) || exit;

// Avant wp_head(), pour que les styles des blocs et d'Elementor soient chargés dans la page.
$encre_et_or_tete = do_blocks( '<!-- wp:template-part {"slug":"header","tagName":"header"} /-->' );
?><!DOCTYPE html>
<html <?php language_attributes(); ?>>
<head>
<meta charset="<?php bloginfo( 'charset' ); ?>">
<meta name="viewport" content="width=device-width, initial-scale=1">
<?php wp_head(); ?>
</head>
<body <?php body_class(); ?>>
<?php wp_body_open(); ?>
<div class="wp-site-blocks">
<?php echo $encre_et_or_tete; // Blocs déjà rendus. ?>
