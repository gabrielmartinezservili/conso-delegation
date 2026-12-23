#!/bin/bash
# macOS and Linux. Reads the saved OpenRouter key and only prints numbers, never the key.
# --has-key: prints nothing, exit code 0 if a key is saved.
# Written for bash 3.2, the version macOS ships.
set -u
base="${CONSO_OPENROUTER_BASE:-https://openrouter.ai/api/v1}"
fichier="$HOME/.claude/conso-openrouter.cle"

lire_cle() {
  if [ "$(uname -s)" = Darwin ]; then
    security find-generic-password -s conso-delegation -a openrouter -w 2>/dev/null
  elif [ -s "$fichier" ]; then
    cat "$fichier"
  elif command -v secret-tool >/dev/null 2>&1; then
    secret-tool lookup service conso-delegation account openrouter 2>/dev/null
  fi
}
fin() { printf '%s' "$1"; exit 0; }

cle="$(lire_cle | tr -d '[:space:]')"
if [ "${1:-}" = --has-key ]; then [ -n "$cle" ]; exit; fi
[ -n "$cle" ] || fin '{"erreur":"absente"}'
case "$cle" in *[!A-Za-z0-9_-]*) fin '{"erreur":"cle"}' ;; esac

# The key goes through standard input: it never shows in the list of running programs.
# Prints the answer on one line, then the HTTP code on the last line.
lire_api() {
  printf 'header = "Authorization: Bearer %s"\n' "$cle" |
    curl -q -sS --max-time 15 -K - -w '\n%{http_code}' "$base/$1" 2>/dev/null
}
code_de() { printf '%s\n' "$1" | tail -n 1; }
# A number of the answer, or null.
nombre() {
  local lu
  lu="$(printf '%s' "$1" | sed '$d' | tr -d '\r\n' | sed -nE 's/.*"'"$2"'"[[:space:]]*:[[:space:]]*(-?[0-9][0-9.eE+-]*).*/\1/p')"
  printf '%s' "${lu:-null}"
}

k="$(lire_api key)"
case "$(code_de "$k")" in
  200) ;;
  401) fin '{"erreur":"cle"}' ;;
  *) fin '{"erreur":"reseau"}' ;;
esac
periode="$(printf '%s' "$k" | tr -d '\r\n' | sed -nE 's/.*"limit_reset"[[:space:]]*:[[:space:]]*"([a-z]+)".*/\1/p')"
r="\"limite\":$(nombre "$k" limit),\"reste\":$(nombre "$k" limit_remaining)"
r="$r,\"jour\":$(nombre "$k" usage_daily),\"semaine\":$(nombre "$k" usage_weekly),\"mois\":$(nombre "$k" usage_monthly)"
if [ -n "$periode" ]; then r="$r,\"periode\":\"$periode\""; fi

# Some organization keys cannot read the balance: the rest is enough then.
c="$(lire_api credits)"
if [ "$(code_de "$c")" = 200 ]; then
  r="$r,\"achete\":$(nombre "$c" total_credits),\"depense\":$(nombre "$c" total_usage)"
fi
fin "{$r}"
