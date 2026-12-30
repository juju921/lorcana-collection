/* Catalogue : filtres instantanés à partir du fichier cartes.json. */
(function () {
  const sansAccent = s => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/ł/gi, 'l').replace(/[’']/g, ' ').toLowerCase();
  const euros = n => n == null ? 'n.c.' : n.toLocaleString('fr-FR', { minimumFractionDigits: 2, maximumFractionDigits: 2 }) + ' €';
  const el = (nom, texte, classe) => {
    const e = document.createElement(nom);
    if (texte != null) e.textContent = texte;
    if (classe) e.className = classe;
    return e;
  };

  document.querySelectorAll('.encre-catalogue').forEach(bloc => {
    const r = JSON.parse(bloc.dataset.reglages);
    const form = bloc.querySelector('form'), grille = bloc.querySelector('.encre-grille');
    const compte = bloc.querySelector('.encre-compte'), vide = bloc.querySelector('.encre-vide'), suite = bloc.querySelector('.encre-suite');
    const plus = el('button', 'Afficher plus de cartes', 'encre-bouton encre-bouton--vide');
    plus.type = 'button';
    let cartes = [], choix = [], vues = 0;

    // Mêmes éléments que encre_vignette() côté PHP.
    function vignette(c) {
      const li = el('li'), a = el('a', null, 'encre-vignette'), face = el('span', null, 'encre-face'), sous = el('span', null, 'encre-sous');
      a.href = r.fiche.replace('__carte__', c[0]);
      const [x, y] = c[3].map(e => r.encres[e][1]);
      a.style.setProperty('--a', x || '#6b7096');
      a.style.setProperty('--b', y || x || '#6b7096');
      face.append(el('span', c[4] == null ? '' : c[4], 'encre-cout'), el('b', c[1]), el('i', c[2]));
      if (r.images && c[12]) {
        const img = el('img');
        img.alt = '';
        img.loading = 'lazy';
        img.onerror = () => img.remove();
        img.src = r.images + c[12];
        face.append(img);
      }
      sous.append(el('span', r.raretes[c[6]] || c[6]), el('b', euros(c[9])));
      a.append(face, sous);
      li.append(a);
      return li;
    }
    function suivantes() {
      grille.append(...choix.slice(vues, vues + r.lot).map(vignette));
      vues = Math.min(choix.length, vues + r.lot);
      plus.hidden = vues >= choix.length;
    }
    function filtrer() {
      const f = new FormData(form), v = n => f.get(n) || '';
      const encres = f.getAll('encre'), mots = sansAccent(v('q')).split(/\s+/).filter(Boolean);
      choix = cartes.filter(c => (!encres.length || encres.some(e => c[3].includes(e)))
        && (!v('set') || c[7] === v('set')) && (!v('rarete') || c[6] === v('rarete'))
        && (!v('type') || c[5] === v('type'))
        && (v('cout') === '' || (v('cout') === '9' ? c[4] >= 9 : c[4] === +v('cout')))
        && (!v('core') || c[10]) && mots.every(m => c.cherche.includes(m)));
      const tri = v('tri');
      if (tri === 'nom') choix.sort((a, b) => a[1].localeCompare(b[1], 'fr') || a[2].localeCompare(b[2], 'fr'));
      if (tri.startsWith('prix')) {
        const sens = tri === 'prix' ? -1 : 1;
        choix.sort((a, b) => (a[9] == null) - (b[9] == null) || sens * (a[9] - b[9]));
      }
      vues = 0;
      grille.replaceChildren();
      suivantes();
      vide.hidden = choix.length > 0;
      compte.textContent = choix.length.toLocaleString('fr-FR') + (choix.length > 1 ? ' cartes' : ' carte');
      const q = new URLSearchParams([...f].filter(([, x]) => x !== ''));
      try { history.replaceState(null, '', location.pathname + (q.size ? '?' + q : '')); } catch (e) { /* adresse non modifiable */ }
    }

    // Filtres demandés par l'adresse, posés avant le chargement pour ne pas écraser une saisie.
    const p = new URLSearchParams(location.search);
    const depart = p.has('feuille') ? new URLSearchParams() : p;
    for (const n of ['q', 'set', 'type', 'rarete', 'cout', 'tri']) if (depart.has(n)) form.elements[n].value = depart.get(n);
    form.querySelectorAll('[name=encre]').forEach(c => { c.checked = depart.getAll('encre').includes(c.value); });
    form.elements.core.checked = depart.has('core');

    fetch(r.index).then(x => { if (!x.ok) throw new Error(x.status); return x.json(); }).then(j => {
      cartes = j.cartes;
      cartes.forEach(c => { c.cherche = sansAccent([c[1], c[2], c[11], c[8]].join(' ')); });
      plus.addEventListener('click', suivantes);
      suite.replaceChildren(plus);
      form.addEventListener('input', filtrer);
      vide.querySelector('button').addEventListener('click', () => { form.reset(); filtrer(); });
      filtrer();
    }).catch(() => {
      // Sans l'index, la liste page par page du serveur reste utilisable.
      form.hidden = true;
    });
    form.addEventListener('submit', e => e.preventDefault());
  });
})();
