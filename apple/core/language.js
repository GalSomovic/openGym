// Which language the engine speaks (GymFree addition). The app works out the language its screens
// are shown in (EngineLanguage.device: the app's own localisation, which iOS sets per app in
// Settings → GymFree → Language) and the engine always follows it, so exercise names and the
// screens around them never disagree. A `lang` an openGym backup carries is ignored; GymFree has
// no language picker of its own. openGym's per-language display switches still apply:
// `enParens` (the English name in parentheses after a translated one, on unless turned off) and
// `enOnly` (English exercise names only).
import { need } from './actions.js'
import { LANGS, baseLang, getLang, dateLocale, isRTL, setLangPacksJSON } from './i18n-native.js'

/**
 * What to load for the device language `system` (a LANGS key, or null for English):
 * `{ lang, pack, showEn, enOnly }`. `pack` is the language whose pack file holds the strings
 * (de-CH reads de's), null for English.
 */
export function resolve(system = null) {
  const S = need()
  const lang = system && LANGS[system] ? system : 'en'
  const base = baseLang(lang)
  return {
    lang,
    pack: lang === 'en' ? null : base,
    showEn: S.enParens?.[base] ?? true,
    enOnly: S.enOnly?.[base] === true,
  }
}

/** Switches to `lang` with its pack file's JSON text (null for English). Returns `current()`. */
export function apply(lang, json = null, showEn = true, enOnly = false) {
  setLangPacksJSON(lang, json, showEn, enOnly)
  return current()
}

/** The language in use, its writing direction and the locale dates and numbers follow. */
export function current() {
  return { lang: getLang(), rtl: isRTL(), locale: dateLocale() }
}
