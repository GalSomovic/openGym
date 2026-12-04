// The exercise library: openGym's Library screen (views/Library.jsx) and the exercise detail,
// headless. The catalogue crosses to Swift once; searches return ids into it.
import { need } from './actions.js'
import { BODYPARTS, EXIDX, allExercises, equipmentOf, searchExercises, isCardio } from '../../frontend/src/lib/exercises.js'
import { activeProfile, exAvailable, ALL_EQUIPMENT } from '../../frontend/src/lib/equipment.js'
import { bestWeightFor, exNoteFor, setLabel } from '../../frontend/src/lib/history.js'
import { fmtDate } from '../../frontend/src/lib/format.js'
import { speedUnitOf } from '../../frontend/src/lib/speed.js'
import { t, instrFor, exerciseNameFor, exerciseNameClass } from './i18n-native.js'
import { isFav, toggleFav, sortFavouritesFirst } from '../../frontend/src/lib/favourites.js'
import { smOf } from '../../frontend/src/lib/exercises.js'
import { exerciseHistory } from '../../frontend/src/lib/exercise-history.js'
import { MUSCLES, MUSCLE_NAME, musclesOf } from '../../frontend/src/lib/muscles.js'

// `n` stays openGym's English name (what is stored and searched); `name` is the display name
// in the current language. Names in a language written lower case get every word capitalised
// (openGym's CSS `capitalize`, exerciseNameClass), the way the app always cased the English
// ones: the first letter of each space-separated word ("3/4 Sit-up"), and of the English name
// in parentheses after a translated one ("Supino Com Barra (Barbell Bench Press)").
const capWords = s => s.split(' ').map(w => w.replace(/^(\(?)(\p{Ll})/u, (m, p, c) => p + c.toUpperCase())).join(' ')
export const displayName = e => (exerciseNameClass(e) ? capWords(exerciseNameFor(e)) : exerciseNameFor(e))

const brief = e => ({
  id: e.id, n: e.n, name: displayName(e), bp: e.bp, eq: e.eq, tg: e.tg || null, sm: smOf(e),
  custom: !!e.custom, cardio: isCardio(e.id),
})

/** Every exercise, custom ones first, in the catalogue's order. */
export function catalogue() {
  return allExercises(need()).map(brief)
}

export function bodyParts() {
  return BODYPARTS
}

/**
 * Library.jsx filtering: search, body part, then the equipment profile (unless `showAll`), then
 * the equipment chip, favourites first. An equipment choice the search narrowed away is dropped
 * for this view only, so the list never dead-ends.
 */
export function browse({ q = '', bp = '', eq = '', showAll = false } = {}) {
  const S = need()
  const profile = activeProfile(S)
  const base = searchExercises(allExercises(S).filter(e => !bp || e.bp === bp), q)
  const eqFiltered = (profile && !showAll) ? base.filter(e => exAvailable(S, e)) : base
  const equipment = equipmentOf(eqFiltered)
  const eqOn = equipment.includes(eq) ? eq : ''
  const list = sortFavouritesFirst(eqOn ? eqFiltered.filter(e => e.eq === eqOn) : eqFiltered, S)
  return { ids: list.map(e => e.id), equipment, eq: eqOn, profile: profile ? profile.name : null }
}

/** One exercise in full: instructions, muscles, best weight, favourite. */
export function detail(id) {
  const S = need()
  const e = EXIDX[id]
  if (!e) return null
  return {
    ...brief(e), st: instrFor(e), desc: e.desc || null, secondaries: e.secondaries || null,
    best: bestWeightFor(S, id), fav: isFav(S, id), note: exNoteFor(S, id),
  }
}

/**
 * Every catalogue word the screens show on its own, translated: body parts, equipment, target
 * and secondary muscles (by their English catalogue value) and the body map's muscles (by slug,
 * as MUSCLE_NAME names them). `{ english: translated }`, for chips, tags and subtitles.
 */
export function labels() {
  const out = {}
  const add = k => { if (k && !(k in out)) out[k] = t(k) }
  for (const e of allExercises(need())) { add(e.bp); add(e.eq); add(e.tg); add(e.mg); smOf(e).forEach(add) }
  BODYPARTS.forEach(add)
  ALL_EQUIPMENT.forEach(add)
  for (const slug of MUSCLES) out[slug] = t(MUSCLE_NAME[slug] || slug)
  return out
}

/** Best weights for the rows on screen (Library shows them as a tag). */
export function bests(ids) {
  const S = need()
  return Object.fromEntries([].concat(ids).map(id => [id, bestWeightFor(S, id)]).filter(([, w]) => w > 0))
}

/** The standing note for an exercise ("seat 4, pin 7"); empty clears it. */
export function setExerciseNote(id, text) {
  const S = need()
  const v = (text || '').trim()
  S.exNotes = { ...(S.exNotes || {}) }
  if (v) S.exNotes[id] = v; else delete S.exNotes[id]
  return true
}

export function toggleFavourite(id) {
  return toggleFav(need(), id)
}

/** The exercise's past sessions, newest first, as lines to show: date, PR mark, the sets. */
export function historyLines(id) {
  const S = need()
  const h = exerciseHistory(S, id)
  return h.sessions.map(s => ({
    title: fmtDate(s.d, true, true) + (s.pr ? ' · ' + t('PR') : ''),
    sets: s.sets.map(r => setLabel(id, r, s.target, speedUnitOf(S))).join(', '),
    pr: !!s.pr,
  }))
}

/**
 * components/MuscleExplorer.jsx: browse the catalogue by muscle. Every muscle with how many
 * exercises train it (after the equipment profile, unless `showAll`), and for the `selected`
 * one its exercises, searched by `q`, favourites first, each marked primary or secondary.
 */
export function byMuscle({ selected = null, q = '', showAll = false } = {}) {
  const S = need()
  const profile = activeProfile(S)
  const all = allExercises(S)
  const catalog = (profile && !showAll) ? all.filter(e => exAvailable(S, e)) : all
  const counts = Object.fromEntries(MUSCLES.map(m => [m, catalog.filter(e => musclesOf(e)[m]).length]))
  const sel = MUSCLES.includes(selected) ? selected : null
  const list = sel ? sortFavouritesFirst(searchExercises(catalog.filter(e => musclesOf(e)[sel]), q), S) : []
  return {
    muscles: MUSCLES.map(slug => ({ slug, name: t(MUSCLE_NAME[slug]), count: counts[slug] })),
    selected: sel,
    title: sel ? t('Exercises for {0}', t(MUSCLE_NAME[sel])) : null,
    prompt: t('Choose a muscle to see exercises that train it.'),
    exercises: list.map(e => ({
      id: e.id,
      line: `${t(musclesOf(e)[sel] === 1 ? 'Primary target' : 'Also trains')} · ${t(MUSCLE_NAME[e.tg] || e.tg || e.bp)} · ${t(e.eq)}`,
    })),
    profile: profile ? profile.name : null,
  }
}
