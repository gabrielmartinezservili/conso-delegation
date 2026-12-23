#!/bin/bash
# Setup for macOS and Linux (Windows: Setup.cmd). Run it with: bash setup.sh
#   No option: asks which gauges to show.
#   --gauges claude,codex,gemini,tiers,openrouter: sets up without asking.
# Written for bash 3.2, the version macOS ships.
set -u
ici="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
claude="$HOME/.claude"
cible="$claude/conso-delegation"
choix="$claude/conso-delegation.json"
fichier_cle="$claude/conso-openrouter.cle"
connues="claude codex gemini tiers openrouter"
systeme="$(uname -s)"
bilan=""

# Programs installed just now, or by Homebrew, may not be in the PATH yet.
export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"

arret() { printf '\nSetup stopped: %s\n' "$1" >&2; exit 1; }
noter() { bilan="$bilan- $1
"; }
contient() { case " $1 " in *" $2 "*) return 0 ;; esac; return 1; }

trouver_claude() {
  local recent="" f
  for f in \
    "$HOME/Library/Application Support/Claude/claude-code"/*/claude.app/Contents/MacOS/claude \
    "$HOME/Library/Application Support/Claude/claude-code"/*/*/claude.app/Contents/MacOS/claude \
    "$HOME/Library/Application Support/Claude/claude-code"/*/claude \
    "$HOME/.config/Claude/claude-code"/*/claude \
    "$HOME/.config/Claude/claude-code"/*/*/claude; do
    if [ -f "$f" ] && [ -x "$f" ]; then
      if [ -z "$recent" ] || [ "$f" -nt "$recent" ]; then recent="$f"; fi
    fi
  done
  if [ -n "$recent" ]; then printf '%s' "$recent"; else command -v claude; fi
}

# ---------- Services ----------
est_connecte() {
  case "$1" in
    codex) codex login status >/dev/null 2>&1 </dev/null ;;
    agy) agy login --status >/dev/null 2>&1 </dev/null ;;
  esac
}
etat() {
  case "$1" in
    claude) echo Ready ;;
    openrouter) if bash "$ici/plugin/outils/openrouter.sh" --has-key; then echo Ready; else echo 'Key needed'; fi ;;
    *)
      if ! command -v "$1" >/dev/null 2>&1; then echo 'To install'
      elif est_connecte "$1"; then echo Ready
      else echo 'Sign-in needed'; fi ;;
  esac
}
# Installs and signs in to what is missing, with each vendor's own installer.
installer_service() {
  local commande="$1" nom adresse aide script
  case "$commande" in
    codex) nom=Codex; adresse=https://chatgpt.com/codex/install.sh; aide=https://developers.openai.com/codex ;;
    agy) nom=Antigravity; adresse=https://antigravity.google/cli/install.sh; aide=https://antigravity.google/docs/cli/install ;;
  esac
  if ! command -v "$commande" >/dev/null 2>&1; then
    printf '\nInstalling %s (%s)...\n' "$nom" "$adresse"
    # Downloaded in full before it runs.
    script="$(mktemp "${TMPDIR:-/tmp}/conso-install.XXXXXX")" || { noter "$nom: no temporary file could be created."; return; }
    if curl -fsSL "$adresse" -o "$script"; then CODEX_NON_INTERACTIVE=1 bash "$script"; fi
    rm -f "$script"
    hash -r
  fi
  if ! command -v "$commande" >/dev/null 2>&1; then
    noter "$nom: the installation did not complete. See $aide"; return
  fi
  if ! est_connecte "$commande"; then
    printf '\nSigning in to %s: follow the steps in the browser...\n' "$nom"
    "$commande" login
    if ! est_connecte "$commande"; then
      noter "$nom: installed, but not signed in. Run the setup again to retry."; return
    fi
  fi
  if [ "$commande" = codex ] && [ ! -d "$HOME/.codex/sessions" ]; then
    noter "$nom: ready. The gauge will fill in after your first Codex request."
  else
    noter "$nom: ready."
  fi
}

# macOS: the Keychain. Linux: the desktop keyring, otherwise a file only this account can read.
# The key goes through standard input: it never shows in the list of running programs.
garder_cle() {
  local cle="$1" reponse
  if [ "$systeme" = Darwin ]; then
    printf 'add-generic-password -U -s conso-delegation -a openrouter -w "%s"\n' "$cle" | security -i >/dev/null 2>&1
    [ "$(security find-generic-password -s conso-delegation -a openrouter -w 2>/dev/null)" = "$cle" ]
    return
  fi
  if command -v secret-tool >/dev/null 2>&1 &&
    printf '%s' "$cle" | secret-tool store --label='Quota bar: OpenRouter' service conso-delegation account openrouter 2>/dev/null; then
    rm -f "$fichier_cle"
    return 0
  fi
  echo "No keyring is available (secret-tool, from the libsecret-tools package)."
  read -r -p "Save the key unencrypted in $fichier_cle, readable only by your account? [y/N] " reponse
  case "$reponse" in [yY]*) ;; *) return 1 ;; esac
  rm -f "$fichier_cle"
  (umask 077 && printf '%s' "$cle" > "$fichier_cle")
}
installer_openrouter() {
  local cle="" consigne lecteur="$cible/plugin/outils/openrouter.sh"
  if [ "$interactif" = oui ]; then
    consigne='Paste it here (nothing shows), then press Enter: '
    if bash "$lecteur" --has-key; then consigne='New key, or Enter to keep the current one (nothing shows): '; fi
    printf '\nOpenRouter key, from https://openrouter.ai/settings/keys\n'
    read -r -s -p "$consigne" cle; echo
    cle="$(printf '%s' "$cle" | tr -d '[:space:]')"
    case "$cle" in *[!A-Za-z0-9_-]*) noter 'OpenRouter: this does not look like a key. Run the setup again.'; return ;; esac
    if [ -n "$cle" ] && ! garder_cle "$cle"; then noter 'OpenRouter: the key was not saved.'; return; fi
  fi
  case "$(bash "$lecteur")" in
    *'"absente"'*) noter 'OpenRouter: key missing. Run the setup again and paste it.' ;;
    *'"cle"'*) noter 'OpenRouter: key rejected. Check it, then run the setup again.' ;;
    *'"reseau"'*) noter 'OpenRouter: key saved, but OpenRouter did not answer. The gauge will retry on its own.' ;;
    *) noter 'OpenRouter: ready.' ;;
  esac
}

# ---------- Choice ----------
demander() {
  local cles=(claude codex gemini tiers openrouter) i=1 c e nom agy defaut="" deja="" reponse n
  if [ -f "$choix" ]; then deja="$(tr -c 'a-z' ' ' < "$choix")"; fi
  echo 'Checking what is already installed...'
  agy="$(etat agy)"
  printf '\nWhich gauges do you want to show?\n\n'
  for c in "${cles[@]}"; do
    case "$c" in
      claude) nom='Claude      Claude subscription'; e="$(etat claude)" ;;
      codex) nom='Codex       ChatGPT subscription'; e="$(etat codex)" ;;
      gemini) nom='Gemini      Google account, through Antigravity'; e="$agy" ;;
      tiers) nom='Claude/GPT  Google account, through Antigravity'; e="$agy" ;;
      openrouter) nom='OpenRouter  API key'; e="$(etat openrouter)" ;;
    esac
    printf '  %s. %-50s %s\n' "$i" "$nom" "$e"
    if [ -n "$deja" ]; then
      if contient "$deja" "$c"; then defaut="$defaut $i"; fi
    elif [ "$e" = Ready ]; then defaut="$defaut $i"; fi
    i=$((i + 1))
  done
  defaut="${defaut# }"
  printf '\nAnything missing is installed from OpenAI and Google. You then sign in yourself in the browser.\n'
  read -r -p "Numbers separated by spaces, q to cancel [$defaut]: " reponse || reponse=q
  case "$reponse" in q | Q) echo 'Cancelled, nothing was changed.'; exit 0 ;; esac
  for n in $(printf '%s' "${reponse:-$defaut}" | tr ',;' '  '); do
    case "$n" in
      [1-5]) voulues="$voulues ${cles[$((n - 1))]}" ;;
      *) arret "unknown choice: $n. Type numbers from 1 to 5." ;;
    esac
  done
}

# ---------- Plugin ----------
installer_plugin() {
  local moteur="$1" copie
  mkdir -p "$cible" || arret "cannot create $cible."
  if [ "$ici" != "$(cd "$cible" && pwd)" ]; then
    mkdir -p "$cible/.claude-plugin" "$cible/plugin" &&
      cp "$ici/.claude-plugin/marketplace.json" "$cible/.claude-plugin/" &&
      cp -R "$ici/plugin/." "$cible/plugin/" || arret "cannot copy the plugin to $cible."
  fi
  if [ -f "$claude/settings.json" ]; then
    copie="$claude/settings.json.bak-$(date +%Y%m%d-%H%M%S)"
    cp -p "$claude/settings.json" "$copie" || arret 'cannot back up the Claude settings.'
    echo "Settings backup: $copie"
  fi
  "$moteur" plugin marketplace add "$cible" </dev/null || arret 'Claude rejected the catalog.'
  "$moteur" plugin install conso-delegation@conso-delegation </dev/null || arret 'Claude rejected the plugin.'
  case "$("$moteur" plugin list </dev/null)" in
    *conso-delegation@conso-delegation*) ;;
    *) arret "the plugin does not appear in Claude's list." ;;
  esac
}

# ---------- Main ----------
case "$systeme" in Darwin | Linux) ;; *) arret 'this setup is for macOS and Linux. On Windows, use Setup.cmd.' ;; esac
[ "$(id -u)" != 0 ] || arret 'run it from your own account, without sudo.'
[ -f "$ici/plugin/hooks/register.tsx" ] || arret 'extract the whole zip first, then run setup.sh again.'
command -v curl >/dev/null 2>&1 || arret 'curl is required. Install it, then run setup.sh again.'

voulues=""
interactif=oui
case "${1:-}" in
  '') echo 'Note: the macOS and Linux version has not been tested in the Claude app yet.'; demander ;;
  --gauges)
    interactif=non
    for g in $(printf '%s' "${2:-}" | tr ',;' '  '); do
      contient "$connues" "$g" || arret "unknown gauge: $g. Available: $connues."
      voulues="$voulues $g"
    done ;;
  *) echo 'Usage: bash setup.sh [--gauges claude,codex,gemini,tiers,openrouter]'; exit 2 ;;
esac
[ -n "$voulues" ] || arret 'choose at least one gauge.'

moteur="$(trouver_claude)"
[ -n "$moteur" ] || arret 'Claude was not found. Install the Claude app (https://claude.com/download), sign in, open the Code tab once, then run this setup again.'

installer_plugin "$moteur"
liste=""
for g in $connues; do
  if contient "$voulues" "$g"; then liste="$liste${liste:+, }\"$g\""; fi
done
printf '{ "jauges": [%s] }\n' "$liste" > "$choix" || arret "cannot write $choix."

if contient "$voulues" codex; then installer_service codex; fi
if contient "$voulues" gemini || contient "$voulues" tiers; then installer_service agy; fi
if contient "$voulues" openrouter; then installer_openrouter; fi

printf '\nQuota bar installed.\n%s' "$bilan"
printf '\nFirst installation: quit the Claude app completely, then open it again.\n'
echo 'If you only changed gauges: the change shows up within about 30 seconds.'
