<?php
/** Bas de page qui va avec header.php. */

defined( 'ABSPATH' ) || exit;

echo do_blocks( '<!-- wp:template-part {"slug":"footer","tagName":"footer"} /-->' );
?>
</div>
<?php wp_footer(); ?>
</body>
</html>
