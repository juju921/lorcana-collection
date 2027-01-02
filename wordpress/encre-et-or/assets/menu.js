/* Menu burger : ouvre le panneau sous l'en-tête. Marche aussi dans un en-tête fait avec Elementor. */
(() => {
  const placer = nav => {
    const r = nav.getBoundingClientRect();
    const tete = (nav.closest('header') || nav).getBoundingClientRect();
    nav.style.setProperty('--eo-gauche', -r.left + 'px');
    nav.style.setProperty('--eo-haut', tete.bottom - r.top + 'px');
    nav.style.setProperty('--eo-large', document.documentElement.clientWidth + 'px');
    nav.style.setProperty('--eo-reste', Math.max(240, innerHeight - tete.bottom) + 'px');
  };
  const regler = (nav, ouvert) => {
    if (ouvert) placer(nav);
    nav.classList.toggle('eo-ouvert', ouvert);
    const b = nav.querySelector('.eo-burger');
    b.setAttribute('aria-expanded', ouvert);
    b.setAttribute('aria-label', ouvert ? 'Fermer le menu' : 'Ouvrir le menu');
  };
  const ouverts = () => document.querySelectorAll('.eo-menu.eo-ouvert');
  document.addEventListener('click', e => {
    const b = e.target.closest('.eo-burger');
    const ici = e.target.closest('.eo-menu');
    ouverts().forEach(n => { if (n !== ici) regler(n, false); });
    if (b) regler(ici, !ici.classList.contains('eo-ouvert'));
  });
  document.addEventListener('keydown', e => {
    if (e.key !== 'Escape') return;
    ouverts().forEach(n => { regler(n, false); n.querySelector('.eo-burger').focus(); });
  });
  document.addEventListener('focusin', e => ouverts().forEach(n => { if (!n.contains(e.target)) regler(n, false); }));
  addEventListener('resize', () => ouverts().forEach(placer));
})();
