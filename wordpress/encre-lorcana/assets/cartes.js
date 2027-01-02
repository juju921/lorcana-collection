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
    const form = bloc, grille = bloc.querySelector('.encre-grille'), panneau = bloc.querySelector('.encre-panneau');
    const compte = bloc.querySelector('.encre-compte'), vide = bloc.querySelector('.encre-vide'), suite = bloc.querySelector('.encre-suite');
    const actifs = bloc.querySelector('.encre-actifs'), ouvrir = bloc.querySelector('.encre-ouvrir');
    const plus = el('button', 'Afficher plus de cartes', 'encre-bouton encre-bouton--vide');
    plus.type = 'button';
    let cartes = [], choix = [], vues = 0, foil = false;
    const prix = c => foil ? c[14] : c[9];

    // Mêmes éléments que encre_vignette() côté PHP.
    function vignette(c) {
      const li = el('li'), a = el('a', null, 'encre-vignette'), face = el('span', null, 'encre-face'), sous = el('span', null, 'encre-sous');
      a.href = r.fiche.replace('__carte__', c[0]);
      const [x, y] = c[3].map(e => r.encres[e][1]);
      a.style.setProperty('--a', x || '#6b7096');
      a.style.setProperty('--b', y || x || '#6b7096');
      if (foil) face.classList.add('encre-face--foil');
      face.append(el('span', c[4] == null ? '' : c[4], 'encre-cout'), el('b', c[1]), el('i', c[2]));
      if (r.images && c[12]) {
        const img = el('img');
        img.alt = '';
        img.loading = 'lazy';
        img.onerror = () => img.remove();
        img.src = r.images + c[12];
        face.append(img);
      }
      sous.append(el('span', r.raretes[c[6]] || c[6]), el('b', euros(prix(c))));
      a.append(face, sous);
      li.append(a);
      return li;
    }
    function suivantes() {
      grille.append(...choix.slice(vues, vues + r.lot).map(vignette));
      vues = Math.min(choix.length, vues + r.lot);
      plus.hidden = vues >= choix.length;
    }
    // Mêmes règles que l'appli : un choix parmi plusieurs dans un groupe, tous les groupes à la fois.
    function filtrer() {
      const f = new FormData(form), v = n => f.get(n) || '', tous = n => f.getAll(n);
      const encres = tous('encre'), sets = tous('set'), raretes = tous('rarete'), types = tous('type'), couts = tous('cout'), encrier = tous('encrier');
      const phrase = sansAccent(v('q')).trim(), mots = phrase.split(/\s+/).filter(Boolean);
      foil = v('version') === 'foil';
      choix = cartes.filter(c => (!encres.length || encres.some(e => c[3].includes(e)))
        && (!sets.length || sets.includes(c[7])) && (!raretes.length || raretes.includes(c[6]))
        && (!types.length || types.includes(c[5]) || (c[5] === 'Song' && types.includes('Action')))
        && (!couts.length || (c[4] != null && couts.includes(String(Math.min(9, c[4])))))
        && (encrier.length !== 1 || c[13] === (encrier[0] === 'oui' ? 1 : 0))
        && (!v('core') || c[10]) && (mots.every(m => c.cherche.includes(m)) || (phrase && (c.texte || '').includes(phrase))));
      const tri = v('tri'), parNom = (a, b) => a[1].localeCompare(b[1], 'fr') || a[2].localeCompare(b[2], 'fr');
      if (tri === 'nom') choix.sort(parNom);
      if (tri === 'cout') choix.sort((a, b) => (a[4] ?? 99) - (b[4] ?? 99) || parNom(a, b));
      if (tri.startsWith('prix')) {
        const sens = tri === 'prix' ? -1 : 1;
        choix.sort((a, b) => (prix(a) == null) - (prix(b) == null) || sens * (prix(a) - prix(b)));
      }
      // Sans tri choisi, les cartes trouvées par leur nom passent avant celles trouvées par leur texte.
      if (!tri && mots.length) {
        const nom = c => mots.every(m => c.cherche.includes(m));
        choix = [...choix.filter(nom), ...choix.filter(c => !nom(c))];
      }
      vues = 0;
      grille.replaceChildren();
      suivantes();
      vide.hidden = choix.length > 0;
      compte.textContent = choix.length.toLocaleString('fr-FR') + (choix.length > 1 ? ' cartes' : ' carte');
      montrerActifs();
      const q = new URLSearchParams([...f].filter(([, x]) => x !== ''));
      try { history.replaceState(null, '', location.pathname + (q.size ? '?' + q : '')); } catch (e) { /* adresse non modifiable */ }
    }
    const coches = () => [...panneau.querySelectorAll('input:checked')];
    function vider() {
      coches().forEach(c => { c.checked = false; });
      filtrer();
    }
    // Filtres actifs, retirables un par un.
    function montrerActifs() {
      const liste = coches();
      ouvrir.textContent = liste.length ? 'Filtres (' + liste.length + ')' : 'Filtres';
      actifs.hidden = !liste.length;
      actifs.replaceChildren(...liste.map(c => {
        const texte = c.parentElement.querySelector('span').textContent.trim();
        const b = el('button', (c.name === 'cout' ? 'Coût ' : '') + texte, 'encre-actif');
        b.type = 'button';
        b.setAttribute('aria-label', 'Retirer le filtre ' + b.textContent);
        b.addEventListener('click', () => { c.checked = false; filtrer(); (actifs.querySelector('button') || form.elements.q).focus(); });
        return b;
      }));
      if (liste.length) {
        const b = el('button', 'Tout effacer', 'encre-lien');
        b.type = 'button';
        b.addEventListener('click', () => { vider(); form.elements.q.focus(); });
        actifs.append(b);
      }
    }
    function deplier(oui) {
      panneau.classList.toggle('encre-ouvert', oui);
      ouvrir.setAttribute('aria-expanded', oui);
    }
    ouvrir.addEventListener('click', () => deplier(!panneau.classList.contains('encre-ouvert')));
    bloc.querySelector('.encre-fermer').addEventListener('click', () => { deplier(false); form.scrollIntoView(); ouvrir.focus(); });

    // Filtres demandés par l'adresse, posés avant le chargement pour ne pas écraser une saisie.
    const p = new URLSearchParams(location.search);
    const depart = p.has('feuille') ? new URLSearchParams() : p;
    for (const n of ['q', 'tri', 'version']) if (depart.has(n)) form.elements[n].value = depart.get(n);
    panneau.querySelectorAll('input').forEach(c => { c.checked = depart.getAll(c.name).includes(c.value); });

    fetch(r.index).then(x => { if (!x.ok) throw new Error(x.status); return x.json(); }).then(j => {
      cartes = j.cartes;
      cartes.forEach(c => { c.cherche = sansAccent([c[1], c[2], c[11], c[8]].join(' ')); });
      plus.addEventListener('click', suivantes);
      suite.replaceChildren(plus);
      form.addEventListener('input', filtrer);
      vide.querySelector('button').addEventListener('click', () => { form.reset(); vider(); });
      filtrer();
      // Textes et classifications, plus lourds : la recherche s'élargit dès qu'ils sont là.
      return fetch(r.textes).then(x => x.ok ? x.json() : []).then(t => {
        cartes.forEach((c, i) => { c.texte = sansAccent(t[i] || ''); });
        if (form.elements.q.value.trim()) filtrer();
      }).catch(() => {});
    }).catch(() => {
      // Sans l'index, la liste page par page du serveur reste utilisable.
      panneau.hidden = bloc.querySelector('.encre-barre').hidden = true;
    });
    form.addEventListener('submit', e => e.preventDefault());
  });
})();
