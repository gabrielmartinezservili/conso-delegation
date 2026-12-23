# conso-delegation

> Projet personnel, non officiel : sans lien avec Anthropic, OpenAI, Google ou OpenRouter.
> L'installation est encore peu testée hors du PC d'origine. Le configurateur sauvegarde les réglages de Claude avant de les modifier.

Une barre d'une ligne au-dessus du champ de saisie de l'app Claude (onglet Code), qui montre où en sont tes quotas :

- **Claude**
- **Codex** (ChatGPT)
- **Gemini** et **Claude/GPT** (Antigravity)
- **OpenRouter** (crédits restants)

Chaque jauge a deux cercles : en bleu la limite de 5 heures, en vert la limite de la semaine. Un clic ouvre le détail : pourcentages, heures de réinitialisation et modèles disponibles. Les couleurs suivent le thème clair ou sombre.

## Installer (Windows)

1. Télécharge le zip de la [dernière version](https://github.com/gabrielmartinezservili/conso-delegation/releases/latest).
2. Extrais tout le dossier.
3. Double-clique sur `Configurer.cmd`.
4. Coche les jauges voulues. Le configurateur installe ce qui manque avec winget et ouvre les connexions dans le navigateur.
5. Redémarre l'app Claude.

Pour changer de jauges plus tard, relance `Configurer.cmd`.

### Sans le configurateur

Dans Claude Code :

```
/plugin install conso-delegation --marketplace gabrielmartinezservili/conso-delegation
```

Cette méthode n'installe ni Codex ni Antigravity, et la jauge OpenRouter ne marche qu'avec le configurateur. Choisis une seule des deux méthodes, sinon la barre s'affiche deux fois.

## Bon à savoir

- Windows seulement.
- La barre s'affiche dans les sessions locales, pas dans les projets Claude, qui tournent dans le cloud.
- Le quota Claude avance quand Claude répond dans une session locale.
- La jauge Codex reste vide jusqu'au premier appel à Codex.
- La clé OpenRouter est chiffrée par Windows sur ton PC et n'est envoyée qu'à OpenRouter.

## Dossiers

| Chemin | Rôle |
| --- | --- |
| `plugin/` | Le plugin |
| `configurer.ps1`, `Configurer.cmd` | Le configurateur |
| `.claude-plugin/marketplace.json` | L'installation depuis Claude Code |

## Licence

[MIT](LICENSE)
