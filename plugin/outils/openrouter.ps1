# Lit la clé OpenRouter chiffrée par Windows et n'affiche que des chiffres, jamais la clé.
param([string]$Base = 'https://openrouter.ai/api/v1')
$ErrorActionPreference = 'Stop'
function Write-Fin($objet) { [Console]::Out.Write(($objet | ConvertTo-Json -Compress)); exit 0 }

$fichier = Join-Path $env:USERPROFILE '.claude\conso-openrouter.cle'
if (-not (Test-Path $fichier)) { Write-Fin @{ erreur = 'absente' } }
try {
  $sure = [IO.File]::ReadAllText($fichier).Trim() | ConvertTo-SecureString
  $cle = (New-Object Net.NetworkCredential('', $sure)).Password
} catch { Write-Fin @{ erreur = 'cle' } }

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
function Read-Api($chemin) {
  (Invoke-RestMethod "$Base/$chemin" -Headers @{ Authorization = "Bearer $cle" } -TimeoutSec 15 -MaximumRedirection 0).data
}
try { $k = Read-Api 'key' } catch {
  $code = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
  Write-Fin @{ erreur = $(if ($code -eq 401) { 'cle' } else { 'reseau' }) }
}
$r = @{
  limite = $k.limit; reste = $k.limit_remaining; periode = $k.limit_reset
  jour = $k.usage_daily; semaine = $k.usage_weekly; mois = $k.usage_monthly
}
# Le solde est refusé à certaines clés d'organisation : le reste suffit alors.
try {
  $c = Read-Api 'credits'
  $r.achete = $c.total_credits; $r.depense = $c.total_usage
} catch { }
Write-Fin $r
