// Fond de carte : Natural Earth 1:50m (domaine public), simplifié.
// npm i world-atlas topojson-client topojson-simplify ; node monde.js <node_modules> <sortie>
const [,, nm, sortie] = process.argv;
const { feature } = require(nm + '/topojson-client');
const { presimplify, simplify } = require(nm + '/topojson-simplify');
const topo = simplify(presimplify(require(nm + '/world-atlas/countries-50m.json')), 0.012);
const geo = feature(topo, topo.objects.countries);
const arr = n => Math.round(n * 100) / 100;
geo.features = geo.features.filter(f => f.properties.name !== 'Antarctica' && f.geometry).map(f => {
  let polys = f.geometry.type === 'Polygon' ? [f.geometry.coordinates] : f.geometry.coordinates;
  // Un contour qui passe la ligne de changement de date est déroulé au-delà de 180°,
  // sinon il traverse toute la carte.
  polys = polys.map(p => p.map(r => {
    const xs = r.map(c => c[0]);
    return Math.max(...xs) - Math.min(...xs) > 180 ? r.map(([x, y]) => [x < 0 ? x + 360 : x, y]) : r;
  }));
  polys = polys.map(p => p.map(r => r.map(([x, y]) => [arr(x), arr(y)])
      .filter((c, i, t) => !i || c[0] !== t[i - 1][0] || c[1] !== t[i - 1][1])).filter(r => r.length > 3)).filter(p => p.length);
  return { type: 'Feature', properties: {}, geometry: { type: 'MultiPolygon', coordinates: polys } };
}).filter(f => f.geometry.coordinates.length);
require('fs').writeFileSync(sortie, JSON.stringify({ type: 'FeatureCollection', features: geo.features }));
