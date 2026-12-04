import { describe, it, expect, beforeAll, beforeEach, afterEach } from 'vitest'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import * as A from './actions.js'
import * as I from './i18n-native.js'
import * as LG from './language.js'
import * as L from './library.js'
import * as PL from './planner.js'
import { EXTRAS } from './extras.js'
import { EXTRAS_DVIDS } from './extras-dvids.js'
import { EXDB as BASE } from '../../frontend/src/lib/exercises-data.js'
import { EXIDX } from '../../frontend/src/lib/exercises.js'
import { PACK_LANGS, packFor, gfSource, literalIn } from './gen-i18n.mjs'

const here = path.dirname(fileURLToPath(import.meta.url))
const json = f => JSON.parse(fs.readFileSync(path.join(here, 'i18n', f), 'utf8'))
const exists = f => fs.existsSync(path.join(here, 'i18n', f))
const placeholders = s => (s.match(/\{\d\}/g) || []).sort().join()

const HEBREW = /[֐-׿]/
const ARABIC = /[؀-ۿ]/
const JAPANESE = /[぀-ヿ一-鿿]/

// Packs as the app hands them over, built from the same sources gen-i18n.mjs writes.
const packs = {}
const use = (l, pack = packs[l]) => I.setLangPacks(l, pack.ui, pack.instr, pack.names, true, false)
const name = id => L.catalogue().find(e => e.id === id).name

beforeAll(async () => { for (const l of ['he', 'ja', 'ar', 'de']) packs[l] = await packFor(l) })
beforeEach(() => A.load(null))
afterEach(() => I.setLangPacks('en', null, null, null))

describe('languages', () => {
  it('adds Hebrew and Japanese to openGym\'s, Hebrew and Arabic right to left', () => {
    expect(I.LANGS.he).toBe('עברית')
    expect(I.LANGS.ja).toBe('日本語')
    expect(I.RTL_LANGS.has('ar')).toBe(true)
    expect(I.RTL_LANGS.has('he')).toBe(true)
    expect(I.RTL_LANGS.has('ja')).toBe(false)
    I.setLangPacks('he', null, null, null)
    expect(I.dateLocale()).toBe('he-IL')
    expect(I.isRTL()).toBe(true)
    expect(LG.current()).toEqual({ lang: 'he', rtl: true, locale: 'he-IL' })
  })

  it('every language gets names and instructions, de-CH through German', () => {
    for (const l of PACK_LANGS) {
      expect(I.INSTR_LANGS, l).toContain(l)
      expect(I.EXERCISE_NAME_LANGS, l).toContain(l)
    }
    expect(I.baseLang('de-CH')).toBe('de')
  })
})

describe('setLangPacks with the shipped packs', () => {
  it('Hebrew: names, the extras\' instructions and UI strings', () => {
    use('he')
    expect(name('0025')).toMatch(HEBREW)            // barbell bench press
    expect(name('gf-plank')).toMatch(HEBREW)
    // English in parentheses after a translated name, openGym's default.
    expect(name('0025')).toMatch(/\(barbell bench press\)$/i)
    expect(L.detail('gf-plank').st.join(' ')).toMatch(HEBREW)
    expect(I.t('Monday')).toMatch(HEBREW)
    expect(I.t('barbell')).toMatch(HEBREW)
    expect(L.labels().barbell).toMatch(HEBREW)
    expect(L.labels()['upper-back']).toMatch(HEBREW)
  })

  it('Japanese: names, instructions and UI strings', () => {
    use('ja')
    expect(name('0025')).toMatch(JAPANESE)
    expect(L.detail('gf-squat').st[0]).toMatch(JAPANESE)
    expect(I.t('Exercises for {0}', 'X')).toMatch(JAPANESE)
    expect(I.t('Exercises for {0}', 'X')).toContain('X')
  })

  it('Arabic: openGym\'s names, instructions and strings plus GymFree\'s', () => {
    use('ar')
    expect(name('0025')).toMatch(ARABIC)
    expect(L.detail('0025').st[0]).toMatch(ARABIC)
    expect(L.detail('gf-plank').st[0]).toMatch(ARABIC)
    expect(I.t('Monday')).toMatch(ARABIC)
  })

  it('search finds an exercise by its translated name and by its English one', () => {
    use('he')
    const he = packs.he.names['0025'].split(' ')[0]
    expect(L.browse({ q: he }).ids).toContain('0025')
    expect(L.browse({ q: 'bench press' }).ids).toContain('0025')
  })

  it('names keep their language\'s casing: German and Turkish as written, others title-cased', () => {
    use('de')
    expect(name('0025')).toBe(`${packs.de.names['0025']} (barbell bench press)`)
    I.setLangPacks('es', null, null, { '0025': 'press de banca con barra' })
    expect(name('0025')).toBe('Press De Banca Con Barra (Barbell Bench Press)')
    I.setLangPacks('tr', null, null, { '0025': 'Halter ile Bench Press' })
    expect(name('0025')).toBe('Halter ile Bench Press (barbell bench press)')
  })

  it('a GymFree planner string comes back translated', () => {
    use('de')
    const plan = PL.generatePlan({ goal: 'muscle', experience: 'novice', days: 3, equipment: ['gym'] })
    expect(plan.name).toBe(packs.de.ui['Full Body 3×'])
    expect(plan.why.at(-1)).toBe(packs.de.ui['Each exercise uses a rep range: when every set reaches the top, add a little weight (or a harder version) and start from the bottom again.'])
    expect(plan.cardio.text).toBe(packs.de.ui['Aim for 150 minutes a week of moderate cardio (brisk walking, cycling), on other days or after lifting.'])
    use('he')
    const steady = PL.generatePlan({ goal: 'balance', steps: 5000 })
    expect(steady.why[0]).toMatch(HEBREW)
    expect(steady.cardio.stepsNote).toMatch(HEBREW)
  })

  it('an ambiguous session name reads the planner\'s own translation, not openGym\'s theme word', () => {
    use('de')
    expect(I.t('Light')).toBe(packs.de.ui.Light)       // openGym's colour theme
    expect(I.tc('session', 'Light')).toBe(packs.de.ui['session|Light'])
    expect(I.tc('session', 'Light')).not.toBe(packs.de.ui.Light)
    I.setLangPacks('de', {}, null, null)
    expect(I.tc('session', 'Light')).toBe('Light')
  })

  it('pack files round-trip through setLangPacksJSON', () => {
    I.setLangPacksJSON('ja', JSON.stringify(packs.ja))
    expect(name('0025')).toMatch(JAPANESE)
    I.setLangPacksJSON('en', null)
    expect(name('0025')).toBe('Barbell Bench Press')
  })
})

describe('fallbacks', () => {
  it('a language without packs is English throughout', () => {
    I.setLangPacks('ja', null, null, null)
    expect(I.getLang()).toBe('ja')
    expect(name('0025')).toBe('Barbell Bench Press')
    expect(L.detail('0025').st).toEqual(EXIDX['0025'].st)
    expect(I.t('Monday')).toBe('Monday')
    expect(PL.generatePlan({}).why.at(-1)).toMatch(/^Each exercise uses a rep range/)
  })

  it('an exercise a pack has no entry for keeps its English name and steps', () => {
    // A partial pack: steps for the plank only, a name for the plank only.
    I.setLangPacks('he', packs.he.ui, { 'gf-plank': packs.he.instr['gf-plank'] }, { 'gf-plank': 'פלאנק' })
    expect(L.detail('0025').st).toEqual(EXIDX['0025'].st)
    expect(L.detail('gf-plank').st[0]).toMatch(HEBREW)
    expect(name('0025')).toBe('Barbell Bench Press')
    expect(name('gf-plank')).toMatch(HEBREW)
  })

  it('an unknown language or unreadable pack file is English', () => {
    expect(I.setLangPacks('xx', { Monday: 'nope' }, null, null)).toBe('en')
    expect(I.t('Monday')).toBe('Monday')
    expect(I.setLangPacksJSON('de', '{not json')).toBe('de')
    expect(I.t('Monday')).toBe('Monday')
  })
})

describe('which language to load (language.js)', () => {
  it('a new profile follows the device', () => {
    expect(LG.resolve('he')).toEqual({ lang: 'he', pack: 'he', showEn: true, enOnly: false })
    expect(LG.resolve('de-CH')).toMatchObject({ lang: 'de-CH', pack: 'de' })
    expect(LG.resolve(null)).toMatchObject({ lang: 'en', pack: null })
    expect(LG.resolve('xx')).toMatchObject({ lang: 'en', pack: null })
  })

  it('follows the app language even when an openGym profile picked one; name switches still apply', () => {
    A.load(JSON.stringify({ lang: 'fr', enParens: { he: false }, enOnly: { he: false } }))
    expect(LG.resolve('he')).toEqual({ lang: 'he', pack: 'he', showEn: false, enOnly: false })
    A.load(JSON.stringify({ lang: 'en' }))
    expect(LG.resolve('fr')).toMatchObject({ lang: 'fr', pack: 'fr' })
  })
})

/* ------------------------------ the pack files themselves ------------------------------ */

describe('GymFree\'s pack files', () => {
  const source = gfSource()
  const extras = [...EXTRAS, ...EXTRAS_DVIDS]
  // exercises-data.js resolves to the catalogue with GymFree's extras here (aliases.mjs).
  const catalogueIds = BASE.map(e => e.id).filter(id => !id.startsWith('gf-'))

  it('GymFree\'s strings: every language, every key, placeholders intact', () => {
    for (const l of PACK_LANGS) {
      const pack = json(`gf/${l}.json`)
      expect(Object.keys(pack).sort(), l).toEqual([...source.keys].sort())
      for (const [k, v] of Object.entries(pack)) {
        expect(v.trim(), `${l} ${k}`).not.toBe('')
        expect(placeholders(v), `${l} ${k}`).toBe(placeholders(k))
        expect(v, `${l} ${k}`).not.toContain('session|')
      }
    }
  })

  it('every t() string in GymFree\'s modules is in openGym\'s packs or GymFree\'s', async () => {
    const de = (await import('../../frontend/src/locales/de.js')).default
    for (const f of fs.readdirSync(here).filter(f => f.endsWith('.js') && !f.includes('test'))) {
      const src = fs.readFileSync(path.join(here, f), 'utf8')
      for (const m of src.matchAll(/\bt\(\s*(['"`])((?:\\.|(?!\1).)*)\1/g)) {
        const k = m[2].replace(/\\'/g, "'")
        if (!k.includes('${')) expect(k in de || source.keys.includes(k), `${f}: ${k}`).toBe(true)
      }
    }
  })

  it('the extra exercises: a name and every step in every language', () => {
    for (const l of PACK_LANGS) {
      const pack = json(`extras/${l}.json`)
      for (const e of extras) {
        expect(pack[e.id]?.n?.trim(), `${l} ${e.id}`).toBeTruthy()
        expect(pack[e.id].st.length, `${l} ${e.id} steps`).toBe((e.st || []).length)
        expect(pack[e.id].st.every(s => s.trim()), `${l} ${e.id} steps`).toBe(true)
      }
      expect(Object.keys(pack).length, l).toBe(extras.length)
    }
  })

  it('catalogue names for the languages openGym has none for', () => {
    for (const l of ['pt', 'pl', 'tr', 'uk', 'zh', 'ko', 'hi', 'th', 'ar', 'he', 'ja']) {
      const pack = json(`names/${l}.json`)
      for (const id of catalogueIds) expect(pack[id]?.trim(), `${l} ${id}`).toBeTruthy()
    }
  })

  it('Hebrew and Japanese have every openGym string the engine uses', async () => {
    const engine = path.resolve(here, '../OpenGymCore/Sources/OpenGymCore/Resources/engine.js')
    const used = literalIn(fs.readFileSync(engine, 'utf8'))
    const de = (await import('../../frontend/src/locales/de.js')).default
    const needed = Object.keys(de).filter(used)
    for (const l of ['he', 'ja']) {
      expect(exists(`ui/${l}.json`), l).toBe(true)
      const pack = json(`ui/${l}.json`)
      for (const k of needed) {
        expect(pack[k]?.trim(), `${l} ${k}`).toBeTruthy()
        expect(placeholders(pack[k]), `${l} ${k}`).toBe(placeholders(k))
      }
    }
  })
})
