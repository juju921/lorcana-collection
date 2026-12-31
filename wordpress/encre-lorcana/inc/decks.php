<?php
/** Decks : lecture des listes, page « Decks et méta », boutons de copie. */

defined( 'ABSPATH' ) || exit;

/** « 4x10-56 3x14-22 » => [ [4, '10-56'], [3, '14-22'] ]. */
function encre_deck_liste( $texte ) {
	preg_match_all( '/(\d{1,2})x(\w+)-(\w+)/', (string) $texte, $m, PREG_SET_ORDER );
	return array_map( function ( $l ) {
		return array( (int) $l[1], $l[2] . '-' . $l[3] );
	}, array_slice( $m, 0, 100 ) );
}

/** Cartes du catalogue par référence « chapitre-numéro ». */
function encre_cartes_par_ref( $refs ) {
	global $wpdb;
	$cartes = array();
	foreach ( array_chunk( array_values( array_unique( $refs ) ), 100 ) as $lot ) {
		$val = array();
		foreach ( $lot as $r ) {
			list( $set, $numero ) = explode( '-', $r, 2 );
			array_push( $val, $set, $numero );
		}
		$ou = implode( ' OR ', array_fill( 0, count( $lot ), '(set_code = %s AND numero = %s)' ) );
		foreach ( $wpdb->get_col( $wpdb->prepare( 'SELECT donnees FROM ' . encre_cartes_table() . " WHERE $ou", $val ) ) as $brut ) {
			$c = json_decode( $brut, true );
			$cartes[ $c['set'] . '-' . $c['numero'] ] = $c;
		}
	}
	return $cartes;
}

function encre_nom_complet( $c ) {
	return $c['nom'] . ( $c['version'] ? ' - ' . $c['version'] : '' );
}

/** Deux boutons : la liste en français et en anglais, une carte par ligne. */
function encre_deck_copier( $liste, $cartes ) {
	$fr = array();
	$en = array();
	foreach ( $liste as $l ) {
		if ( ! isset( $cartes[ $l[1] ] ) ) {
			return ''; // Une liste incomplète ne doit pas être copiée.
		}
		$fr[] = $l[0] . ' ' . encre_nom_complet( $cartes[ $l[1] ] );
		$en[] = $l[0] . ' ' . $cartes[ $l[1] ]['nom_en'];
	}
	wp_enqueue_script( 'encre-copier' );
	return '<p class="encre-copier"><button type="button" class="encre-bouton encre-bouton--vide" data-copier="' . esc_attr( implode( "\n", $fr ) ) . '">Copier la liste</button>'
		. '<button type="button" class="encre-bouton encre-bouton--vide" data-copier="' . esc_attr( implode( "\n", $en ) ) . '">Copier en anglais</button><span role="status"></span>' . encre_cardnexus_deck( $liste, $cartes ) . '</p>';
}

/** « 1. Jared Shorter, Ambre/Améthyste Midrange » => joueur, place, style. Les encres sont lues dans les cartes. */
function encre_deck_titre( $titre, $top8 ) {
	$place = '';
	if ( preg_match( '/^(\d+)\.\s*(.+)$/u', $titre, $m ) ) {
		$place = '1' === $m[1] ? 'Vainqueur' : $m[1] . 'e place';
		$titre = $m[2];
	}
	$bouts  = array_map( 'trim', explode( ',', $titre ) );
	$joueur = array_shift( $bouts );
	$style  = '';
	$format = 'Core';
	foreach ( $bouts as $b ) {
		if ( in_array( $b, array( 'Core', 'Infinity' ), true ) ) {
			$format = $b;
		} elseif ( preg_match( '#^(Ambre|Améthyste|Émeraude|Rubis|Saphir|Acier)\b(?:/\p{Lu}[\p{L}]+)?\s*(.*)$#u', $b, $m ) ) {
			$style = $m[2];
		} else {
			$place = mb_strtoupper( mb_substr( $b, 0, 1 ) ) . mb_substr( $b, 1 );
		}
	}
	return array( 'joueur' => $joueur, 'place' => $place ? $place : ( $top8 ? 'Top 8' : '' ), 'style' => $style, 'format' => $format );
}

/**
 * Tous les decks des articles publiés, du plus récent au plus ancien.
 * Un nouvel article avec [encre-deck] arrive donc tout seul sur la page.
 */
function encre_decks() {
	global $wpdb;
	$ou    = "post_type = 'post' AND post_status = 'publish' AND post_password = '' AND post_content LIKE '%[encre-deck %'";
	$trace = $wpdb->get_row( "SELECT COUNT(*) AS n, MAX(post_modified) AS m FROM $wpdb->posts WHERE $ou" );
	$marque = md5( $trace->n . $trace->m . encre_cartes_etat()['index'] . encre_cartes_etat()['date_prix'] . ENCRE_VERSION . get_option( 'permalink_structure' ) . home_url() );
	$garde  = get_transient( 'encre_decks' );
	if ( is_array( $garde ) && $garde['marque'] === $marque ) {
		return $garde;
	}
	$decks = array();
	$refs  = array();
	$rang  = 0;
	foreach ( $wpdb->get_results( "SELECT ID, post_title, post_name, post_date, post_content FROM $wpdb->posts WHERE $ou ORDER BY post_date DESC LIMIT 200" ) as $p ) {
		$titre   = html_entity_decode( $p->post_title, ENT_QUOTES, 'UTF-8' );
		$tournoi = trim( preg_split( '/\s*:\s*/u', $titre )[0] );
		preg_match_all( '/' . get_shortcode_regex( array( 'encre-deck' ) ) . '/', $p->post_content, $codes, PREG_SET_ORDER );
		foreach ( $codes as $code ) {
			$a     = shortcode_atts( array( 'titre' => '', 'liste' => '', 'tournoi' => $tournoi, 'compter' => 'oui' ), shortcode_parse_atts( $code[3] ) );
			$liste = encre_deck_liste( $a['liste'] );
			if ( ! $liste || '' === $a['titre'] || 'non' === $a['compter'] ) { // Les listes des guides ne sont pas des résultats.
				continue;
			}
			$refs    = array_merge( $refs, array_column( $liste, 1 ) );
			$decks[] = encre_deck_titre( $a['titre'], false !== strpos( $p->post_name, 'top-8' ) ) + array(
				'tournoi' => $a['tournoi'],
				'date'    => substr( $p->post_date, 0, 10 ),
				'url'     => get_permalink( $p->ID ) . '#' . sanitize_title( $a['titre'] ),
				'liste'   => $liste,
				'rang'    => $rang++,
			);
		}
	}
	$cartes = encre_cartes_par_ref( $refs );
	// Une carte rééditée est jouable en Core si l'une de ses éditions l'est.
	$jouables = array();
	foreach ( $wpdb->get_col( 'SELECT donnees FROM ' . encre_cartes_table() . " WHERE donnees LIKE '%\"core\":\"legal\"%'" ) as $brut ) {
		$jouables[ json_decode( $brut, true )['nom_en'] ] = true;
	}
	$utiles = array();
	foreach ( $decks as $i => $d ) {
		$encres = array();
		$prix   = 0;
		$total  = 0;
		$core   = 'Core' === $d['format'];
		foreach ( $d['liste'] as $l ) {
			$total += $l[0];
			$c      = isset( $cartes[ $l[1] ] ) ? $cartes[ $l[1] ] : null;
			$prix   = null === $prix || ! $c || ! $c['prix'] ? null : $prix + $l[0] * $c['prix'];
			$core   = $core && $c && isset( $jouables[ $c['nom_en'] ] );
			if ( $c ) {
				$encres = array_merge( $encres, $c['encres'] );
				$utiles[ $l[1] ] = array( 'nom' => $c['nom'], 'version' => $c['version'], 'nom_en' => $c['nom_en'], 'slug' => $c['slug'], 'encres' => $c['encres'], 'prix' => $c['prix'], 'cm' => $c['cm'], 'image' => $c['image']['small'] );
			}
		}
		$decks[ $i ] += array( 'encres' => array_values( array_intersect( array_keys( encre_encres() ), $encres ) ), 'prix' => $prix, 'total' => $total, 'core' => $core );
	}
	$garde = array( 'marque' => $marque, 'decks' => $decks, 'cartes' => $utiles );
	set_transient( 'encre_decks', $garde, WEEK_IN_SECONDS );
	return $garde;
}

function encre_deck_encres( $encres ) {
	$noms = encre_encres();
	return implode( ' et ', array_map( function ( $e ) use ( $noms ) {
		return $noms[ $e ][0];
	}, $encres ) );
}

function encre_mini( $c ) {
	return '<span class="encre-mini" style="' . esc_attr( encre_fond_carte( $c['encres'] ) ) . '">'
		. ( encre_images_actives() && $c['image'] ? '<img src="' . esc_url( $c['image'] ) . '" alt="" loading="lazy" onerror="this.remove()">' : '' ) . '</span>';
}

function encre_bloc_decks() {
	$tout   = encre_decks();
	$cartes = $tout['cartes'];
	if ( ! $tout['decks'] ) {
		return '<p class="encre-vide">Aucun deck pour l’instant. Les listes arrivent avec les articles sur les tournois.</p>';
	}
	wp_enqueue_script( 'encre-decks' );
	$noms     = encre_encres();
	$tournois = array_values( array_unique( array_column( $tout['decks'], 'tournoi' ) ) );
	$donnees  = array( 'encres' => $noms, 'cartes' => array(), 'decks' => array() );
	foreach ( $tout['decks'] as $d ) {
		$donnees['decks'][] = array( 'encres' => $d['encres'], 'cartes' => array_values( array_unique( array_column( $d['liste'], 1 ) ) ) );
	}
	foreach ( $cartes as $ref => $c ) {
		$donnees['cartes'][ $ref ] = array( $c['nom_en'], $c['nom'], $c['version'], encre_carte_url( $c['slug'] ), encre_images_actives() ? $c['image'] : '', encre_fond_carte( $c['encres'] ) );
	}
	ob_start();
	?>
	<div class="encre-decks">
		<form class="encre-filtres" aria-label="Filtrer les decks">
			<fieldset class="encre-onglets">
				<legend class="encre-sr">Format</legend>
				<label><input type="radio" name="format" value="" checked><span>Tous</span></label>
				<label><input type="radio" name="format" value="core"><span>Jouables en Core</span></label>
				<label><input type="radio" name="format" value="infinity"><span>Infinity</span></label>
			</fieldset>
			<fieldset class="encre-puces">
				<legend class="encre-sr">Encres du deck</legend>
				<?php foreach ( $noms as $cle => $e ) : ?>
					<label style="--t:<?php echo esc_attr( $e[1] ); ?>"><input type="checkbox" name="encre" value="<?php echo esc_attr( $cle ); ?>"><span><?php echo encre_hexagone( 'currentColor' ) . esc_html( $e[0] ); ?></span></label>
				<?php endforeach; ?>
			</fieldset>
			<label class="encre-selecteur"><span class="encre-sr">Tournoi</span><select name="tournoi" id="encre-deck-tournoi"><option value="">Tous les tournois</option>
				<?php foreach ( $tournois as $t ) : ?>
					<option><?php echo esc_html( $t ); ?></option>
				<?php endforeach; ?>
			</select></label>
			<label class="encre-selecteur"><span class="encre-sr">Budget</span><select name="budget" id="encre-deck-budget"><option value="">Tous les prix</option><option value="50">Moins de 50 €</option><option value="100">Moins de 100 €</option><option value="200">Moins de 200 €</option></select></label>
			<label class="encre-selecteur"><span class="encre-sr">Trier</span><select name="tri" id="encre-deck-tri"><option value="">Plus récents</option><option value="prix">Moins chers</option></select></label>
		</form>
		<p class="encre-compte" role="status"><?php echo count( $tout['decks'] ); ?> decks</p>
		<div class="encre-meta" hidden>
			<section><h2>Les encres jouées</h2><ol class="encre-barres"></ol></section>
			<section><h2>Les cartes les plus vues</h2><ol class="encre-plus-vues"></ol></section>
		</div>
		<?php echo encre_guides_liste(); // Déjà échappé. ?>
		<h2>Les decks</h2>
		<ol class="encre-liste-decks">
			<?php foreach ( $tout['decks'] as $i => $d ) : ?>
				<?php
				$vues = array_intersect_key( $cartes, array_flip( array_column( $d['liste'], 1 ) ) );
				uasort( $vues, function ( $a, $b ) {
					return (float) $b['prix'] <=> (float) $a['prix'];
				} );
				list( $annee, $mois ) = explode( '-', $d['date'] );
				?>
				<li class="encre-ligne-deck" data-i="<?php echo (int) $i; ?>" data-format="<?php echo esc_attr( strtolower( $d['format'] ) ); ?>" data-core="<?php echo $d['core'] ? 1 : 0; ?>" data-tournoi="<?php echo esc_attr( $d['tournoi'] ); ?>" data-prix="<?php echo esc_attr( null === $d['prix'] ? '' : round( $d['prix'], 2 ) ); ?>">
					<div class="encre-deck-minis" aria-hidden="true"><?php echo implode( '', array_map( 'encre_mini', array_slice( $vues, 0, 4 ) ) ); // Déjà échappé. ?></div>
					<div class="encre-quoi">
						<h3><a href="<?php echo esc_url( $d['url'] ); ?>"><?php echo esc_html( $d['joueur'] ); ?></a></h3>
						<p><?php
						foreach ( $d['encres'] as $e ) {
							echo encre_hexagone( $noms[ $e ][1] ); // Déjà échappé.
						}
						echo esc_html( encre_deck_encres( $d['encres'] ) . ( $d['style'] ? ', ' . $d['style'] : '' ) );
						?></p>
						<p class="encre-ou"><?php echo esc_html( ( $d['place'] ? $d['place'] . ', ' : '' ) . $d['tournoi'] . ( preg_match( '/20\d\d$/', $d['tournoi'] ) ? '' : ' (' . $annee . ')' ) . ( 'Infinity' === $d['format'] ? ', format Infinity' : '' ) ); ?></p>
					</div>
					<p class="encre-deck-prix"><b><?php echo esc_html( null === $d['prix'] ? 'n.c.' : number_format( $d['prix'], 0, ',', ' ' ) . ' €' ); ?></b><?php echo $d['core'] ? '<span>Jouable en Core</span>' : ''; ?></p>
					<?php echo encre_deck_copier( $d['liste'], $cartes ); // Déjà échappé. ?>
				</li>
			<?php endforeach; ?>
		</ol>
		<p class="encre-vide" hidden>Aucun deck ne correspond à ces filtres. <button type="button" class="encre-lien">Tout afficher</button></p>
		<p class="encre-source">Ces chiffres comptent les decks publiés sur ce site, pas tous ceux des tournois. Le prix est celui du deck complet, à la tendance Cardmarket du jour. « Jouable en Core » veut dire que toutes les cartes sont autorisées aujourd’hui. La liste en anglais sert aux applis de deck. La source de chaque liste est dans son article.</p>
		<script type="application/json"><?php echo wp_json_encode( $donnees, JSON_HEX_TAG | JSON_HEX_AMP | JSON_UNESCAPED_UNICODE ); ?></script>
	</div>
	<?php
	return ob_get_clean();
}

/** L'accueil ne montre pas les articles des rubriques Decks et Guides : ils sont sur la page Decks et dans Nouveautés. */
add_filter( 'query_loop_block_query_vars', function ( $requete ) {
	if ( is_front_page() && isset( $requete['post_type'] ) && 'post' === $requete['post_type'] ) {
		$requete['tax_query']   = isset( $requete['tax_query'] ) ? (array) $requete['tax_query'] : array();
		$requete['tax_query'][] = array( 'taxonomy' => 'category', 'field' => 'slug', 'terms' => array( 'decks', 'guides' ), 'operator' => 'NOT IN' );
	}
	return $requete;
} );
