// Which language the engine speaks (GymFree addition). The app works out the device's language
// (Locale.preferredLanguages, matched to one GymFree has packs for) and asks here what to load:
// a profile that never picked a language (`langAuto`, set on every new profile, see actions.js
// load) follows the device; a profile that did (an openGym backup with `lang` chosen in its
// Settings) keeps its own. openGym's per-language display switches come along: `enParens`
// (show the English name in parentheses after a translated one, on unless turned off) and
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
  const device = system && LANGS[system] ? system : 'en'
  const own = typeof S.lang === 'string' && LANGS[S.lang] ? S.lang : null
  const lang = S.langAuto === true || !own ? device : own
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
