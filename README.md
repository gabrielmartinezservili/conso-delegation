# conso-delegation

> Personal, unofficial project: not affiliated with Anthropic, OpenAI, Google or OpenRouter.
> Installation has had little testing outside the original PC. The setup backs up your Claude settings before changing them.

A one-line bar above the prompt in the Claude desktop app (Code tab) that shows where your quotas stand:

- **Claude**
- **Codex** (ChatGPT)
- **Gemini** and **Claude/GPT** (Antigravity)
- **OpenRouter** (credits left)

Each quota gauge has two rings: blue for the 5-hour limit, green for the weekly limit. For OpenRouter, blue is the credits spent and green is the key's spending limit. Click a gauge for details: percentages, reset times and available models. Colors follow the light or dark theme.

## Install (Windows)

1. Download the zip from the [latest release](https://github.com/gabrielmartinezservili/conso-delegation/releases/latest).
2. Extract the whole folder.
3. Double-click `Setup.cmd`.
4. Check the gauges you want. The setup installs what is missing with winget and opens the sign-in pages in your browser.
5. Restart the Claude app.

To change gauges later, run `Setup.cmd` again.

### Without the setup tool

In Claude Code:

```
/plugin install conso-delegation --marketplace gabrielmartinezservili/conso-delegation
```

This does not install Codex or Antigravity, and the OpenRouter gauge only works with the setup tool. Use only one of the two methods, otherwise the bar shows up twice.

## Good to know

- Windows only.
- The bar shows in local sessions, not in Claude Projects, which run in the cloud.
- The Claude quota updates when Claude replies in a local session.
- The Codex gauge stays empty until your first Codex request.
- The OpenRouter key is encrypted by Windows on your PC and only sent to OpenRouter.
- Names inside the code are in French.

## Folders

| Path | Purpose |
| --- | --- |
| `plugin/` | The plugin |
| `setup.ps1`, `Setup.cmd` | The setup tool |
| `.claude-plugin/marketplace.json` | Installation from Claude Code |

## License

[MIT](LICENSE)
