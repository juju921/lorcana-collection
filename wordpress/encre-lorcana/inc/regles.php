<?php
/** Illustrations de la page Règles : [encre-regle nom="anatomie|table|types|encre|aventure|defi|mots"]. */
defined( 'ABSPATH' ) || exit;

/** Cartes montrées en français : numéro dans le chapitre 14 => nom, encre, visuel du site officiel. */
function encre_regles_cartes() {
	return array(
		'177' => array( 'Raya', '#8a939c', '2026/11/fr_Tauf05Xjsw.png.png' ),
		'171' => array( 'Flash', '#8a939c', '2026/10/fr_n9VxNRjPSG.png.png' ),
		'19'  => array( 'Aurore', '#f0a41c', '2026/11/fr_RVzHUsvm9Y-1.png-1-1.png' ),
		'11'  => array( 'Nick Wilde', '#f0a41c', '2026/10/fr_Eh5zVBr4iF.png-1.png' ),
		'164' => array( 'Recherche intensive', '#0f86b8', '2026/10/fr_b3jfL2zLQj.png.png' ),
		'200' => array( 'Je travaillerai sans trêve', '#8a939c', '2026/11/fr_GcOAzWZdjb.png-1.png' ),
		'101' => array( 'Tour de Pise', '#2b8a3e', '2026/10/fr_8QKkUwtvRk.png.png' ),
		'34'  => array( 'Autorité portuaire', '#f0a41c', '2026/10/fr_l2yIJ8AO2B.png.png' ),
		'15'  => array( 'Clawhauser', '#f0a41c', '2026/10/fr_CmtG7YUbMo.png.png' ),
		'154' => array( 'Judy Hopps', '#0f86b8', '2026/10/fr_f9h3itt8wj.png.webp' ),
	);
}

/** Une carte. Sans image, il reste son nom sur la couleur de son encre. */
function encre_regles_carte( $num, $classe = '', $largeur = 400 ) {
	$c = encre_regles_cartes()[ $num ];
	return '<span class="encre-rc ' . esc_attr( $classe ) . '" style="--a:' . esc_attr( $c[1] ) . '"><b>' . esc_html( $c[0] ) . '</b>'
		. ( encre_images_actives() ? encre_photo( $c[2], '', $largeur ) : '' ) . '</span>';
}

/** Lien vers la fiche de la carte, si elle est dans le catalogue. */
function encre_regles_lien( $num, $contenu ) {
	global $wpdb;
	$slug = $wpdb->get_var( $wpdb->prepare( 'SELECT slug FROM ' . encre_cartes_table() . ' WHERE set_code = %s AND numero = %s', '14', $num ) );
	return $slug ? '<a href="' . esc_url( encre_carte_url( $slug ) ) . '">' . $contenu . '</a>' : $contenu;
}

function encre_regles_anatomie() {
	// Position des repères en pour cent de la carte, à côté de l'élément pour ne pas le cacher.
	$points = array(
		array( 21, 6.5, 'Coût', 'Le nombre d’encres à payer pour jouer la carte. L’anneau doré autour du chiffre est le symbole de l’encrier : la carte peut aussi servir d’encre.' ),
		array( 45, 58, 'Nom et version', 'Deux cartes du même nom mais de versions différentes comptent comme deux cartes différentes dans ton deck.' ),
		array( 77.5, 50.5, 'Force', 'Les dommages que le personnage inflige dans un défi.' ),
		array( 89.5, 50.5, 'Volonté', 'Les dommages qu’il peut recevoir avant d’être banni.' ),
		array( 16, 64.9, 'Encre', 'La couleur de la carte. Ici, l’acier.' ),
		array( 73.5, 64.9, 'Catégories', 'Storyborn, héros, princesse… D’autres cartes s’en servent dans leurs effets.' ),
		array( 81, 77, 'Capacité', 'Ce que la carte sait faire. Son texte passe avant les règles générales.' ),
		array( 91.2, 74.5, 'Lore', 'Un losange vaut 1 éclat de Lore quand le personnage part à l’aventure.' ),
		array( 32, 87.2, 'Texte d’ambiance', 'En italique, sous le trait. Il raconte l’histoire et n’a aucun effet.' ),
		array( 58, 95.6, 'Rareté', 'Le triangle de bronze indique une carte rare.' ),
		array( 39, 96.8, 'Numéro', 'Sa place dans le chapitre, sa langue, puis le chapitre. Ici, la carte 177 du chapitre 14.' ),
	);
	$reperes = '';
	$liste   = '';
	foreach ( $points as $i => $p ) {
		$reperes .= '<span class="encre-repere" style="left:' . $p[0] . '%;top:' . $p[1] . '%">' . ( $i + 1 ) . '</span>';
		$liste   .= '<li><strong>' . esc_html( $p[2] ) . '</strong> ' . esc_html( $p[3] ) . '</li>';
	}
	// Schéma visible seulement si l'image manque.
	$schema = '<svg viewBox="0 0 537 750" aria-hidden="true"><rect width="537" height="750" rx="26" fill="#17131f"/><rect x="26" y="30" width="486" height="370" fill="#5e586b"/><rect x="26" y="394" width="486" height="80" fill="#8a939c"/><rect x="26" y="474" width="486" height="25" fill="#454b52"/><rect x="26" y="499" width="486" height="194" fill="#f1dcae"/>'
		. '<circle cx="57" cy="62" r="41" fill="#d9b56d"/><path d="M57 30l28 16v32l-28 16-28-16V46z" fill="#17131f"/><circle cx="416" cy="436" r="28" fill="#fff"/><path d="M451 408h56v30q-4 26-28 38-24-12-28-38z" fill="#fff"/><path d="M47 472l13 7v15l-13 7-13-7v-15z" fill="#fff"/><path d="M490 582l13 20-13 20-13-20z" fill="#17131f"/><path d="M268 702l18 27h-36z" fill="#c9783a"/>'
		. '<g font-family="sans-serif" font-weight="700" text-anchor="middle"><text x="57" y="74" font-size="34" fill="#fff">1</text><text x="416" y="448" font-size="34">2</text><text x="479" y="448" font-size="34">1</text><text x="70" y="438" font-size="34" fill="#fff">RAYA</text></g><g fill="#6b5a3a"><path d="M34 535h380v10H34zM34 562h340v10H34zM34 620h400v7H34zM34 645h110v7H34z"/></g><path d="M26 717h110v9H26z" fill="#fff"/></svg>';
	return '<figure class="encre-anatomie alignwide"><div class="encre-anatomie-carte"><div class="encre-anatomie-face">' . $schema
		. ( encre_images_actives() ? encre_photo( encre_regles_cartes()['177'][2], 'La carte Raya, Exploratrice déterminée, avec onze repères numérotés', 537 ) : '' )
		. '<span aria-hidden="true">' . $reperes . '</span></div></div><ol>' . $liste . '</ol></figure>';
}

function encre_regles_table() {
	$dos = function ( $n, $classe = '' ) {
		return '<span class="encre-tas ' . $classe . '" aria-hidden="true">' . str_repeat( '<i></i>', $n ) . '</span>';
	};
	return '<figure class="encre-table"><div class="encre-table-tapis">'
		. '<div class="encre-zone encre-zone--jeu"><strong>Zone de jeu</strong><span>Tes personnages, tes objets et tes lieux</span>' . $dos( 4, 'encre-tas--jeu' ) . '</div>'
		. '<div class="encre-zone encre-zone--pioche"><strong>Pioche</strong><span>Face cachée</span>' . $dos( 1 ) . '</div>'
		. '<div class="encre-zone encre-zone--encrier"><strong>Encrier</strong><span>Tes encres, face cachée</span>' . $dos( 5, 'encre-tas--encre' ) . '</div>'
		. '<div class="encre-zone encre-zone--defausse"><strong>Défausse</strong><span>Face visible</span>' . $dos( 1, 'encre-tas--face' ) . '</div>'
		. '</div><figcaption>Une façon d’installer ton côté de la table. Garde ton compteur de Lore à portée de main.</figcaption></figure>';
}

function encre_regles_types() {
	$html = '';
	foreach ( array( '177' => 'Personnage', '164' => 'Action', '200' => 'Chanson', '101' => 'Objet', '34' => 'Lieu' ) as $num => $type ) {
		$html .= '<li>' . encre_regles_lien( $num, encre_regles_carte( $num ) . '<strong>' . $type . '</strong>' ) . '</li>';
	}
	return '<figure class="encre-types alignwide"><ul>' . $html . '</ul><figcaption>Le type est écrit au milieu de la carte. Un lieu se joue à l’horizontale.</figcaption></figure>';
}

function encre_regles_encre() {
	$cout = function ( $num, $anneau, $chiffre ) {
		return '<span class="encre-cout-loupe"><svg viewBox="0 0 100 100" aria-hidden="true"><rect width="100" height="100" fill="#4a4456"/>' . ( $anneau ? '<circle cx="50" cy="50" r="40" fill="#d9b56d"/>' : '' ) . '<path d="M50 20l26 15v30L50 80 24 65V35z" fill="#17131f" stroke="#f1dcae" stroke-width="3"/><text x="50" y="61" font-size="32" font-weight="700" text-anchor="middle" fill="#fff" font-family="sans-serif">' . $chiffre . '</text></svg>'
			. ( encre_images_actives() ? encre_photo( encre_regles_cartes()[ $num ][2], '', 537 ) : '' ) . '</span>';
	};
	return '<figure class="encre-duo"><div>' . $cout( '177', true, 1 ) . '<p><strong>Avec l’anneau</strong> Cette carte peut aller dans ton encrier.</p></div>'
		. '<div>' . $cout( '171', false, 2 ) . '<p><strong>Sans l’anneau</strong> Tu peux seulement la jouer.</p></div></figure>';
}

function encre_regles_aventure() {
	return '<figure class="encre-scene"><div class="encre-scene-rang"><div class="encre-pose">' . encre_regles_carte( '11' ) . '<span>Prêt</span></div>'
		. '<svg class="encre-fleche" viewBox="0 0 48 24" aria-hidden="true"><path d="M2 12h40M33 3l10 9-10 9" fill="none" stroke="currentColor" stroke-width="3"/></svg>'
		. '<div class="encre-pose encre-pose--large">' . encre_regles_carte( '11', 'encre-rc--epuisee' ) . '<span>Épuisé</span></div><p class="encre-gain"><b>+3</b> éclats de Lore</p></div>'
		. '<figcaption>Nick Wilde a trois losanges : tu gagnes 3 éclats de Lore en l’envoyant à l’aventure.</figcaption></figure>';
}

function encre_regles_defi() {
	return '<figure class="encre-scene"><div class="encre-scene-rang"><div class="encre-pose">' . encre_regles_carte( '19' ) . '<span>Aurore, à toi<br>Force 2, Volonté 3</span></div>'
		. '<svg class="encre-fleche" viewBox="0 0 48 24" aria-hidden="true"><path d="M2 12h40M33 3l10 9-10 9" fill="none" stroke="currentColor" stroke-width="3"/></svg>'
		. '<div class="encre-pose encre-pose--large">' . encre_regles_carte( '177', 'encre-rc--epuisee' ) . '<span>Raya, adverse et épuisée<br>Force 2, Volonté 1</span></div></div>'
		. '<ul class="encre-issue"><li><strong>Raya</strong> reçoit 2 dommages pour 1 de Volonté : elle est bannie.</li><li><strong>Aurore</strong> reçoit 2 dommages pour 3 de Volonté : elle reste en jeu, épuisée. Au prochain dommage, elle sera bannie.</li></ul>'
		. '</figure>';
}

function encre_regles_mots() {
	$html = '';
	foreach ( array( '11' => 'Alter', '171' => 'Résistance', '15' => 'Rempart', '154' => 'Soutien' ) as $num => $mot ) {
		$html .= '<li>' . encre_regles_lien( $num, encre_regles_carte( $num, '', 537 ) . '<strong>' . $mot . '</strong>' ) . '</li>';
	}
	return '<figure class="encre-types encre-types--quatre alignwide"><ul>' . $html . '</ul><figcaption>Le mot-clé est en gras au début du texte, souvent suivi de son explication entre parenthèses.</figcaption></figure>';
}

add_shortcode( 'encre-regle', function ( $attributs ) {
	$nom = shortcode_atts( array( 'nom' => '' ), $attributs )['nom'];
	if ( ! in_array( $nom, array( 'anatomie', 'table', 'types', 'encre', 'aventure', 'defi', 'mots' ), true ) ) {
		return '';
	}
	wp_enqueue_style( 'encre' );
	return call_user_func( 'encre_regles_' . $nom );
} );
