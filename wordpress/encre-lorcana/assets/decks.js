/* Page des decks : filtres, encres jouées et cartes les plus vues. */
document.querySelectorAll('.encre-decks').forEach(bloc => {
  const { encres, cartes, decks } = JSON.parse(bloc.querySelector('script[type="application/json"]').textContent);
  const form = bloc.querySelector('form'), liste = bloc.querySelector('.encre-liste-decks');
  const lignes = [...liste.children], vide = bloc.querySelector('.encre-vide'), meta = bloc.querySelector('.encre-meta');
  const el = (nom, classe, texte) => {
    const e = document.createElement(nom);
    if (classe) e.className = classe;
    if (texte != null) e.textContent = texte;
    return e;
  };
  const compter = (liste, max) => {
    const n = new Map();
    liste.forEach(x => n.set(x, (n.get(x) || 0) + 1));
    return [...n].sort((a, b) => b[1] - a[1]).slice(0, max);
  };
  const hexagone = c => {
    const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    s.setAttribute('viewBox', '0 0 20 22');
    s.setAttribute('class', 'encre-hex');
    s.setAttribute('aria-hidden', 'true');
    s.innerHTML = '<path d="M10 1 19 6v10l-9 5-9-5V6z"/>';
    s.firstChild.setAttribute('fill', c);
    return s;
  };

  function filtrer() {
    const f = new FormData(form), choix = f.getAll('encre'), format = f.get('format'), budget = +f.get('budget');
    const vus = [];
    lignes.forEach(l => {
      const d = decks[l.dataset.i];
      const ok = (!format || (format === 'core' ? l.dataset.core === '1' : l.dataset.format === format))
        && choix.every(e => d.encres.includes(e))
        && (!f.get('tournoi') || l.dataset.tournoi === f.get('tournoi'))
        && (!budget || (l.dataset.prix && +l.dataset.prix < budget));
      l.hidden = !ok;
      if (ok) vus.push(d);
    });
    const prix = l => l.dataset.prix ? +l.dataset.prix : Infinity;
    liste.append(...[...lignes].sort((a, b) => (f.get('tri') ? prix(a) - prix(b) : 0) || a.dataset.i - b.dataset.i));
    bloc.querySelector('.encre-compte').textContent = vus.length ? vus.length + (vus.length > 1 ? ' decks' : ' deck') : '';
    vide.hidden = vus.length > 0;
    // Sur un ou deux decks, un classement n'apprend rien.
    meta.hidden = vus.length < 3;
    if (meta.hidden) return;

    const paires = compter(vus.map(d => d.encres.join('+')), 8);
    bloc.querySelector('.encre-barres').replaceChildren(...paires.map(([p, n]) => {
      const li = el('li'), noms = p.split('+'), titre = el('span', 'encre-barre-nom');
      titre.append(...noms.map(e => hexagone(encres[e][1])), noms.map(e => encres[e][0]).join(' et '));
      const piste = el('span', 'encre-barre-piste'), plein = el('span');
      plein.style.width = n / paires[0][1] * 100 + '%';
      piste.append(plein);
      li.append(titre, el('b', '', n + (n > 1 ? ' decks' : ' deck')), piste);
      return li;
    }));

    // Les rééditions d'une même carte comptent ensemble.
    const parNom = {};
    const jouees = vus.flatMap(d => [...new Set(d.cartes.filter(r => cartes[r]).map(r => { parNom[cartes[r][0]] = r; return cartes[r][0]; }))]);
    bloc.querySelector('.encre-plus-vues').replaceChildren(...compter(jouees, 8).map(([nom, n]) => {
      const c = cartes[parNom[nom]], li = el('li'), a = el('a'), mini = el('span', 'encre-mini'), texte = el('span');
      a.href = c[3];
      mini.style.cssText = c[5];
      if (c[4]) {
        const i = el('img');
        i.alt = '';
        i.loading = 'lazy';
        i.onerror = () => i.remove();
        i.src = c[4];
        mini.append(i);
      }
      texte.append(el('b', '', c[1]), c[2]);
      a.append(mini, texte, el('strong', '', n + ' sur ' + vus.length));
      li.append(a);
      return li;
    }));
  }
  form.addEventListener('submit', e => e.preventDefault());
  form.addEventListener('input', filtrer);
  vide.querySelector('button').addEventListener('click', () => { form.reset(); filtrer(); });
  filtrer();
});
