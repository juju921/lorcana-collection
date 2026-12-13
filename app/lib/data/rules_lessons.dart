/// Tutoriel des règles de base de Disney Lorcana, embarqué dans l'app
/// (utilisable sans connexion).
library;

class QuizQuestion {
  const QuizQuestion(this.question, this.answers, this.correct, this.explanation);
  final String question;
  final List<String> answers;
  final int correct;
  final String explanation;
}

class RulesLesson {
  const RulesLesson({
    required this.title,
    required this.summary,
    required this.sections,
    required this.quiz,
  });
  final String title;
  final String summary;

  /// (titre, paragraphes)
  final List<(String, List<String>)> sections;
  final List<QuizQuestion> quiz;
}

const rulesLessons = <RulesLesson>[
  RulesLesson(
    title: 'Le but du jeu',
    summary: 'Gagner 20 points de lore avant ton adversaire.',
    sections: [
      ('Comment gagner', [
        'Le premier joueur qui atteint 20 lore (le « savoir ») gagne la partie.',
        'On gagne du lore surtout en envoyant ses personnages en quête, et parfois grâce aux lieux ou à des effets de cartes.',
        'Un joueur qui doit piocher alors que son deck est vide perd la partie.',
      ]),
      ('Le matériel', [
        'Chaque joueur a un deck d\'au moins 60 cartes, de une ou deux encres.',
        'Les cartes se répartissent en personnages, actions (dont les chansons), objets et lieux.',
        'Ta zone de jeu contient ton encrier (tes cartes d\'encre, face cachée), tes personnages, objets et lieux, et ta défausse.',
      ]),
    ],
    quiz: [
      QuizQuestion('Combien de lore faut-il pour gagner ?', ['10', '20', '25', '30'], 1,
          'La partie s\'arrête dès qu\'un joueur atteint 20 lore.'),
      QuizQuestion('Que se passe-t-il si tu dois piocher avec un deck vide ?',
          ['Rien', 'Tu mélanges ta défausse', 'Tu perds la partie', 'Tu passes ton tour'], 2,
          'Ne pas pouvoir piocher fait perdre la partie : c\'est rare, mais possible avec un deck qui pioche beaucoup.'),
    ],
  ),
  RulesLesson(
    title: 'Mise en place et main de départ',
    summary: 'Mélanger, piocher 7 cartes, et choisir les cartes à remplacer.',
    sections: [
      ('Avant la partie', [
        'Chaque joueur mélange son deck et pioche 7 cartes.',
        'On tire au sort le premier joueur. Le premier joueur ne pioche pas au début de son premier tour.',
      ]),
      ('Le mulligan', [
        'Une seule fois, chaque joueur peut mettre de côté autant de cartes qu\'il veut, en piocher autant, puis replacer les cartes mises de côté sous son deck et le mélanger.',
        'On cherche une main avec 3 ou 4 cartes encrables et des cartes jouables dans les premiers tours (coût 1 à 3).',
        'Les cartes chères (6 et plus) sont souvent à renvoyer : elles restent coincées en main au début.',
      ]),
    ],
    quiz: [
      QuizQuestion('Combien de cartes pioche-t-on au départ ?', ['5', '6', '7', '8'], 2,
          'Chaque joueur commence avec 7 cartes en main.'),
      QuizQuestion('Combien de fois peut-on faire un mulligan ?', ['Jamais', 'Une fois', 'Deux fois', 'Autant qu\'on veut'], 1,
          'On ne peut remplacer des cartes qu\'une seule fois, mais on choisit combien.'),
      QuizQuestion('Quelle main garder en priorité ?', [
        'Que des cartes à 7 d\'encre',
        '3 ou 4 cartes encrables et des cartes à 1-3',
        'Aucune carte encrable',
        'Que des actions',
      ], 1, 'Il faut pouvoir encrer chaque tour et jouer quelque chose dès le début.'),
    ],
  ),
  RulesLesson(
    title: "L'encre et l'encrier",
    summary: 'Une carte par tour dans l\'encrier, pour payer tes cartes.',
    sections: [
      ('Mettre de l\'encre', [
        'Une fois par tour, tu peux poser face cachée dans ton encrier une carte de ta main qui porte le symbole d\'encrier (le cadre doré autour du coût).',
        'Les cartes sans ce symbole ne peuvent pas devenir de l\'encre : on dit qu\'elles ne sont pas « encrables ».',
      ]),
      ('Payer ses cartes', [
        'Pour jouer une carte, on épuise (on tourne) autant de cartes d\'encre que son coût.',
        'Au début de ton tour, toutes tes cartes d\'encre redeviennent prêtes.',
        'Un deck a besoin de beaucoup de cartes encrables (environ 42 sur 60) pour encrer à chaque tour.',
      ]),
    ],
    quiz: [
      QuizQuestion('Combien de cartes peux-tu mettre dans ton encrier par tour ?', ['Aucune', 'Une', 'Deux', 'Autant que tu veux'], 1,
          'Une seule carte par tour, et seulement une carte encrable.'),
      QuizQuestion('Une carte sans symbole d\'encrier peut-elle aller dans l\'encrier ?', ['Oui', 'Non'], 1,
          'Seules les cartes avec le symbole d\'encrier peuvent servir d\'encre.'),
    ],
  ),
  RulesLesson(
    title: 'Le déroulement d\'un tour',
    summary: 'Début de tour, phase principale, fin de tour.',
    sections: [
      ('Début de tour', [
        'Préparation : tu redresses toutes tes cartes épuisées (personnages, objets, encre).',
        'Mise en place : les effets « au début de ton tour » s\'appliquent, et tes lieux te rapportent leur lore.',
        'Pioche : tu pioches une carte (sauf le premier joueur à son premier tour).',
      ]),
      ('Phase principale', [
        'Dans l\'ordre que tu veux : mettre une carte dans l\'encrier, jouer des cartes, envoyer des personnages en quête, défier, déplacer des personnages vers des lieux, utiliser des capacités.',
      ]),
      ('Fin de tour', [
        'Les effets « à la fin du tour » s\'appliquent, puis c\'est au tour de l\'adversaire.',
      ]),
    ],
    quiz: [
      QuizQuestion('Que fais-tu en premier au début de ton tour ?', [
        'Tu pioches',
        'Tu redresses tes cartes épuisées',
        'Tu quêtes',
        'Tu poses de l\'encre',
      ], 1, 'On commence par préparer (redresser) ses cartes, puis les effets de début de tour, puis la pioche.'),
      QuizQuestion('Quand tes lieux te rapportent-ils leur lore ?', [
        'Quand tu les joues',
        'Au début de ton tour',
        'À la fin du tour adverse',
        'Jamais',
      ], 1, 'Un lieu donne son lore au début de ton tour, s\'il est toujours en jeu.'),
    ],
  ),
  RulesLesson(
    title: 'Les personnages : quêter',
    summary: 'Épuiser un personnage pour gagner son lore.',
    sections: [
      ('Les caractéristiques', [
        'Un personnage a une force (dégâts infligés en défi), une volonté (dégâts qu\'il peut subir) et un lore (points gagnés en quête).',
      ]),
      ('L\'encre fraîche', [
        'Un personnage qui vient d\'arriver a « l\'encre encore fraîche » : il ne peut ni quêter, ni défier, ni chanter, ni utiliser de capacité qui demande de l\'épuiser ce tour-ci.',
      ]),
      ('Quêter', [
        'Pour quêter, tu épuises un personnage prêt et tu gagnes autant de lore que sa valeur de lore.',
        'Attention : un personnage épuisé peut être défié par l\'adversaire à son tour. Quêter, c\'est s\'exposer.',
      ]),
    ],
    quiz: [
      QuizQuestion('Peux-tu quêter avec un personnage joué ce tour-ci ?', ['Oui', 'Non, son encre est encore fraîche'], 1,
          'Il faut attendre ton prochain tour (sauf effet particulier).'),
      QuizQuestion('Que risque un personnage qui vient de quêter ?', [
        'Rien',
        'Il est épuisé et peut être défié',
        'Il retourne en main',
        'Il perd son lore',
      ], 1, 'Seuls les personnages épuisés peuvent être défiés.'),
    ],
  ),
  RulesLesson(
    title: 'Défier',
    summary: 'Attaquer un personnage épuisé pour le bannir.',
    sections: [
      ('Comment défier', [
        'Tu épuises un de tes personnages prêts (sans encre fraîche) et tu choisis un personnage adverse épuisé.',
        'Les deux s\'infligent des dégâts égaux à leur force en même temps.',
        'Un personnage qui a autant de dégâts que sa volonté (ou plus) est banni : il va à la défausse.',
      ]),
      ('Les bons réflexes', [
        'On ne peut défier qu\'un personnage épuisé : un personnage prêt est à l\'abri.',
        'Les lieux peuvent aussi être défiés (ils n\'infligent pas de dégâts en retour).',
        'Un bon défi bannit un personnage adverse sans perdre le tien, ou échange un petit personnage contre un gros.',
      ]),
    ],
    quiz: [
      QuizQuestion('Quel personnage adverse peux-tu défier ?', ['N\'importe lequel', 'Seulement un personnage épuisé', 'Seulement un personnage prêt'], 1,
          'Un personnage prêt ne peut pas être défié.'),
      QuizQuestion('Ton personnage 3 de force défie un personnage 2 de force et 3 de volonté. Que se passe-t-il ?', [
        'Rien',
        'Le personnage adverse est banni, le tien a 2 dégâts',
        'Les deux sont bannis',
        'Seul le tien est banni',
      ], 1, '3 dégâts pour une volonté de 3 : il est banni. Le tien subit 2 dégâts et survit si sa volonté dépasse 2.'),
    ],
  ),
  RulesLesson(
    title: 'Actions, chansons, objets et lieux',
    summary: 'Les autres types de cartes.',
    sections: [
      ('Actions', [
        'Une action s\'applique immédiatement, puis va à la défausse.',
      ]),
      ('Chansons', [
        'Une chanson est une action qu\'on peut payer normalement, ou jouer gratuitement en épuisant un personnage prêt dont le coût est au moins égal à celui de la chanson.',
        'Un personnage avec Chanteur N chante comme s\'il coûtait N.',
      ]),
      ('Objets et lieux', [
        'Un objet reste en jeu et offre des capacités.',
        'Un lieu reste en jeu, peut accueillir tes personnages (en payant son coût de déplacement) et te rapporte du lore au début de ton tour.',
      ]),
    ],
    quiz: [
      QuizQuestion('Comment jouer une chanson de coût 3 sans payer d\'encre ?', [
        'Impossible',
        'En épuisant un personnage de coût 3 ou plus',
        'En défaussant une carte',
        'En la mettant dans l\'encrier',
      ], 1, 'Un personnage prêt de coût suffisant peut la chanter à la place du paiement.'),
    ],
  ),
  RulesLesson(
    title: 'Les mots-clés',
    summary: 'Insaisissable, Garde du corps, Hâte, Protection...',
    sections: [
      ('Les plus courants', [
        'Insaisissable (Evasive) : seuls les personnages Insaisissables peuvent le défier.',
        'Garde du corps (Bodyguard) : peut arriver épuisé ; tant qu\'il est épuisé, l\'adversaire doit le défier en priorité.',
        'Hâte (Rush) : peut défier dès le tour où il arrive.',
        'Protection (Ward) : l\'adversaire ne peut pas le choisir avec ses effets, mais peut toujours le défier.',
        'Offensif +N (Challenger) : +N force quand il défie.',
        'Résistance +N (Resist) : les dégâts qu\'il subit sont réduits de N.',
        'Soutien (Support) : quand il quête, il peut ajouter sa force à un autre personnage ce tour-ci.',
        'Imprudent (Reckless) : ne peut pas quêter et doit défier s\'il le peut.',
        'Alter N (Shift) : se joue pour N encre par-dessus un de tes personnages du même nom, et garde son état (il peut agir tout de suite si celui du dessous le pouvait).',
      ]),
    ],
    quiz: [
      QuizQuestion('Qui peut défier un personnage Insaisissable ?', [
        'Tout le monde',
        'Seulement un personnage Insaisissable',
        'Personne',
        'Seulement un Garde du corps',
      ], 1, 'Insaisissable protège des défis, sauf contre les autres Insaisissables.'),
      QuizQuestion('Un personnage avec Protection peut-il être défié ?', ['Oui', 'Non'], 0,
          'Protection empêche seulement d\'être choisi par des effets, pas d\'être défié.'),
      QuizQuestion('Que permet Hâte ?', ['Quêter le tour où il arrive', 'Défier le tour où il arrive', 'Chanter gratuitement'], 1,
          'Hâte permet de défier tout de suite, mais pas de quêter.'),
    ],
  ),
  RulesLesson(
    title: 'Construire son premier deck',
    summary: '60 cartes, 2 encres maximum, 4 exemplaires maximum.',
    sections: [
      ('Les règles', [
        'Au moins 60 cartes (on joue 60 pile pour piocher plus souvent ses meilleures cartes).',
        'Une ou deux encres maximum.',
        'Au maximum 4 exemplaires d\'une même carte (même nom et même version).',
        'En Core Constructed, seules les cartes des sets récents sont autorisées ; en Infinity, presque toutes.',
      ]),
      ('Les repères', [
        'Environ 42 cartes encrables ou plus.',
        'Une dizaine de cartes ou plus à 1-2 d\'encre pour bien démarrer.',
        'Une majorité de personnages : ce sont eux qui rapportent le lore.',
        'Ses meilleures cartes en 4 exemplaires, pour les voir souvent.',
      ]),
    ],
    quiz: [
      QuizQuestion('Combien d\'encres au maximum dans un deck ?', ['1', '2', '3', '6'], 1, 'Deux encres au maximum.'),
      QuizQuestion('Combien d\'exemplaires d\'une même carte au maximum ?', ['2', '3', '4', '5'], 2,
          'Quatre exemplaires maximum par nom complet.'),
    ],
  ),
];
