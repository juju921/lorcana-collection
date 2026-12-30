/* Formulaire d'un tournoi : placement du point sur la carte. */
(function () {
  const boite = document.getElementById('encre-carte-admin');
  if (!boite || !window.L) return;
  const champ = n => document.getElementById('encre_' + n);
  const etat = document.getElementById('encre-placer-etat');
  const carte = L.map(boite, { minZoom: 1, maxZoom: 12, attributionControl: false }).setView([46.5, 2.5], 4);
  let point = null;

  fetch(boite.dataset.monde).then(r => r.json()).then(geo => {
    L.geoJSON(geo, { interactive: false, style: { fillColor: '#363c70', fillOpacity: 1, color: '#12142a', weight: 1 } }).addTo(carte).bringToBack();
  });

  function placer(lat, lng, centrer) {
    if (point) point.setLatLng([lat, lng]);
    else point = L.circleMarker([lat, lng], { radius: 8, color: '#12142a', weight: 2, fillColor: '#e2b04a', fillOpacity: 1 }).addTo(carte);
    if (centrer) carte.setView([lat, lng], 6);
  }
  function lire(centrer) {
    const lat = parseFloat(champ('lat').value.replace(',', '.')), lng = parseFloat(champ('lng').value.replace(',', '.'));
    if (Math.abs(lat) <= 90 && Math.abs(lng) <= 180) placer(lat, lng, centrer);
  }
  lire(true);
  ['lat', 'lng'].forEach(n => champ(n).addEventListener('change', () => lire(true)));

  carte.on('click', e => {
    const p = e.latlng.wrap();
    champ('lat').value = p.lat.toFixed(5);
    champ('lng').value = p.lng.toFixed(5);
    placer(p.lat, p.lng, false);
  });

  const chercher = q => fetch('https://nominatim.openstreetmap.org/search?format=json&limit=1&q=' + encodeURIComponent(q))
    .then(r => { if (!r.ok) throw new Error(r.status); return r.json(); });

  document.getElementById('encre-placer').addEventListener('click', async () => {
    const lieu = champ('lieu').value.trim(), ville = champ('ville').value.trim(), pays = champ('pays').value.trim();
    if (!ville) { etat.textContent = 'Remplis d’abord la ville.'; return; }
    etat.textContent = 'Recherche en cours…';
    try {
      let precis = !!lieu;
      let res = lieu ? await chercher([lieu, ville, pays].filter(Boolean).join(', ')) : [];
      if (!res.length) { precis = false; res = await chercher([ville, pays].filter(Boolean).join(', ')); }
      if (!res.length) { etat.textContent = 'Ville introuvable. Clique sur la carte pour placer le point.'; return; }
      champ('lat').value = (+res[0].lat).toFixed(5);
      champ('lng').value = (+res[0].lon).toFixed(5);
      lire(true);
      etat.textContent = precis ? 'Lieu trouvé. Pense à enregistrer.' : 'Point placé au centre de la ville. Pense à enregistrer.';
    } catch (e) {
      etat.textContent = 'La recherche ne répond pas. Clique sur la carte pour placer le point.';
    }
  });

  // La boîte peut s'afficher après coup dans l'éditeur.
  new ResizeObserver(() => carte.invalidateSize()).observe(boite);
})();
