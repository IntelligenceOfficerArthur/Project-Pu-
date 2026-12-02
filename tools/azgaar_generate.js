// Generates a world with Azgaar's Fantasy Map Generator (the public web app)
// and saves its full JSON export, for tools/import_azgaar.py.
//
//   node tools/azgaar_generate.js <template> <seed> <tag> ['{"mapSize":70,"latitude":40}']
//
// Writes azgaar_<tag>.png (a screenshot) and export_<tag>.json in the current
// folder. Needs Playwright with Chromium and network access to azgaar.github.io.
// The extra JSON sets more Azgaar options ("pins"): mapSize (percent of the
// globe the map covers) and latitude decide the climate. The current world:
//   node tools/azgaar_generate.js continents 542125146 D '{"mapSize":70,"latitude":40}'
// (Azgaar picks a new seed when options change; the one used is printed: 578824314.)
const { chromium } = require('playwright');
const template = process.argv[2] || 'oldWorld';
const seed = process.argv[3] || '';
const tag = process.argv[4] || template;
const extra = JSON.parse(process.argv[5] || '{}');
(async () => {
  const browser = await chromium.launch();
  const ctx = await browser.newContext({ viewport: { width: 2000, height: 1000 }, acceptDownloads: true });
  const page = await ctx.newPage();
  page.on('pageerror', e => console.log('PAGEERROR', String(e).slice(0, 200)));
  await page.goto('https://azgaar.github.io/Fantasy-Map-Generator/' + (seed ? '?seed=' + seed : ''), { waitUntil: 'domcontentloaded', timeout: 90000 });
  await page.waitForFunction(() => window.FMG && window.pack && window.pack.cells && window.pack.cells.i.length > 0, null, { timeout: 120000 });
  await page.waitForTimeout(3000);
  await page.evaluate(([t, ex]) => { const P = FMG.Pins; P.set('points', 13); P.set('template', t); P.set('mapWidth', 2000); P.set('mapHeight', 1000); P.set('culturesSet', 'world'); P.set('cultures', 26); P.set('statesNumber', 28); for (const [k, v] of Object.entries(ex)) P.set(k, v); }, [template, extra]);
  const before = await page.evaluate(() => pack.cells.i.length);
  await page.evaluate(() => FMG.regenerateMap('api'));
  await page.waitForFunction((b) => pack.cells.i.length !== b && pack.cells.i.length > 20000, before, { timeout: 240000 });
  await page.waitForTimeout(8000);
  const info = await page.evaluate(() => ({ cells: pack.cells.i.length, provinces: pack.provinces.length, states: pack.states.length,
    cultures: pack.cultures.length, template: options.generation ? options.generation.template : '?', w: options.map.graph.width, h: options.map.graph.height, seed: options.map.seed, geo: options.map.geography, climate: options.map.climate.temperature, prec: options.map.climate.precipitation }));
  console.log(JSON.stringify(info));
  await page.keyboard.press('Escape');
  await page.evaluate(() => { document.querySelectorAll('.ui-dialog').forEach(d => d.style.display = 'none'); });
  await page.waitForTimeout(1500);
  await page.screenshot({ path: 'azgaar_' + tag + '.png' });
  const dl = page.waitForEvent('download', { timeout: 120000 });
  await page.evaluate(async () => {
    const s = FMG.Services.ExportJson;
    const mod = typeof s === 'function' ? await s() : s;
    await mod.exportToJson('Full');
  });
  const d = await dl;
  await d.saveAs('export_' + tag + '.json');
  console.log('saved', 'export_' + tag + '.json');
  await browser.close();
})().catch(e => { console.log('ERR', String(e).slice(0, 400)); process.exit(1); });
