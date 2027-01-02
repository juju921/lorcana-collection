/* Copie d'une liste de deck. */
document.addEventListener('click', async e => {
  const b = e.target.closest('[data-copier]');
  if (!b) return;
  const etat = b.parentNode.querySelector('[role=status]');
  try {
    await navigator.clipboard.writeText(b.dataset.copier);
    etat.textContent = 'Liste copiée';
  } catch (x) {
    // Site sans HTTPS ou navigateur ancien.
    const t = document.createElement('textarea');
    t.value = b.dataset.copier;
    t.style.cssText = 'position:fixed;opacity:0';
    document.body.append(t);
    t.select();
    etat.textContent = document.execCommand('copy') ? 'Liste copiée' : 'La copie a échoué';
    t.remove();
    b.focus();
  }
  setTimeout(() => { etat.textContent = ''; }, 3000);
});
