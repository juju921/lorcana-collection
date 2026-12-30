/* Carte des tournois et filtres de la liste. */
(function () {
  const sansAccent = s => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/ł/gi, 'l').toLowerCase();
  const d = new Date();
  const aujourdhui = [d.getFullYear(), String(d.getMonth() + 1).padStart(2, '0'), String(d.getDate()).padStart(2, '0')].join('-');
  const el = (nom, texte, classe) => {
    const e = document.createElement(nom);
    if (texte) e.textContent = texte;
    if (classe) e.className = classe;
    return e;
  };

  function creerCarte(boite) {
    const points = JSON.parse(boite.querySelector('script').textContent);
    const fiche = boite.classList.contains('encre-carte--fiche');
    const accueil = boite.classList.contains('encre-carte--accueil');
    const carte = L.map(boite, {
      minZoom: 1, maxZoom: 6, zoomSnap: 0.25, scrollWheelZoom: false, zoomControl: false,
      worldCopyJump: true, maxBounds: [[-75, -220], [85, 240]], maxBoundsViscosity: 1
    }).setView([30, 10], 2);
    L.control.zoom({ position: 'bottomright', zoomInTitle: 'Zoomer', zoomOutTitle: 'Dézoomer' }).addTo(carte);
    carte.attributionControl.setPrefix(false).addAttribution('Fond : Natural Earth');
    // La molette ne zoome qu'après un clic, pour ne pas bloquer le défilement.
    carte.on('click', () => carte.scrollWheelZoom.enable());
    boite.addEventListener('mouseleave', () => carte.scrollWheelZoom.disable());

    fetch(boite.dataset.monde).then(r => r.json()).then(geo => {
      L.geoJSON(geo, { interactive: false, style: { className: 'encre-terre' } }).addTo(carte).bringToBack();
    }).catch(() => {});

    const grappes = L.markerClusterGroup({
      showCoverageOnHover: false, maxClusterRadius: 34, spiderfyDistanceMultiplier: 1.6,
      spiderLegPolylineOptions: { color: '#e2b04a', weight: 1, opacity: .6 },
      iconCreateFunction: g => L.divIcon({
        className: 'encre-grappe', iconSize: [38, 42],
        html: '<svg viewBox="0 0 20 22"><path d="M10 1 19 6v10l-9 5-9-5V6z"/></svg><b>' + g.getChildCount() + '</b>'
      })
    }).addTo(carte);

    const marques = new Map();
    points.forEach(p => {
      const m = L.marker([p.lat, p.lng], {
        title: p.titre, alt: p.titre,
        icon: L.divIcon({
          className: 'encre-point encre-t-' + p.type + (p.fin < aujourdhui ? ' encre-passe' : ''),
          iconSize: [26, 28], popupAnchor: [0, -12],
          html: '<svg viewBox="0 0 20 22"><path d="M10 1 19 6v10l-9 5-9-5V6z"/></svg>'
        })
      });
      if (!fiche) {
        const b = el('div', '', 'encre-bulle');
        b.append(el('span', p.genre), el('b', p.titre), el('span', p.dates), el('span', p.ou));
        if (p.bilan) b.append(el('span', p.bilan));
        const a = el('a', 'Voir la fiche');
        a.href = p.url;
        b.append(a);
        m.bindPopup(b, { minWidth: 200, maxWidth: 260 });
      }
      marques.set(p.id, m);
    });

    function montrer(ids) {
      const choisis = [...marques].filter(([id]) => !ids || ids.has(id)).map(([, m]) => m);
      grappes.clearLayers();
      grappes.addLayers(choisis);
      cadrer(choisis);
    }
    function cadrer(choisis) {
      if (!choisis.length) return;
      if (fiche) { carte.setView(choisis[0].getLatLng(), 5, { animate: false }); return; }
      if (accueil) {
        // Accueil : l'Europe d'abord, décalée à droite du texte sur grand écran.
        const large = boite.clientWidth > 900;
        carte.setView([48, 6], large ? 4.75 : 4, { animate: false });
        if (large) carte.panBy([-boite.clientWidth * .19, 0], { animate: false });
        return;
      }
      carte.fitBounds(L.latLngBounds(choisis.map(m => m.getLatLng())), { maxZoom: 5, animate: false, padding: [36, 36] });
    }
    montrer(null);
    let largeur = boite.clientWidth;
    new ResizeObserver(() => {
      carte.invalidateSize();
      if (Math.abs(boite.clientWidth - largeur) > 40) { largeur = boite.clientWidth; cadrer(grappes.getLayers()); }
    }).observe(boite);

    return { montrer, ouvrir: id => grappes.zoomToShowLayer(marques.get(id), () => marques.get(id).openPopup()) };
  }

  document.querySelectorAll('.encre-carte').forEach(boite => {
    const carte = creerCarte(boite);
    const bloc = boite.closest('.encre-tournois');
    if (!bloc) return;

    const form = bloc.querySelector('form'), liste = bloc.querySelector('.encre-liste');
    const compte = bloc.querySelector('.encre-compte'), vide = bloc.querySelector('.encre-vide');
    const lignes = [...liste.children];

    function filtrer() {
      const f = new FormData(form);
      const quand = f.get('quand'), types = f.getAll('type'), pays = f.get('pays'), mots = sansAccent(f.get('q')).split(/\s+/).filter(Boolean);
      const vus = new Set();
      lignes.forEach(l => {
        const passe = l.dataset.fin < aujourdhui;
        const ok = (quand === 'tout' || (quand === 'passe') === passe) && types.includes(l.dataset.type)
          && (!pays || l.dataset.pays === pays) && mots.every(m => l.dataset.q.includes(m));
        l.hidden = !ok;
        if (ok) vus.add(+l.dataset.id);
      });
      // Résultats : le plus récent en premier.
      liste.append(...(quand === 'passe' ? [...lignes].reverse() : lignes));
      const n = vus.size, suite = { venir: ' à venir', passe: n > 1 ? ' terminés' : ' terminé', tout: '' }[quand];
      compte.textContent = n ? n + (n > 1 ? ' tournois' : ' tournoi') + suite : '';
      vide.hidden = n > 0;
      carte.montrer(vus);
    }
    form.addEventListener('submit', e => e.preventDefault());
    form.addEventListener('input', filtrer);
    vide.querySelector('button').addEventListener('click', () => {
      form.reset();
      form.elements.quand.value = 'tout';
      filtrer();
    });
    liste.addEventListener('click', e => {
      const b = e.target.closest('.encre-voir');
      if (!b) return;
      boite.scrollIntoView({ block: 'center', behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
      carte.ouvrir(+b.closest('li').dataset.id);
    });
    // Plus rien à venir : montrer directement les résultats.
    if (!lignes.some(l => l.dataset.fin >= aujourdhui)) form.elements.quand.value = 'passe';
    filtrer();
  });
})();
