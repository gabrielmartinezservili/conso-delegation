export type Mesure = { pct: number; reset?: number }
export type Jauge = { h5?: Mesure; sem?: Mesure }
export type Jauges = { claude?: Jauge; codex?: Jauge; gemini?: Jauge; tiers?: Jauge }

export type Cle = keyof Jauges | 'openrouter'

// OpenRouter se paie en crédits, en dollars : pas de fenêtre de 5 heures ni de semaine.
export type Credits = {
  erreur?: string
  achete?: number | null
  depense?: number | null
  limite?: number | null
  reste?: number | null
  periode?: string | null
  jour?: number | null
  semaine?: number | null
  mois?: number | null
}

export type Fenetre = { titre: string; reinit: string; valeur: string; pct?: number; couleur: string }
export type Modeles = { claude?: string[]; codex?: string[]; gemini?: string[]; tiers?: string[] }
export type Detail = { nom: string; fenetres: Fenetre[]; modeles: string[] }

declare module 'claude-code' {
  interface PluginState {
    'conso-delegation': { jauges: Shaped<Jauges>; modeles: Shaped<Modeles>; ouverte: Cle | null; actives: Shaped<Cle[]>; credits: Shaped<Credits> }
  }
}
