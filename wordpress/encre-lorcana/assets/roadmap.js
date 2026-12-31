/* Flèches de la frise. Sans JavaScript, elle défile au doigt ou au clavier. */
document.querySelectorAll('.encre-frise').forEach(frise => {
  const piste = frise.querySelector('.encre-frise-piste'), barre = frise.querySelector('.encre-frise-boutons');
  const [avant, apres] = barre.querySelectorAll('button');
  const doux = !matchMedia('(prefers-reduced-motion: reduce)').matches;
  const regler = () => {
    const reste = piste.scrollWidth - piste.clientWidth;
    barre.hidden = reste < 2;
    avant.disabled = piste.scrollLeft < 2;
    apres.disabled = piste.scrollLeft > reste - 2;
  };
  barre.addEventListener('click', e => {
    const b = e.target.closest('button');
    if (b) piste.scrollBy({ left: b.dataset.sens * piste.clientWidth * .8, behavior: doux ? 'smooth' : 'auto' });
  });
  piste.addEventListener('scroll', regler, { passive: true });
  new ResizeObserver(regler).observe(piste);
  regler();
});
