// Stands in for frontend/src/lib/i18n.js inside the engine. The web module lazy-loads its
// language packs with Vite's import.meta.glob and subscribes React to changes; neither exists
// in JavaScriptCore. Here the app hands the packs over itself (setLangPacks / setLangPacksJSON),
// read from the per-language JSON files gen-i18n.mjs writes next to engine.js, and everything
// else is openGym's own i18n-core.
import {
  LANGS, INSTR_LANGS, EXERCISE_NAME_LANGS, DATE_LOCALES, DERIVED_LOCALES, RTL_LANGS, CASED_NAME_LANGS,
  getLang, dateLocale, t, instrFor, exerciseNameFor, exerciseNameSearchText, getVersion,
  baseLang, derivePack, _setLangState, exerciseNameClass,
} from '../../frontend/src/lib/i18n-core.js'

export {
  LANGS, INSTR_LANGS, EXERCISE_NAME_LANGS, DATE_LOCALES, DERIVED_LOCALES, RTL_LANGS, CASED_NAME_LANGS,
  getLang, dateLocale, t, instrFor, exerciseNameFor, exerciseNameSearchText, exerciseNameClass, baseLang, getVersion,
}

/* ------------------------------ GymFree's languages ------------------------------ */

// GymFree speaks openGym's languages plus Hebrew and Japanese. i18n-core's tables are exported
// constants, so they are extended here, in place, rather than by editing openGym's file: every
// openGym reader (t, dateLocale, the RTL check, the pack gates in _setLangState) sees the same
// objects. Module bodies all run when the bundle loads, before the app calls anything.
export const GF_LANGS = { he: 'עברית', ja: '日本語' }
Object.assign(LANGS, GF_LANGS)
RTL_LANGS.add('he')
Object.assign(DATE_LOCALES, { he: 'he-IL', ja: 'ja-JP' })

// GymFree ships exercise names and instructions for every language (its own extra exercises in
// all of them, and catalogue names openGym lacks), so every language may receive name and
// instruction packs. A pack need not be complete: instrFor and exerciseNameFor fall back to the
// English text one exercise at a time, exactly as openGym does for its partial German names.
for (const l of Object.keys(LANGS)) {
  if (l === 'en' || DERIVED_LOCALES[l]) continue
  if (!INSTR_LANGS.includes(l)) INSTR_LANGS.push(l)
  if (!EXERCISE_NAME_LANGS.includes(l)) EXERCISE_NAME_LANGS.push(l)
}
// Turkish names are written in their own casing (title case with İ/ı): title-casing them again
// in JavaScript would turn "i" into "I" rather than "İ".
if (!CASED_NAME_LANGS.includes('tr')) CASED_NAME_LANGS.push('tr')

/** The languages the app can be in: LANGS' keys ('en', 'de', 'de-CH', … 'he', 'ja'). */
export const languages = () => Object.keys(LANGS)

/** Switches language with packs the app loaded (null for English or a pack it lacks). */
export function setLangPacks(l, dict, instr, names, showEn = true, enOnly = false) {
  if (!LANGS[l]) l = 'en'
  _setLangState(l, derivePack(l, dict || {}), derivePack(l, instr || null), derivePack(l, names || null), showEn !== false, enOnly === true)
  return getLang()
}

/**
 * The same, with one language's pack file as the app read it: the JSON text of
 * `{ ui: { source: target }, instr: { exId: [steps] } | null, names: { exId: name } | null }`
 * (gen-i18n.mjs). Null or '' goes back to English. Parsing here keeps a megabyte of
 * instructions from crossing the Swift boundary as a JavaScript literal.
 */
export function setLangPacksJSON(l, json, showEn = true, enOnly = false) {
  let pack = null
  try { pack = json ? (typeof json === 'string' ? JSON.parse(json) : json) : null } catch { pack = null }
  if (!pack) return setLangPacks(l, null, null, null, showEn, enOnly)
  return setLangPacks(l, pack.ui || null, pack.instr || null, pack.names || null, showEn, enOnly)
}

/**
 * t() for a word whose English is ambiguous: looks up `context|source` (GymFree's packs key it
 * so) and falls back to the English source, never to openGym's entry for the bare word:
 * openGym's 'Light' is the colour theme, a planner session called Light is
 * tc('session', 'Light') → 'Leicht', not 'Hell'.
 */
export function tc(context, s, ...args) {
  const key = context + '|' + s
  const v = t(key, ...args)
  if (v !== key) return v
  let out = s
  for (let i = 0; i < args.length; i++) out = out.replaceAll('{' + i + '}', args[i])
  return out
}

/** Whether the current language is written right to left. */
export const isRTL = () => RTL_LANGS.has(getLang())

// The web signature, for any lib module that calls it: without packs it can only go English.
export async function setLang(l) { return setLangPacks(l, null, null, null) }
export const useLang = () => getVersion()
