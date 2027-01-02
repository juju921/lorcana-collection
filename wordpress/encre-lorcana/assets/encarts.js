/* Réglages : choisir l'image d'un encart dans la médiathèque. */
document.querySelectorAll('[data-encre-image]').forEach(bouton => bouton.addEventListener('click', () => {
  const cadre = wp.media({ title: 'Image de l’encart', library: { type: 'image' }, multiple: false });
  cadre.on('select', () => {
    document.getElementById(bouton.dataset.encreImage).value = cadre.state().get('selection').first().toJSON().url;
  });
  cadre.open();
}));
