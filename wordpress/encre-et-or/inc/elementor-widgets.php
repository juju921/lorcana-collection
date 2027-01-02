<?php
/** Éléments « Encre et Or » du panneau d'Elementor. */

defined( 'ABSPATH' ) || exit;

use Elementor\Controls_Manager;
use Elementor\Group_Control_Typography;

abstract class Encre_Et_Or_Widget extends \Elementor\Widget_Base {
	const NOM   = '';
	const TITRE = '';
	const ICONE = 'eicon-star';

	public function get_name() {
		return 'encre-' . static::NOM;
	}

	public function get_title() {
		return static::TITRE;
	}

	public function get_icon() {
		return static::ICONE;
	}

	public function get_categories() {
		return array( 'encre-et-or' );
	}

	public function get_keywords() {
		return array( 'encre', 'lorcana' );
	}

	/** Le contenu change tout seul (articles, prix) : Elementor ne doit pas le garder en mémoire. */
	protected function is_dynamic_content(): bool {
		return true;
	}

	/** Couleur et police de textes, dans l'onglet Style. */
	protected function style_texte( $cible ) {
		$this->start_controls_section( 'style', array( 'label' => 'Texte', 'tab' => Controls_Manager::TAB_STYLE ) );
		$this->add_control( 'couleur', array( 'label' => 'Couleur', 'type' => Controls_Manager::COLOR, 'selectors' => array( '{{WRAPPER}} ' . $cible => 'color: {{VALUE}};' ) ) );
		$this->add_group_control( Group_Control_Typography::get_type(), array( 'name' => 'police', 'selector' => '{{WRAPPER}} ' . $cible ) );
		$this->end_controls_section();
	}
}

class Encre_Et_Or_Nom extends Encre_Et_Or_Widget {
	const NOM   = 'nom';
	const TITRE = 'Logo ou nom du site';
	const ICONE = 'eicon-site-title';

	protected function register_controls() {
		$this->start_controls_section( 'logo', array( 'label' => 'Logo' ) );
		$this->add_control( 'ou', array( 'type' => Controls_Manager::RAW_HTML, 'raw' => 'Le logo se choisit dans <a href="' . esc_url( admin_url( 'themes.php?page=encre-et-or-logo' ) ) . '" target="_blank">Apparence &gt; Logo</a>.' ) );
		$this->add_responsive_control( 'hauteur', array( 'label' => 'Hauteur du logo', 'type' => Controls_Manager::SLIDER, 'size_units' => array( 'px' ), 'range' => array( 'px' => array( 'min' => 24, 'max' => 120 ) ), 'selectors' => array( '{{WRAPPER}} .eo-logo img' => 'height: {{SIZE}}{{UNIT}};' ) ) );
		$this->end_controls_section();
		$this->style_texte( '.eo-nom' );
	}

	protected function render() {
		echo encre_et_or_nom(); // Déjà échappé.
	}
}

class Encre_Et_Or_Menu extends Encre_Et_Or_Widget {
	const NOM   = 'menu';
	const TITRE = 'Menu du site';
	const ICONE = 'eicon-nav-menu';

	protected function register_controls() {
		$this->style_texte( '.eo-menu a, {{WRAPPER}} .eo-burger' );
	}

	protected function render() {
		echo encre_et_or_menu(); // Déjà échappé.
	}
}

class Encre_Et_Or_Pied extends Encre_Et_Or_Widget {
	const NOM   = 'pied';
	const TITRE = 'Liens de bas de page';
	const ICONE = 'eicon-footer';

	protected function register_controls() {
		$this->style_texte( '.eo-pied-ligne' );
	}

	protected function render() {
		echo '<div class="eo-pied">' . encre_et_or_pied() . '</div>'; // Déjà échappé.
	}
}

class Encre_Et_Or_Articles extends Encre_Et_Or_Widget {
	const NOM   = 'articles';
	const TITRE = 'Derniers articles';
	const ICONE = 'eicon-post-list';

	protected function register_controls() {
		$this->start_controls_section( 'choix', array( 'label' => 'Articles' ) );
		$this->add_control( 'presentation', array( 'label' => 'Présentation', 'type' => Controls_Manager::SELECT, 'default' => 'liste', 'options' => array( 'grand' => 'Grande image', 'liste' => 'Liste avec vignettes' ) ) );
		$this->add_control( 'nombre', array( 'label' => 'Nombre d’articles', 'type' => Controls_Manager::NUMBER, 'default' => 5, 'min' => 1, 'max' => 30 ) );
		$this->add_control( 'sauter', array( 'label' => 'Articles à sauter', 'description' => 'Mets 1 si le dernier article est déjà affiché au-dessus.', 'type' => Controls_Manager::NUMBER, 'default' => 0, 'min' => 0, 'max' => 50 ) );
		$this->add_control( 'decks', array( 'label' => 'Inclure les decks et les guides', 'type' => Controls_Manager::SWITCHER, 'default' => '' ) );
		$this->add_control( 'lien', array( 'label' => 'Lien « Toutes les nouveautés »', 'type' => Controls_Manager::SWITCHER, 'default' => '' ) );
		$this->end_controls_section();
	}

	protected function render() {
		$r = $this->get_settings_for_display();
		echo encre_et_or_articles( (int) $r['nombre'], (int) $r['sauter'], 'grand' === $r['presentation'], 'yes' === $r['decks'], 'yes' === $r['lien'] ); // Blocs déjà rendus.
	}
}

/** Blocs de l'extension Encre Lorcana. */
abstract class Encre_Et_Or_Bloc extends Encre_Et_Or_Widget {
	const CARTE = false;

	protected function render() {
		$editeur = \Elementor\Plugin::$instance->editor->is_edit_mode();
		$html    = WP_Block_Type_Registry::get_instance()->is_registered( 'encre/' . static::NOM ) ? do_blocks( '<!-- wp:encre/' . static::NOM . ' /-->' ) : '';
		if ( $editeur && '' === trim( $html ) ) {
			$html = '<p>« ' . esc_html( static::TITRE ) . ' » : rien à afficher. Vérifie que l’extension Encre Lorcana est activée.</p>';
		}
		if ( $editeur && static::CARTE ) {
			echo '<p class="eo-note-editeur">' . esc_html( static::TITRE ) . ' : la partie interactive s’affiche sur le site, pas ici.</p>';
		}
		echo '<div class="eo-bloc">' . $html . '</div>'; // Blocs déjà rendus.
	}
}

class Encre_Et_Or_Accueil_Tournois extends Encre_Et_Or_Bloc {
	const NOM   = 'accueil-tournois';
	const TITRE = 'Petite carte et prochains tournois';
	const ICONE = 'eicon-google-maps';
	const CARTE = true;
}
class Encre_Et_Or_Tournois extends Encre_Et_Or_Bloc {
	const NOM   = 'tournois';
	const TITRE = 'Tous les tournois';
	const ICONE = 'eicon-google-maps';
	const CARTE = true;
}
class Encre_Et_Or_Cartes extends Encre_Et_Or_Bloc {
	const NOM   = 'cartes';
	const TITRE = 'Catalogue des cartes';
	const ICONE = 'eicon-gallery-grid';
	const CARTE = true;
}
class Encre_Et_Or_Vedettes extends Encre_Et_Or_Bloc {
	const NOM   = 'cartes-vedettes';
	const TITRE = 'Cartes les plus chères';
	const ICONE = 'eicon-price-list';
}
class Encre_Et_Or_Chapitres extends Encre_Et_Or_Bloc {
	const NOM   = 'chapitres';
	const TITRE = 'Recherche et chapitres';
	const ICONE = 'eicon-search';
}
class Encre_Et_Or_Roadmap extends Encre_Et_Or_Bloc {
	const NOM   = 'roadmap';
	const TITRE = 'Roadmap';
	const ICONE = 'eicon-time-line';
}
class Encre_Et_Or_Produits extends Encre_Et_Or_Bloc {
	const NOM   = 'produits';
	const TITRE = 'Produits';
	const ICONE = 'eicon-products';
}
class Encre_Et_Or_Decks extends Encre_Et_Or_Bloc {
	const NOM   = 'decks';
	const TITRE = 'Decks et méta';
	const ICONE = 'eicon-table';
}
class Encre_Et_Or_Prix extends Encre_Et_Or_Bloc {
	const NOM   = 'prix';
	const TITRE = 'Prix de la semaine';
	const ICONE = 'eicon-price-table';
}
class Encre_Et_Or_Proposer extends Encre_Et_Or_Bloc {
	const NOM   = 'proposer';
	const TITRE = 'Formulaire : proposer un tournoi';
	const ICONE = 'eicon-form-horizontal';
}

function encre_et_or_widgets() {
	return array( 'Encre_Et_Or_Nom', 'Encre_Et_Or_Menu', 'Encre_Et_Or_Pied', 'Encre_Et_Or_Articles', 'Encre_Et_Or_Accueil_Tournois', 'Encre_Et_Or_Tournois', 'Encre_Et_Or_Cartes', 'Encre_Et_Or_Vedettes', 'Encre_Et_Or_Chapitres', 'Encre_Et_Or_Roadmap', 'Encre_Et_Or_Produits', 'Encre_Et_Or_Decks', 'Encre_Et_Or_Prix', 'Encre_Et_Or_Proposer' );
}
