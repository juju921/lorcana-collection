/* Déclare les blocs dans l'éditeur ; leur rendu vient du serveur. */
(function (wp) {
  const el = wp.element.createElement;
  Object.keys(window.encreBlocs || {}).forEach(nom => {
    wp.blocks.registerBlockType('encre/' + nom, {
      apiVersion: 3,
      title: window.encreBlocs[nom],
      category: 'widgets',
      icon: 'star-filled',
      edit: () => el('div', wp.blockEditor.useBlockProps(),
        el(wp.serverSideRender, { block: 'encre/' + nom })),
      save: () => null
    });
  });
})(window.wp);
