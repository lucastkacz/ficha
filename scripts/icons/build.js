// Renders the app icons' layers, Ficha's and Ficha Dev's, from their SVG sources (ADR 0051).
//
// node scripts/icons/build.js, from anywhere: for each Icon Composer document, App/AppIcon.icon and
//   App/AppIcon-Dev.icon, reads its icon.json, and for each layer's image-name, <name>.png, renders
//   scripts/icons/layers/<name>.svg at 1024 × 1024 on a clear background into the document's
//   Assets/<name>.png, then deletes any other file in its Assets, which icon.json no longer names.
//   Each icon.json is the one list of the layers its document holds, top first: to add, take out or
//   reorder a layer, change it there, and to change a drawing, change its SVG; then run this again
//   and commit the PNGs.
// node scripts/icons/build.js --preview <dir>: composes each document's layers from the PNGs its
//   Assets hold, in icon.json's order, over its fill, under a rounded square, at 1024, 128, 32 and
//   16 px, Ficha's beside Ficha Dev's, as one picture, <dir>/icons.png.
//
// Standard: Icon Composer's documents, icon.json beside an Assets folder of the layers' images, whose
// keys are those Icon Composer writes (Apple documents the format no further); and Playwright's
// Chromium, which the mocks' tools render with (mockups/tools/shoot.js), so no new dependency.
// Our own: the drawings, raster layers with their own light and no glass; their SVG sources and this
// tool; and the preview, whose rounded square only stands in for macOS's mask: the real mask, the
// group's shadow, the glass and the Dark, Clear and Tinted icon styles are macOS's, which only the
// icon in the Dock and in Finder shows.
//
// The drawings keep their physical sides in every language, the bolt at the brain's left and the DEV
// band across the top right, since macOS never mirrors an app icon (CODING_STANDARDS.md's UI).
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');

const repo = path.resolve(__dirname, '..', '..');
const sources = path.join(__dirname, 'layers');
const SIDE = 1024;
const PREVIEW_SIZES = [1024, 128, 32, 16];
// The documents project.yml picks, by their folders in the repo, with the name the preview gives each.
const DOCUMENTS = [
  { folder: 'App/AppIcon.icon', title: 'Ficha' },
  { folder: 'App/AppIcon-Dev.icon', title: 'Ficha Dev' },
];

const fail = (what) => {
  console.error(`${what} (docs/development.md, "The app icons").`);
  process.exit(1);
};

const args = process.argv.slice(2);
const previewDir = args[0] === '--preview' ? args[1] : undefined;
if (!(args.length === 0 || (args.length === 2 && previewDir))) {
  console.error('Usage: node scripts/icons/build.js, which renders the app icons\' layers, or node scripts/icons/build.js --preview <dir>, which draws them composed into <dir>/icons.png (docs/development.md, "The app icons").');
  process.exit(2);
}

let chromium;
try {
  ({ chromium } = require('playwright'));
} catch (e) {
  fail("Couldn't load Playwright, which build.js renders with. Run it where PLIEGO.md's Where it runs gives the web mocks' pictures, which has Node and Playwright's Chromium");
}

// The layers a document's icon.json lists, top first, each with its image's name and its source.
function readDocument({ folder, title }) {
  const file = path.join(repo, folder, 'icon.json');
  let json;
  try {
    json = JSON.parse(fs.readFileSync(file, 'utf8'));
  } catch (e) {
    fail(`Couldn't read ${folder}/icon.json: ${e.message}. Open the document in Icon Composer, or fix its JSON by hand, and run build.js again`);
  }
  if (!Array.isArray(json.groups) || json.groups.some((g) => !Array.isArray(g.layers))) {
    fail(`${folder}/icon.json has no groups with layers. Give it the layers its icon is drawn from, as #596 lists them, and run build.js again`);
  }
  const layers = json.groups.flatMap((g) => g.layers).map((layer) => {
    const image = layer['image-name'];
    if (typeof image !== 'string' || !image.endsWith('.png')) {
      fail(`${folder}/icon.json names the layer ${JSON.stringify(layer.name)} with the image ${JSON.stringify(image)}, and each layer is a PNG this tool renders from its SVG. Name its image <name>.png, for scripts/icons/layers/<name>.svg, and run build.js again`);
    }
    const source = path.join(sources, `${path.basename(image, '.png')}.svg`);
    return { image, source };
  });
  if (layers.length === 0) {
    fail(`${folder}/icon.json lists no layers. Give it the layers its icon is drawn from, as #596 lists them, and run build.js again`);
  }
  return { folder, title, fill: json.fill, layers, assets: path.join(repo, folder, 'Assets') };
}

// The CSS background icon.json's fill stands for: a linear gradient from its start to its stop point,
// in the icon's coordinates, 0 to 1 from the top left, or a solid color.
function cssFill(fill, folder) {
  const color = (c) => {
    const m = /^(?:srgb|extended-srgb):([\d.]+),([\d.]+),([\d.]+),([\d.]+)$/.exec(c || '');
    if (!m) fail(`${folder}/icon.json's fill has the color ${JSON.stringify(c)}, which the preview can't read. Give it an srgb color, as Icon Composer writes one, such as srgb:0.5,0.1,0.2,1, and run build.js again`);
    const [r, g, b] = m.slice(1, 4).map((v) => Math.round(Number(v) * 255));
    return `rgba(${r}, ${g}, ${b}, ${Number(m[4])})`;
  };
  if (!fill) return 'transparent';
  if (fill.solid) return color(fill.solid);
  const stops = fill['linear-gradient'];
  const { start, stop } = fill.orientation || {};
  if (!Array.isArray(stops) || stops.length !== 2 || !start || !stop) {
    fail(`${folder}/icon.json's fill is neither a solid color nor a linear gradient of two colors with an orientation, which the preview draws. Give it one, and run build.js again`);
  }
  // CSS measures a gradient's angle clockwise from the top, along a line through the center whose
  // length covers the square; each point's place on it is its projection.
  const dx = stop.x - start.x;
  const dy = stop.y - start.y;
  const angle = Math.atan2(dx, -dy);
  const dir = { x: Math.sin(angle), y: -Math.cos(angle) };
  const length = Math.abs(dir.x) + Math.abs(dir.y);
  const at = (p) => (((p.x - 0.5) * dir.x + (p.y - 0.5) * dir.y) / length + 0.5) * 100;
  return `linear-gradient(${(angle * 180) / Math.PI}deg, ${color(stops[0])} ${at(start)}%, ${color(stops[1])} ${at(stop)}%)`;
}

// Renders each layer's SVG into its document's Assets, and deletes the files icon.json doesn't name.
async function build(browser, documents) {
  for (const doc of documents) {
    for (const { source } of doc.layers) {
      if (!fs.existsSync(source)) {
        fail(`${doc.folder}/icon.json names ${path.basename(source, '.svg')}.png, which has no source at ${path.relative(repo, source)}. Add the SVG it is drawn from there, 1024 × 1024, or take the layer out of icon.json, and run build.js again`);
      }
    }
  }
  const page = await browser.newPage({ viewport: { width: SIDE, height: SIDE }, deviceScaleFactor: 1 });
  for (const doc of documents) {
    fs.mkdirSync(doc.assets, { recursive: true });
    for (const { image, source } of doc.layers) {
      await page.goto(pathToFileURL(source).href);
      const size = await page.evaluate(() => {
        const svg = document.documentElement;
        return { tag: svg.tagName, width: svg.getAttribute('width'), height: svg.getAttribute('height') };
      });
      if (size.tag !== 'svg' || size.width !== String(SIDE) || size.height !== String(SIDE)) {
        fail(`${path.relative(repo, source)} isn't an SVG of ${SIDE} × ${SIDE}, as each layer's source is: its root is <${size.tag}> with width ${size.width} and height ${size.height}. Draw it on a ${SIDE} × ${SIDE} square, and run build.js again`);
      }
      await page.screenshot({ path: path.join(doc.assets, image), omitBackground: true, clip: { x: 0, y: 0, width: SIDE, height: SIDE } });
      console.log(`${doc.folder}/Assets/${image}, from ${path.relative(repo, source)}`);
    }
    const named = new Set(doc.layers.map((l) => l.image));
    for (const file of fs.readdirSync(doc.assets)) {
      if (file.startsWith('.') || named.has(file)) continue;
      fs.rmSync(path.join(doc.assets, file), { recursive: true });
      console.log(`${doc.folder}/Assets/${file} deleted: its icon.json doesn't name it`);
    }
  }
  await page.close();
}

// Draws each document's layers composed, at each preview size, into <dir>/icons.png.
async function preview(browser, documents, dir) {
  const icon = (doc, side) => {
    // icon.json lists its layers top first, and the page stacks later elements on top.
    const layers = [...doc.layers].reverse().map(({ image }) => {
      const file = path.join(doc.assets, image);
      if (!fs.existsSync(file)) fail(`${doc.folder}/Assets has no ${image}, which its icon.json names. Run node scripts/icons/build.js first, then the preview again`);
      return `<img src="data:image/png;base64,${fs.readFileSync(file).toString('base64')}" width="${side}" height="${side}">`;
    });
    return `<figure><div class="icon" style="width:${side}px;height:${side}px;background:${cssFill(doc.fill, doc.folder)}">${layers.join('')}</div><figcaption>${side}</figcaption></figure>`;
  };
  const columns = documents.map((doc) => `<section><h1>${doc.title}</h1>${icon(doc, PREVIEW_SIZES[0])}<div class="small">${PREVIEW_SIZES.slice(1).map((side) => icon(doc, side)).join('')}</div></section>`);
  // The rounded square, 22.5% of the side, only stands in for macOS's mask: see the header.
  const html = `<!doctype html><html><head><meta charset="utf-8"><style>
body{margin:0;padding:32px;background:#d9d9de;font:20px system-ui,sans-serif;color:#222;display:flex;gap:64px;width:max-content}
h1{font-size:28px;margin:0 0 16px}figure{margin:0}figcaption{margin-top:8px}
.icon{position:relative;overflow:hidden;border-radius:22.5%}.icon img{position:absolute;inset:0}
.small{display:flex;gap:48px;align-items:flex-end;margin-top:32px}
</style></head><body>${columns.join('')}</body></html>`;
  const page = await browser.newPage({ viewport: { width: 800, height: 600 }, deviceScaleFactor: 1 });
  await page.setContent(html);
  await page.evaluate(() => Promise.all([...document.images].map((img) => img.decode())));
  fs.mkdirSync(dir, { recursive: true });
  const out = path.join(dir, 'icons.png');
  await page.screenshot({ path: out, fullPage: true });
  await page.close();
  console.log(`${out}: ${documents.map((d) => d.title).join(' beside ')}, at ${PREVIEW_SIZES.join(', ')} px`);
}

(async () => {
  const documents = DOCUMENTS.map(readDocument);
  let browser;
  try {
    browser = await chromium.launch();
  } catch (e) {
    fail(`Chromium didn't launch: ${e.message.split('\n')[0]}. Run build.js where PLIEGO.md's Where it runs gives the web mocks' pictures, which has Playwright's Chromium`);
  }
  try {
    if (previewDir) await preview(browser, documents, path.resolve(previewDir));
    else await build(browser, documents);
  } catch (e) {
    await browser.close();
    fail(`Rendering failed: ${e.message.split('\n')[0]}. Check the layers' SVGs open in a browser, and run build.js again`);
  }
  await browser.close();
})();
