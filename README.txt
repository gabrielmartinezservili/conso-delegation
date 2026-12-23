QUOTA BAR FOR THE CLAUDE APP (version 0.18.0, Windows)

Installation
1. Extract the whole zip into a folder.
2. Double-click Setup.cmd.
   If Windows shows a warning: "More info", then "Run anyway".
3. Check the gauges you want, then click Install.
   Anything missing is installed with winget:
   - Codex (OpenAI.Codex)
   - Antigravity (Google.AntigravityCLI)
   For OpenRouter, paste an API key (openrouter.ai/settings/keys).
4. Sign in through the browser if asked. The setup never sees your passwords.
5. Quit the Claude app completely (also near the clock), then open it again.

You need the Claude desktop app, signed in, with the Code tab opened at least once.

OpenRouter: the key is encrypted by Windows in .claude\conso-openrouter.cle.
It is only used to read your balance and spending, and is only sent to OpenRouter.
Preferably create a key just for this bar, with a small spending limit.

Change gauges: run Setup.cmd again.
Update: run Setup.cmd from a newer zip.
Uninstall: in .claude\settings.json, set "conso-delegation@mods-perso" to false,
then delete .claude\mods-perso\conso-delegation and .claude\conso-openrouter.cle. Codex and Antigravity stay installed.
