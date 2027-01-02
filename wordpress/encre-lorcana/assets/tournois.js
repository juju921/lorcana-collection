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
      minZoom: 1, maxZoom: 9, zoomSnap: 0.25, scrollWheelZoom: false, zoomControl: false,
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
      spiderLegPolylineOptions: { color: '#231c30', weight: 1, opacity: .5 },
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

    function montrer(ids, centre) {
      const choisis = [...marques].filter(([id]) => !ids || ids.has(id)).map(([, m]) => m);
      grappes.clearLayers();
      grappes.addLayers(choisis);
      if (centre) {
        const pres = choisis.slice().sort((a, b) => a.getLatLng().distanceTo(centre) - b.getLatLng().distanceTo(centre)).slice(0, 5);
        carte.fitBounds(L.latLngBounds([centre, ...pres.map(m => m.getLatLng())]), { maxZoom: 8, animate: false, padding: [36, 36] });
      } else cadrer(choisis);
    }
    function cadrer(choisis) {
      if (!choisis.length) return;
      if (fiche) { carte.setView(choisis[0].getLatLng(), 5, { animate: false }); return; }
      if (accueil) {
        // Colonne de l'accueil : l'Europe, où se jouent la plupart des dates.
        carte.setView([49, 8], 3.25, { animate: false });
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

    // Position : une ville de la liste, ou celle du navigateur. Elle ne quitte jamais la page.
    let centre = null;
    const suite = bloc.querySelector('.encre-suite'), PAS = 40;
    let limite = PAS;
    const RAYON = 200;
    const distance = l => l.dataset.lat ? Math.round(L.latLng(centre).distanceTo([+l.dataset.lat, +l.dataset.lng]) / 1000) : Infinity;

    function filtrer(garder) {
      if (garder !== true) limite = PAS;
      const f = new FormData(form);
      const quand = f.get('quand'), types = f.getAll('type'), pays = f.get('pays'), mots = sansAccent(f.get('q')).split(/\s+/).filter(Boolean);
      const vus = new Set();
      lignes.forEach(l => {
        const passe = l.dataset.fin < aujourdhui;
        const ok = (quand === 'tout' || (quand === 'passe') === passe) && types.includes(l.dataset.type)
          && (!pays || l.dataset.pays === pays) && mots.every(m => l.dataset.q.includes(m)) && (!centre || distance(l) <= RAYON);
        const d = l.querySelector('.encre-distance');
        d.textContent = centre && ok ? ', à ' + distance(l) + ' km' : '';
        l.dataset.ok = ok ? '1' : '';
        if (ok) vus.add(+l.dataset.id);
      });
      // Résultats : le plus récent en premier.
      const ordre = quand === 'passe' ? [...lignes].reverse() : lignes;
      liste.append(...(centre ? [...ordre].sort((a, b) => distance(a) - distance(b)) : ordre));
      let rang = 0;
      [...liste.children].forEach(l => { l.hidden = !l.dataset.ok || ++rang > limite; });
      suite.hidden = vus.size <= limite;
      const n = vus.size, precision = { venir: ' à venir', passe: n > 1 ? ' terminés' : ' terminé', tout: '' }[quand];
      compte.textContent = n ? n + (n > 1 ? ' tournois' : ' tournoi') + precision + (centre ? ' à moins de ' + RAYON + ' km, du plus proche au plus loin' : '') : '';
      vide.hidden = n > 0;
      if (garder !== true) carte.montrer(vus, centre);
    }
    form.addEventListener('submit', e => e.preventDefault());
    form.elements.autour.addEventListener('change', e => {
      const v = e.target.value;
      if (v !== 'moi') { centre = v ? v.split(',').map(Number) : null; filtrer(); return; }
      const refus = texte => { e.target.value = ''; centre = null; filtrer(); compte.textContent = texte; };
      if (!navigator.geolocation) { refus('Ton navigateur ne donne pas ta position. Choisis une ville dans la liste.'); return; }
      compte.textContent = 'Recherche de ta position…';
      navigator.geolocation.getCurrentPosition(p => {
        if (e.target.value !== 'moi') return;
        centre = [p.coords.latitude, p.coords.longitude];
        filtrer();
      }, () => refus('Position introuvable. Choisis une ville dans la liste.'), { timeout: 10000, maximumAge: 600000 });
    });
    form.addEventListener('input', e => { if (e.target.name !== 'autour') filtrer(); });
    suite.addEventListener('click', e => {
      if (!e.target.closest('button')) return;
      const avant = limite;
      limite += PAS;
      filtrer(true);
      const premier = [...liste.children].filter(l => !l.hidden)[avant];
      if (premier) premier.querySelector('a').focus({ preventScroll: true });
    });
    vide.querySelector('button').addEventListener('click', () => {
      form.reset();
      centre = null;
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
