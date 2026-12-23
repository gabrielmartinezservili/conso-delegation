import { atom, read, update } from 'claude-code'
import type { Register, SessionRateLimit } from 'claude-code'

import type { Cle, Credits, Detail, Fenetre, Jauge, Jauges, Mesure, Modeles } from '../types'

const jauges = atom({ plugin: 'conso-delegation', key: 'jauges' } as const, {} as Jauges, {
  shape: 'jauges-1',
})

// The gauge whose details are open, if any.
const ouverte = atom({ plugin: 'conso-delegation', key: 'ouverte' } as const, null)

const modeles = atom({ plugin: 'conso-delegation', key: 'modeles' } as const, {} as Modeles, {
  shape: 'modeles-2',
})

// Only Windows sets USERPROFILE.
async function estWindows($: any): Promise<boolean> {
  return Boolean(await $.env.get('USERPROFILE'))
}

// The user folder, read every time so the plugin works on any computer.
async function maison($: any): Promise<string> {
  const dossier = ((await $.env.get('USERPROFILE')) ?? (await $.env.get('HOME')) ?? '') as string
  return dossier.replace(/\\/g, '/')
}

// The gauges chosen in the setup tool. Without a readable file: the default ones.
const ORIGINE: Cle[] = ['claude', 'codex', 'gemini', 'tiers']
const TOUTES: Cle[] = [...ORIGINE, 'openrouter']
const actives = atom({ plugin: 'conso-delegation', key: 'actives' } as const, ORIGINE, { shape: 'actives-1' })

const credits = atom({ plugin: 'conso-delegation', key: 'credits' } as const, {} as Credits, { shape: 'credits-1' })

async function lireChoix($: any): Promise<Cle[]> {
  try {
    const lu = JSON.parse((await $.fs.read(`${await maison($)}/.claude/conso-delegation.json`)) as string).jauges
    const choix = TOUTES.filter(c => lu.includes(c))
    return choix.length ? choix : ORIGINE
  } catch {
    return ORIGINE
  }
}

// Families, from lightest to heaviest. An unknown family goes first.
const POIDS = ['luna', 'haiku', 'hydrogen', 'terra', 'helium', 'sonnet', 'sol', 'neon', 'opus', 'carbon', 'astra', 'fable']
const poids = (nom: string) => POIDS.findIndex(f => nom.toLowerCase().includes(f))
const parPoids = (noms: string[]) => [...new Set(noms)].sort((a, b) => poids(a) - poids(b))

// Claude does not expose its list to plugins: families only, without version numbers.
const MODELES_CLAUDE = ['Haiku', 'Sonnet', 'Opus', 'Fable']

// The latest model of each visible Codex family.
function modelesCodex(texte: string): string[] {
  const recents = new Map<string, { version: number[]; nom: string }>()
  for (const m of JSON.parse(texte).models as any[]) {
    const lu = /^gpt-([\d.]+)-([a-z]+)$/.exec(m.slug)
    if (m.visibility !== 'list' || !lu) continue
    const version = lu[1]!.split('.').map(Number)
    const avant = recents.get(lu[2]!)
    const ecart = avant ? version[0]! - avant.version[0]! || (version[1] ?? 0) - (avant.version[1] ?? 0) : 1
    if (ecart > 0) recents.set(lu[2]!, { version, nom: String(m.display_name).replace(/-/g, ' ') })
  }
  return parPoids([...recents.values()].map(m => m.nom))
}

// `agy models`: one "id<tab>Name (Effort)" line per model.
function modelesAgy(texte: string): Modeles {
  const lignes = texte
    .split('\n')
    .map(l => l.trim().split('\t'))
    .filter(l => l.length === 2 && !l[0]!.includes('orchestrator'))
    .map(([id, nom]) => ({ id: id!, nom: nom!.replace(/\s*\([^)]*\)$/, '').replace(/^(Gemini|Claude) /, '') }))
  const gemini = parPoids(lignes.filter(l => l.id.startsWith('gemini')).map(l => l.nom))
  const tiers = parPoids(lignes.filter(l => !l.id.startsWith('gemini')).map(l => l.nom))
  return { ...(gemini.length ? { gemini } : {}), ...(tiers.length ? { tiers } : {}) }
}

// The theme gray is translucent: a border of the same color would show, so it is transparent.
const PISTE = 'promptBorder'
const SANS_BORD = '#00000000'

// Drawings follow the app theme, which reaches images through `prefers-color-scheme`.
const THEMES =
  '<style>.clair{fill:#e6e6e6}.gris{fill:#a1a1a1}.bord{stroke:#515151}' +
  '@media (prefers-color-scheme: light){.clair{fill:#1f1f1e}.gris{fill:#66655f}.bord{stroke:#c4c2ba}}</style>'
const BLEU = '#378ADD'
const VERT = '#1D9E75'

// The Antigravity tool: in its usual places (Google installer, winget, Homebrew), otherwise from the PATH.
// On macOS, an app opened from the Dock may not have the terminal's PATH.
async function lancerAgy($: any, args: string[]): Promise<string | undefined> {
  const dossier = await maison($)
  const places = (await estWindows($))
    ? [`${dossier}/AppData/Local/agy/bin/agy.exe`, `${dossier}/AppData/Local/Microsoft/WinGet/Links/agy.exe`]
    : [`${dossier}/.local/bin/agy`, '/opt/homebrew/bin/agy', '/usr/local/bin/agy']
  for (const exe of [...places, 'agy']) {
    try {
      const r = await $.process.run([exe, ...args], { timeoutMs: 30000 })
      if (r.exitCode === 0) return r.stdout as string
    } catch {}
  }
  return undefined
}

const NOMS = [
  ['claude', 'Claude'],
  ['codex', 'Codex'],
  ['gemini', 'Gemini'],
  ['tiers', 'Claude/GPT'],
  ['openrouter', 'OpenRouter'],
] as const

const secondes = (iso?: string) => (iso ? Date.parse(iso) / 1000 : undefined)

function jaugeClaude(limites: readonly SessionRateLimit[]): Jauge | undefined {
  const lire = (kind: string): Mesure | undefined => {
    const l = limites.find(x => x.kind === kind)
    return l ? { pct: l.percentUsed, reset: secondes(l.resetsAt) } : undefined
  }
  const h5 = lire('five_hour')
  const sem = lire('seven_day')
  return h5 || sem ? { ...(h5 && { h5 }), ...(sem && { sem }) } : undefined
}

function jaugesAgy(texte: string): Jauges {
  const groupes: any[] = JSON.parse(texte).command.data.groups
  const lire = (id: string): Mesure | undefined => {
    const b = groupes.flatMap(g => g.buckets).find(x => x.id === id)
    return b && typeof b.remaining_fraction === 'number'
      ? { pct: (1 - b.remaining_fraction) * 100, reset: secondes(b.reset_time) }
      : undefined
  }
  return {
    gemini: { h5: lire('gemini-5h'), sem: lire('gemini-weekly') },
    tiers: { h5: lire('3p-5h'), sem: lire('3p-weekly') },
  }
}

// A window whose reset time has passed has started again from zero.
const utilise = (m: Mesure | undefined, maintenant: number) =>
  !m ? undefined : m.reset !== undefined && m.reset < maintenant ? 0 : Math.round(m.pct)

const pour = (p: number | undefined) => (p === undefined ? '–' : `${p}%`)

const dollars = (n: number) => `$${n.toFixed(2)}`
const part = (utilise: number, total: number) => (total > 0 ? Math.min(100, Math.max(0, Math.round((100 * utilise) / total))) : 0)
const PERIODES: Record<string, string> = { daily: 'daily', weekly: 'weekly', monthly: 'monthly' }

// What OpenRouter shows: blue ring = credits spent, green ring = key limit, if there is one.
function lireCredits(c: Credits): { h5?: number; sem?: number; court: string; fenetres: Fenetre[] } {
  if (c.erreur) {
    const reinit = c.erreur === 'absente' ? 'Enter a key in the setup tool' : 'Key rejected by OpenRouter'
    return { court: '–', fenetres: [{ titre: 'Credits', reinit, valeur: '–', couleur: BLEU }] }
  }
  const fenetres: Fenetre[] = []
  let h5: number | undefined
  let sem: number | undefined
  let court = '–'
  if (typeof c.achete === 'number' && typeof c.depense === 'number') {
    h5 = part(c.depense, c.achete)
    court = dollars(c.achete - c.depense)
    fenetres.push({
      titre: 'Credits left',
      reinit: `${dollars(c.depense)} spent of ${dollars(c.achete)}`,
      valeur: court,
      pct: h5,
      couleur: BLEU,
    })
  }
  if (typeof c.limite === 'number' && typeof c.reste === 'number') {
    sem = part(c.limite - c.reste, c.limite)
    if (court === '–') court = dollars(c.reste)
    const rythme = PERIODES[c.periode ?? '']
    fenetres.push({
      titre: 'Key limit',
      reinit: `${dollars(c.reste)} left of ${dollars(c.limite)}${rythme ? `, resets ${rythme}` : ''}`,
      valeur: `${sem}%`,
      pct: sem,
      couleur: VERT,
    })
  }
  if (typeof c.mois === 'number') {
    fenetres.push({
      titre: 'Spent this month',
      reinit: `Today ${dollars(c.jour ?? 0)} · this week ${dollars(c.semaine ?? 0)}`,
      valeur: dollars(c.mois),
      couleur: BLEU,
    })
  }
  if (!fenetres.length) fenetres.push({ titre: 'Credits', reinit: 'No data yet', valeur: '–', couleur: BLEU })
  return { h5, sem, court, fenetres }
}

const JOURS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday']

function reinit(m: Mesure | undefined, maintenant: number, avecJour: boolean): string {
  if (!m) return 'No data yet'
  if (m.reset === undefined) return 'Reset time not provided'
  if (m.reset < maintenant) return 'Already reset'
  const d = new Date(m.reset * 1000)
  const heure = `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`
  return avecJour
    ? `Resets ${JOURS[d.getDay()]} ${d.getDate()} at ${heure}`
    : `Resets at ${heure}`
}

// Width of each Segoe UI character, for a font size of 1.
const LARGEURS: Record<string, number> = {}
for (const [lettres, l] of Object.entries({ ".": 0.22, "ijl": 0.24, " I": 0.27, "f": 0.31, "t": 0.34, "r": 0.35, "J": 0.36, "-": 0.4, "s": 0.42, "z": 0.45, "cx": 0.46, "L": 0.47, "vy": 0.48, "F": 0.49, "k": 0.5, "Ea": 0.51, "Te": 0.52, "S": 0.53, "$0123456789": 0.54, "Y": 0.55, "P": 0.56, "BZhnu": 0.57, "K": 0.58, "Xbdgopq": 0.59, "R": 0.6, "CV": 0.62, "A": 0.65, "GU": 0.69, "D": 0.7, "H": 0.71, "w": 0.72, "NOQ": 0.75, "m": 0.86, "M": 0.9, "W": 0.93 })) {
  for (const c of lettres) LARGEURS[c] = l
}
for (const [lettres, l] of Object.entries({ "·:,": 0.22, "'": 0.23, "/": 0.39, "–": 0.5, "éèê": 0.52, "û": 0.57, "%": 0.82 })) {
  for (const c of lettres) LARGEURS[c] = l
}

// macOS and Linux have no Segoe UI: their font is wider or narrower than this table.
// There, each text gets a little more room and is fitted to it, so nothing is cut off.
const police = { estSegoe: true }
const ajuster = (largeur: number) => (police.estSegoe ? largeur : largeur * 1.06)
const calage = (largeur: number) =>
  police.estSegoe ? '' : ` textLength="${largeur.toFixed(1)}" lengthAdjust="spacingAndGlyphs"`

// The app has no text below its `caption` size, so labels are drawn, at 11 px.
const CORPS = 11
const HAUT_ETIQUETTE = 20
const MARGE_ETIQUETTE = 10
function etiquette(nom: string): { source: string; largeur: number } {
  let texte = 0
  for (const c of nom) texte += (LARGEURS[c] ?? 0.6) * CORPS
  texte = ajuster(texte)
  const l = Math.ceil(texte) + 2 * MARGE_ETIQUETTE
  const propre = nom.replace(/&/g, '&amp;').replace(/</g, '&lt;')
  const source =
    `<svg xmlns="http://www.w3.org/2000/svg" width="${l}" height="${HAUT_ETIQUETTE}" viewBox="0 0 ${l} ${HAUT_ETIQUETTE}">${THEMES}` +
    `<rect x="0.5" y="0.5" width="${l - 1}" height="${HAUT_ETIQUETTE - 1}" rx="${(HAUT_ETIQUETTE - 1) / 2}" fill="none" class="bord"/>` +
    `<text x="${l / 2}" y="${HAUT_ETIQUETTE / 2 + 4}" text-anchor="middle" font-family="Segoe UI, system-ui, sans-serif" font-size="${CORPS}"${calage(texte)} class="clair">${propre}</text></svg>`
  return { source, largeur: l }
}

// Panel texts, same size. `aDroite` aligns the text to the right edge of the drawing.
const GRIS = 'gris'
const CLAIR = 'clair'
const HAUT_TEXTE = 15
type Style = { couleur: string; estGras?: boolean; aDroite?: boolean }
function ligneTexte(texte: string, style: Style): { source: string; largeur: number } {
  let l = 0
  for (const c of texte) l += (LARGEURS[c] ?? 0.6) * CORPS
  l = ajuster(l * (style.estGras ? 1.035 : 1))
  const largeur = Math.ceil(l) + 2
  const source =
    `<svg xmlns="http://www.w3.org/2000/svg" width="${largeur}" height="${HAUT_TEXTE}" viewBox="0 0 ${largeur} ${HAUT_TEXTE}">${THEMES}` +
    `<text x="${style.aDroite ? largeur : 0}" y="11.5" text-anchor="${style.aDroite ? 'end' : 'start'}" font-family="Segoe UI, system-ui, sans-serif" font-size="${CORPS}" font-weight="${style.estGras ? 600 : 400}"${calage(l)} class="${style.couleur}">${texte}</text></svg>`
  return { source, largeur }
}

function cercles(h5: number | undefined, sem: number | undefined): string {
  const anneau = (r: number, pct: number | undefined, couleur: string) => {
    const tour = 2 * Math.PI * r
    const plein = (tour * Math.min(100, pct ?? 0)) / 100
    // Round caps stick out by half the stroke width on each side: the arc is shortened to match.
    const trait = plein >= tour ? tour : Math.max(0.01, plein - 2.5)
    const depart = -90 + (1.25 / r) * (180 / Math.PI)
    return (
      `<circle cx="10" cy="10" r="${r}" fill="none" stroke="#888888" stroke-opacity="0.35" stroke-width="2.5"/>` +
      (plein > 0
        ? `<circle cx="10" cy="10" r="${r}" fill="none" stroke="${couleur}" stroke-width="2.5" stroke-linecap="round" stroke-dasharray="${trait.toFixed(2)} ${tour.toFixed(2)}" transform="rotate(${depart.toFixed(1)} 10 10)"/>`
        : '')
    )
  }
  return `<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 20 20">${anneau(8.5, h5, BLEU)}${anneau(4.5, sem, VERT)}</svg>`
}

async function lireCodex($: any): Promise<Jauge | undefined> {
  const sessions = `${await maison($)}/.codex/sessions`
  const tri = async (dir: string, dossiers: boolean) =>
    ((await $.fs.list(dir)) as { name: string; kind: string }[])
      .filter(x => (dossiers ? x.kind === 'dir' : x.name.endsWith('.jsonl')))
      .map(x => x.name)
      .sort()
      .reverse()
  const fichiers: string[] = []
  try {
    for (const a of await tri(sessions, true))
      for (const m of await tri(`${sessions}/${a}`, true))
        for (const j of await tri(`${sessions}/${a}/${m}`, true)) {
          for (const f of await tri(`${sessions}/${a}/${m}/${j}`, false))
            fichiers.push(`${sessions}/${a}/${m}/${j}/${f}`)
          if (fichiers.length >= 5) throw 0
        }
  } catch {}
  const conv = (w: any): Mesure | undefined =>
    w ? { pct: Number(w.used_percent), reset: Number(w.resets_at) } : undefined
  for (const f of fichiers.slice(0, 5)) {
    try {
      const { size } = await $.fs.stat(f)
      const txt = (await $.fs.read(f, { offset: Math.max(0, size - 1500000), length: 1500000 })) as string
      const lignes = txt.split('\n')
      for (let i = lignes.length - 1; i >= 0; i--) {
        const l = lignes[i] as string
        if (!l.includes('"rate_limits"') || !l.includes('"primary"')) continue
        try {
          const r = JSON.parse(l).payload.rate_limits
          return { h5: conv(r.primary), sem: conv(r.secondary) }
        } catch {}
      }
    } catch {}
  }
  return undefined
}

async function majCodex($: any) {
  if (!(await lireChoix($)).includes('codex')) return
  const codex = await lireCodex($)
  if (codex) await update($, jauges, j => ({ ...j, codex }))
}

const avecAgy = (choix: Cle[]) => choix.includes('gemini') || choix.includes('tiers')

async function majAgy($: any) {
  if (!avecAgy(await lireChoix($))) return
  try {
    const sortie = await lancerAgy($, ['usage', '--json'])
    if (!sortie) return
    const lu = jaugesAgy(sortie)
    await update($, jauges, j => ({ ...j, ...lu }))
  } catch {}
}

async function majModeles($: any) {
  const choix = await lireChoix($)
  if (choix.includes('codex')) try {
    const codex = modelesCodex((await $.fs.read(`${await maison($)}/.codex/models_cache.json`)) as string)
    if (codex.length) await update($, modeles, m => ({ ...m, codex }))
  } catch {}
  if (avecAgy(choix)) try {
    const sortie = await lancerAgy($, ['models'])
    if (!sortie) return
    const lu = modelesAgy(sortie)
    await update($, modeles, m => ({ ...m, ...lu }))
  } catch {}
}

// The key stays inside the script, which only returns numbers.
async function majCredits($: any) {
  if (!(await lireChoix($)).includes('openrouter')) return
  try {
    const claude = `${await maison($)}/.claude`
    const commande = (await estWindows($))
      ? ['powershell', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', `${claude}/mods-perso/conso-delegation/outils/openrouter.ps1`]
      : ['/bin/bash', `${claude}/conso-delegation/plugin/outils/openrouter.sh`]
    const r = await $.process.run(commande, { timeoutMs: 45000 })
    if (r.exitCode !== 0) return
    const lu = JSON.parse(r.stdout) as Credits
    // Network down: keep the last numbers.
    if (lu.erreur !== 'reseau') await update($, credits, () => lu)
  } catch {}
}

// A choice changed in the setup tool applies to open sessions without restarting them.
async function majChoix($: any) {
  const choix = await lireChoix($)
  const avant = (await read($, actives)) as Cle[]
  if (choix.join() === avant.join()) return
  await update($, actives, () => choix)
  await Promise.all([majCodex($), majAgy($), majModeles($), majCredits($)])
}

// The app only gives a session the Claude limits after its first reply,
// so sessions share the latest reading in this file.
async function partage($: any): Promise<string> {
  return `${await maison($)}/.claude/limites_claude.json`
}

// Between two readings of unknown age: the latest window, otherwise the most used one.
function plusRecente(a: Mesure | undefined, b: Mesure | undefined): Mesure | undefined {
  if (!a || !b) return a ?? b
  const ecart = (a.reset ?? 0) - (b.reset ?? 0)
  if (Math.abs(ecart) > 300) return ecart > 0 ? a : b
  return a.pct >= b.pct ? a : b
}

async function lirePartage($: any): Promise<Jauge | undefined> {
  try {
    return JSON.parse((await $.fs.read(await partage($))) as string) as Jauge
  } catch {
    return undefined
  }
}

// `estFraiche`: the reading comes from a reply just now, so it replaces the other one.
async function majClaude($: any, lue: Jauge | undefined, estFraiche: boolean) {
  const commune = await lirePartage($)
  const claude = !lue
    ? commune
    : estFraiche
      ? { ...commune, ...lue }
      : { h5: plusRecente(lue.h5, commune?.h5), sem: plusRecente(lue.sem, commune?.sem) }
  if (!claude) return
  await update($, jauges, j => ({ ...j, claude }))
  if (!lue || JSON.stringify(claude) === JSON.stringify(commune)) return
  try {
    await $.fs.write(await partage($), JSON.stringify(claude))
  } catch {}
}

async function premiereLecture($: any) {
  let lue: Jauge | undefined
  try {
    lue = jaugeClaude((await $.session.usage()).rateLimits)
  } catch {}
  await majClaude($, lue, false)
}

export const register: Register = on => {
  // The first reading after a load may be old: it is not authoritative.
  let aMesure = false

  on('session.start', async ($, e, next) => {
    police.estSegoe = await estWindows($)
    // Closes the old side panel if it is still open.
    void $.ui.close({ id: 'conso-delegation' })
    void majChoix($)
    void majCodex($)
    void premiereLecture($)
    void majAgy($)
    void majModeles($)
    void majCredits($)
    $.clock.every(30000, () => majChoix($))
    $.clock.every(30000, () => majCodex($))
    $.clock.every(30000, () => majClaude($, undefined, false))
    $.clock.every(180000, () => majAgy($))
    $.clock.every(300000, () => majCredits($))
    $.clock.every(3600000, () => majModeles($))
    return next(e)
  })

  on('session.measure', async ($, e, next) => {
    const claude = jaugeClaude(e.rateLimits)
    if (claude) {
      await majClaude($, claude, aMesure)
      aMesure = true
    }
    return next(e)
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    if (e.props.hasSurvey) return next(e)
    const j = await read($, jauges)
    const ouvert = await read($, ouverte)
    const listes: Modeles = { claude: MODELES_CLAUDE, ...(await read($, modeles)) }
    const maintenant = Date.now() / 1000
    const choisies = await read($, actives)
    const solde = lireCredits(await read($, credits))
    const lignes = NOMS.filter(([cle]) => choisies.includes(cle)).map(([cle, nom]) => {
      if (cle === 'openrouter') {
        const { h5, sem, court } = solde
        return { cle, nom, h5, sem, texte: `credits ${court}`, court }
      }
      const h5 = utilise(j[cle]?.h5, maintenant)
      const sem = utilise(j[cle]?.sem, maintenant)
      return { cle, nom, h5, sem, texte: `5h ${pour(h5)} · week ${pour(sem)}`, court: `${pour(h5)} · ${pour(sem)}` }
    })

    if (e.surface === 'terminal') {
      const { Text } = $.ui.resolve(e)
      return <Text dimColor>{lignes.map(l => `${l.nom} ${l.texte}`).join('   ')}</Text>
    }

    const fenetre = (titre: string, m: Mesure | undefined, avecJour: boolean, couleur: string): Fenetre => {
      const pct = utilise(m, maintenant)
      return {
        titre,
        reinit: reinit(m, maintenant, avecJour),
        valeur: pour(pct),
        pct: Math.min(100, pct ?? 0),
        couleur,
      }
    }
    const choix = lignes.find(l => l.cle === ouvert)
    const detailler = (cle: Cle, nom: string): Detail =>
      cle === 'openrouter'
        ? { nom, modeles: [], fenetres: solde.fenetres }
        : {
            nom,
            modeles: listes[cle] ?? [],
            fenetres: [
              fenetre('5-hour limit', j[cle]?.h5, false, BLEU),
              fenetre('Weekly', j[cle]?.sem, true, VERT),
            ],
          }
    const detail = choix ? detailler(choix.cle, choix.nom) : null
    // From five gauges up, smaller text keeps the bar on one line.
    const taille = lignes.length > 4 ? 'footnote' : 'body'

    const { Box, Button, Svg, Text } = $.ui.resolve(e)
    const petit = (texte: string, style: Style) => {
      const dessin = ligneTexte(texte, style)
      return <Svg source={dessin.source} alt={texte} width={dessin.largeur} height={HAUT_TEXTE} />
    }
    return (
      // The app adds padding to any bordered box: set it to 0 for the thin bars.
      // The app leaves 14 px at the top and bottom, 12 on the sides: 0.25 column (2 px) evens it out.
      // Measured on screen: a vertical `gap` of 1 is about 10 px; 1.35 gives the same 14 px around the divider.
      // No inner frame: a border radius cannot be set and would clash with the window's own.
      <Box flexDirection="column" gap={1.35} paddingX={0.25}>
        {detail && (
          <Box flexDirection="column" gap={0.6}>
            {petit(`Usage limits · ${detail.nom}`, { couleur: GRIS })}
            {detail.fenetres.map(f => (
              <Box flexDirection="column" gap={0.2}>
                <Box flexDirection="row" justifyContent="space-between" gap={2}>
                  {petit(f.titre, { couleur: CLAIR, estGras: true })}
                  <Box flexDirection="row" gap={2}>
                    {petit(f.reinit, { couleur: GRIS, aDroite: true })}
                    {petit(f.valeur, { couleur: CLAIR, estGras: true, aDroite: true })}
                  </Box>
                </Box>
                {f.pct !== undefined && (
                  <Box height={0.2} width="100%" overflow="hidden">
                    <Box borderStyle="round" borderColor={SANS_BORD} backgroundColor={PISTE} paddingX={0} paddingY={0} height={0.2} width="100%" />
                    {f.pct > 0 && (
                      <Box position="absolute" top={0} left={0} borderStyle="round" borderColor={f.couleur} backgroundColor={f.couleur} paddingX={0} paddingY={0} height={0.2} width={`${f.pct}%`} minWidth={0.5} />
                    )}
                  </Box>
                )}
              </Box>
            ))}
            {detail.modeles.length > 0 && (
              <Box flexDirection="column" gap={0.8} marginTop={0.6}>
                {petit('Available models', { couleur: GRIS })}
                <Box flexDirection="row" flexWrap="wrap" alignItems="center" columnGap="xs" rowGap="xs">
                  {detail.modeles.map(m => {
                    const dessin = etiquette(m)
                    return <Svg source={dessin.source} alt={m} width={dessin.largeur} height={HAUT_ETIQUETTE} />
                  })}
                </Box>
              </Box>
            )}
          </Box>
        )}
        {detail && <Box backgroundColor="promptBorder" height={0.035} width="100%" />}
        <Box flexDirection="row" justifyContent="space-between" flexWrap="wrap" gap={1}>
          {lignes.map(l => (
            <Button
              key={`jauge-${l.cle}`}
              label={`${l.nom} ${l.court}`}
              plain
              onPress={() => update($, ouverte, o => (o === l.cle ? null : l.cle))}
            >
              <Box flexDirection="row" alignItems="center" gap={1}>
                <Svg source={cercles(l.h5, l.sem)} alt={l.texte} width={20} height={20} />
                <Text size={taille} bold>{l.nom}</Text>
                <Text size={taille} dimColor>{l.court}</Text>
              </Box>
            </Button>
          ))}
        </Box>
      </Box>
    )
  })
}
