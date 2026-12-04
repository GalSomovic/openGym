// The engine's language packs: one JSON file per language next to engine.js, which the app reads
// when it switches language and hands to i18n-native.js setLangPacksJSON. Kept out of engine.js
// so the bundle stays English-sized and only the language in use is ever parsed.
//
//   node gen-i18n.mjs   → apple/OpenGymCore/Sources/OpenGymCore/Resources/i18n/<lang>.json
//
// A pack is { ui, instr, names }, merged from, in order (later wins):
//   ui     openGym's frontend/src/locales/<l>.js, only the strings the bundled engine contains
//          (the rest belong to openGym's React screens, which the app does not ship);
//          i18n/ui/<l>.json, the same openGym strings for the languages openGym lacks (he, ja), or
//          overrides of openGym's (fr: the formal « vous » the rest of GymFree uses);
//          i18n/gf/<l>.json, GymFree's own engine strings (keys in i18n/gf-source.json).
//   names  openGym's frontend/src/exercise-names/<l>.js; i18n/names/<l>.json, catalogue names for
//          the languages openGym has none for; i18n/extras/<l>.json, GymFree's extra exercises.
//   instr  openGym's frontend/src/instr/<l>.js (European Portuguese, which openGym has none for,
//          reads the Brazilian text rather than English); i18n/instr/<l>.json, catalogue
//          instructions for languages openGym has none for; i18n/extras/<l>.json steps.
// Run by build.sh after rolldown, since the ui filter reads the finished engine.js.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const here = path.dirname(fileURLToPath(import.meta.url))
const FE = path.resolve(here, '../../frontend/src')
const GF = path.resolve(here, 'i18n')
const OUT = path.resolve(here, '../OpenGymCore/Sources/OpenGymCore/Resources/i18n')
const ENGINE = path.resolve(here, '../OpenGymCore/Sources/OpenGymCore/Resources/engine.js')

/** Every language with a pack: openGym's 16 plus Hebrew and Japanese (en needs none). */
export const PACK_LANGS = ['ar', 'de', 'es', 'fr', 'hi', 'hu', 'it', 'ko', 'pl', 'pt', 'pt-BR', 'ru', 'th', 'tr', 'uk', 'zh', 'he', 'ja']
/** The packs the app ships: the languages its screens are translated into (the String Catalogs).
 *  The rest stay buildable here and join once their screens are translated too. */
export const SHIP_LANGS = ['fr', 'he', 'ru']

// Where a language without an instruction pack of its own borrows one, rather than going English.
const INSTR_FALLBACK = { pt: 'pt-BR' }

async function moduleDefault(file) {
  if (!fs.existsSync(file)) return null
  return (await import(pathToFileURL(file).href)).default
}
function json(file) {
  return fs.existsSync(file) ? JSON.parse(fs.readFileSync(file, 'utf8')) : null
}
const orNull = o => (o && Object.keys(o).length ? o : null)

/** GymFree's own engine strings: { keys, notes } (keys are the English source strings). */
export const gfSource = () => json(path.join(GF, 'gf-source.json'))

/**
 * One language's pack. `keepUi(key)` (optional) limits openGym's UI strings to the ones the
 * engine uses; GymFree's own strings are always kept.
 */
export async function packFor(l, { keepUi = null } = {}) {
  const keep = o => Object.fromEntries(Object.entries(o || {}).filter(([k]) => !keepUi || keepUi(k)))
  const extras = json(path.join(GF, 'extras', l + '.json')) || {}
  const ui = {
    ...keep(await moduleDefault(path.join(FE, 'locales', l + '.js'))),
    ...keep(json(path.join(GF, 'ui', l + '.json'))),
    ...(json(path.join(GF, 'gf', l + '.json')) || {}),
  }
  const names = {
    ...(await moduleDefault(path.join(FE, 'exercise-names', l + '.js'))),
    ...json(path.join(GF, 'names', l + '.json')),
    ...Object.fromEntries(Object.entries(extras).filter(([, e]) => e.n).map(([id, e]) => [id, e.n])),
  }
  const instr = {
    ...((await moduleDefault(path.join(FE, 'instr', l + '.js')))
      || (INSTR_FALLBACK[l] && await moduleDefault(path.join(FE, 'instr', INSTR_FALLBACK[l] + '.js')))),
    ...json(path.join(GF, 'instr', l + '.json')),
    ...Object.fromEntries(Object.entries(extras).filter(([, e]) => e.st?.length).map(([id, e]) => [id, e.st])),
  }
  return { ui, instr: orNull(instr), names: orNull(names) }
}

/** Whether `s` occurs in the bundle as a whole string literal (or a whole data value). */
export function literalIn(source) {
  return s => {
    const esc = JSON.stringify(s).slice(1, -1)
    return [s, esc].some(v => source.includes('"' + v + '"') || source.includes("'" + v + "'") || source.includes('`' + v + '`'))
  }
}

async function main() {
  const keepUi = literalIn(fs.readFileSync(ENGINE, 'utf8'))
  fs.mkdirSync(OUT, { recursive: true })
  for (const f of fs.readdirSync(OUT)) if (f.endsWith('.json')) fs.rmSync(path.join(OUT, f))
  let total = 0
  for (const l of SHIP_LANGS) {
    const pack = await packFor(l, { keepUi })
    const text = JSON.stringify(pack)
    fs.writeFileSync(path.join(OUT, l + '.json'), text)
    total += Buffer.byteLength(text)
  }
  console.log(`i18n packs: ${SHIP_LANGS.length} languages, ${total} bytes`)
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) await main()
