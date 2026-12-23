# conso-delegation

> Personal, unofficial project: not affiliated with Anthropic, OpenAI, Google or OpenRouter.
> Installation has had little testing outside the original PC. The setup backs up your Claude settings before changing them.

> **macOS and Linux: not tested in the app.** The author only has a Windows PC.
> - **macOS:** nothing has run on a real Mac.
> - **Linux:** only the setup script was tried, on Ubuntu without the desktop app.
>
> Please [report](https://github.com/gabrielmartinezservili/conso-delegation/issues) what works and what does not.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/bar-dark.png">
  <img src="images/bar-light.png" width="720" alt="The bar: Claude, Codex, Gemini and Claude/GPT gauges, each with its 5-hour and weekly percentages">
</picture>

A one-line bar above the prompt in the Claude desktop app (Code tab) that shows where your quotas stand:

- **Claude**
- **Codex** (ChatGPT)
- **Gemini** and **Claude/GPT** (Antigravity)
- **OpenRouter** (credits left)

Each quota gauge has two rings: blue for the 5-hour limit, green for the weekly limit. For OpenRouter, blue is the credits spent and green is the key's spending limit. Click a gauge for details: percentages, reset times and available models. Colors follow the light or dark theme.

## Screenshots

Click a gauge to open its details:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/panel-dark.png">
  <img src="images/panel-light.png" width="720" alt="Codex details: 5-hour and weekly limits with their reset times, and the available models">
</picture>

OpenRouter shows credits instead of time limits:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="images/openrouter-dark.png">
  <img src="images/openrouter-light.png" width="720" alt="OpenRouter details: credits left, key limit and spending this month">
</picture>

The bar images are drawn from the plugin's own code with sample values, so the app may look slightly different.

The Windows setup window:

<img src="images/setup.png" width="496" alt="Setup window: a check box for each gauge, with its status">

## Install (Windows)

1. Download the zip from the [latest release](https://github.com/gabrielmartinezservili/conso-delegation/releases/latest).
2. Extract the whole folder.
3. Double-click `Setup.cmd`.
4. Check the gauges you want. The setup installs what is missing with winget and opens the sign-in pages in your browser.
5. Restart the Claude app.

To change gauges later, run `Setup.cmd` again.

## Install (macOS, not tested)

Nothing has run on a real Mac yet. You need the Claude desktop app, signed in, with the Code tab opened at least once.

1. Download the zip from the [latest release](https://github.com/gabrielmartinezservili/conso-delegation/releases/latest) and extract it.
2. Open a terminal in the extracted folder and run:

   ```bash
   bash setup.sh
   ```

3. Type the numbers of the gauges you want. The setup installs what is missing with the official Codex and Antigravity installers, and opens the sign-in pages in your browser.
4. Quit the Claude app completely, then open it again.

The OpenRouter key is kept in the macOS Keychain.

To change gauges later, run `bash setup.sh` again.

## Install (Linux, not tested in the app)

The setup script was tried on Ubuntu, but the bar has never been seen in the app. You need the Claude desktop app, signed in, with the Code tab opened at least once. The app is in beta and [supports Ubuntu and Debian](https://code.claude.com/docs/en/desktop-linux).

1. Download the zip from the [latest release](https://github.com/gabrielmartinezservili/conso-delegation/releases/latest) and extract it.
2. Open a terminal in the extracted folder and run:

   ```bash
   bash setup.sh
   ```

3. Type the numbers of the gauges you want. The setup installs what is missing with the official Codex and Antigravity installers, and opens the sign-in pages in your browser.
4. Quit the Claude app completely, then open it again.

The OpenRouter key is kept in the desktop keyring. Without a keyring, the setup asks before saving it unencrypted in a file only your account can read.

To change gauges later, run `bash setup.sh` again.

## Install without the setup tool

In Claude Code:

```
/plugin install conso-delegation --marketplace gabrielmartinezservili/conso-delegation
```

This does not install Codex or Antigravity, and the OpenRouter gauge only works with the setup tool. Use only one of the two methods, otherwise the bar shows up twice.

## Good to know

- Made and used on Windows. The macOS and Linux versions are not tested in the app.
- The bar shows in local sessions, not in Claude Projects, which run in the cloud.
- The Claude quota updates when Claude replies in a local session.
- The Codex gauge stays empty until your first Codex request.
- The OpenRouter key is only sent to OpenRouter. On Windows, it is encrypted by Windows on your PC.
- Names inside the code are in French.

## Folders

| Path | Purpose |
| --- | --- |
| `plugin/` | The plugin |
| `images/` | The images on this page |
| `setup.ps1`, `Setup.cmd` | The setup tool for Windows |
| `setup.sh` | The setup tool shared by macOS and Linux |
| `.claude-plugin/marketplace.json` | Installation from Claude Code |

## License

[MIT](LICENSE)
