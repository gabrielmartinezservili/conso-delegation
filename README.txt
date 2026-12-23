QUOTA BAR FOR THE CLAUDE APP (version 0.19.0)

MACOS AND LINUX: NOT TESTED
The author only has a Windows PC. The bar has never been seen in the Claude app
on macOS or Linux, and nothing has run on a real Mac.

Installation on macOS and Linux
1. Extract the whole zip into a folder.
2. Open a terminal in that folder and run: bash setup.sh
3. Type the numbers of the gauges you want, then follow the steps.
4. Quit the Claude app completely, then open it again.
Change gauges or update: run setup.sh again.
Uninstall: in ~/.claude/settings.json, set "conso-delegation@conso-delegation" to false,
then delete ~/.claude/conso-delegation and ~/.claude/conso-openrouter.cle (if it exists).
The OpenRouter key is in the macOS Keychain or the Linux keyring, under "conso-delegation".

Installation on Windows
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

OpenRouter on Windows: the key is encrypted by Windows in .claude\conso-openrouter.cle.
It is only used to read your balance and spending, and is only sent to OpenRouter.
Preferably create a key just for this bar, with a small spending limit.

Change gauges on Windows: run Setup.cmd again.
Update on Windows: run Setup.cmd from a newer zip.
Uninstall on Windows: in .claude\settings.json, set "conso-delegation@mods-perso" to false,
then delete .claude\mods-perso\conso-delegation and .claude\conso-openrouter.cle. Codex and Antigravity stay installed.
