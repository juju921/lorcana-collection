// Convertit les SVG d'outils/illustrations.py en WebP. Usage : node illustrations.js DOSSIER_SVG DOSSIER_SORTIE
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
(async () => {
  const [, , entree, sortie] = process.argv;
  const police = fs.readFileSync(path.join(__dirname, '../encre-et-or/assets/fonts/marcellus-latin-400-normal.woff2')).toString('base64');
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1600, height: 900 } });
  for (const f of fs.readdirSync(entree).filter(f => f.endsWith('.svg'))) {
    await p.setContent(`<style>@font-face{font-family:Marcellus;src:url(data:font/woff2;base64,${police})}body{margin:0}svg{display:block}</style>` + fs.readFileSync(path.join(entree, f), 'utf8'));
    await p.evaluate(() => document.fonts.ready);
    const png = (await p.screenshot()).toString('base64');
    const webp = await p.evaluate(async d => {
      const i = new Image(); i.src = 'data:image/png;base64,' + d; await i.decode();
      const c = document.createElement('canvas'); c.width = 1600; c.height = 900; c.getContext('2d').drawImage(i, 0, 0);
      return c.toDataURL('image/webp', .84).split(',')[1];
    }, png);
    fs.writeFileSync(path.join(sortie, f.replace('.svg', '.webp')), Buffer.from(webp, 'base64'));
  }
  await b.close();
})();
