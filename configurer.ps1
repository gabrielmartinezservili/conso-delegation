# Sans paramètre : ouvre la fenêtre. -Choix claude,codex,gemini,tiers,openrouter : configure sans fenêtre.
# -Apercu fichier.png : enregistre une image de la fenêtre, sans rien installer.
param([string]$Choix, [string]$Apercu)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$claude = Join-Path $env:USERPROFILE '.claude'
$fichierChoix = Join-Path $claude 'conso-delegation.json'
$fichierCle = Join-Path $claude 'conso-openrouter.cle'
$script:cleSaisie = $null

# ---------- Outils ----------
function Set-Champ($objet, $nom, $valeur) {
  if ($objet.PSObject.Properties[$nom]) { $objet.$nom = $valeur }
  else { $objet | Add-Member -NotePropertyName $nom -NotePropertyValue $valeur }
}
function Find-Commande($nom, [string[]]$places) {
  foreach ($p in $places) { if (Test-Path $p) { return $p } }
  $c = Get-Command $nom -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($c) { return $c.Source }
}
# Le code de sortie d'une commande dont le texte n'intéresse pas.
function Get-Code($exe, [string[]]$arguments) {
  $ErrorActionPreference = 'Continue'
  try { & $exe @arguments *> $null; return $LASTEXITCODE } catch { return 1 }
}
# Un programme installé à l'instant n'est pas encore dans le PATH de cette fenêtre.
function Update-Path {
  $env:Path = (@($env:Path, [Environment]::GetEnvironmentVariable('Path', 'User'), [Environment]::GetEnvironmentVariable('Path', 'Machine')) | Where-Object { $_ }) -join ';'
}
function Find-Claude {
  $motifs = @(
    "$env:LOCALAPPDATA\Claude-Data\*\claude-code\*\*\claude.exe",
    "$env:LOCALAPPDATA\Claude-Data\*\claude-code\*\claude.exe",
    "$env:APPDATA\Claude\claude-code\*\*\claude.exe",
    "$env:APPDATA\Claude\claude-code\*\claude.exe",
    "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Roaming\Claude\claude-code\*\*\claude.exe",
    "$env:LOCALAPPDATA\Packages\Claude_*\LocalCache\Roaming\Claude\claude-code\*\claude.exe",
    "$env:USERPROFILE\.local\bin\claude.exe"
  )
  $trouve = Get-ChildItem $motifs -File -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($trouve) { return $trouve.FullName }
  return Find-Commande 'claude' @()
}

# ---------- Services ----------
$services = @{
  codex = @{
    nom = 'Codex'; paquet = 'OpenAI.Codex'; aide = 'https://developers.openai.com/codex'
    commande = 'codex'; places = @("$env:LOCALAPPDATA\Microsoft\WinGet\Links\codex.exe")
    etat = @('login', 'status')
  }
  agy = @{
    nom = 'Antigravity'; paquet = 'Google.AntigravityCLI'; aide = 'https://antigravity.google/docs/cli/install'
    commande = 'agy'; places = @("$env:LOCALAPPDATA\agy\bin\agy.exe", "$env:LOCALAPPDATA\Microsoft\WinGet\Links\agy.exe")
    etat = @('login', '--status')
  }
}
$jauges = @(
  @{ cle = 'claude'; titre = 'Claude'; compte = 'Abonnement Claude'; service = $null },
  @{ cle = 'codex'; titre = 'Codex'; compte = 'Abonnement ChatGPT'; service = 'codex' },
  @{ cle = 'gemini'; titre = 'Gemini'; compte = 'Compte Google, par Antigravity'; service = 'agy' },
  @{ cle = 'tiers'; titre = 'Claude/GPT'; compte = 'Compte Google, par Antigravity'; service = 'agy' },
  @{ cle = 'openrouter'; titre = 'OpenRouter'; compte = 'Clé API, chiffrée par Windows sur ce PC'; service = 'openrouter' }
)
function Get-Etat($id) {
  if ($id -eq 'openrouter') { if (Test-Path $fichierCle) { return 'pret' } else { return 'cle' } }
  $s = $services[$id]
  $exe = Find-Commande $s.commande $s.places
  if (-not $exe) { return 'absent' }
  if ((Get-Code $exe $s.etat) -eq 0) { return 'pret' }
  return 'deconnecte'
}
# Installe et connecte ce qui manque. Rend une phrase pour le bilan.
function Install-Service($id) {
  $s = $services[$id]
  if (-not (Find-Commande $s.commande $s.places)) {
    $winget = Find-Commande 'winget' @()
    if (-not $winget) { return "$($s.nom) : à installer à la main (winget manque sur ce PC) : $($s.aide)" }
    Write-Host "`nInstallation : $($s.nom) ($($s.paquet))..." -ForegroundColor Cyan
    & $winget install --id $s.paquet --exact --source winget | Out-Host
    Update-Path
  }
  $exe = Find-Commande $s.commande $s.places
  if (-not $exe) { return "$($s.nom) : l'installation n'a pas abouti. Voir $($s.aide)" }
  if ((Get-Code $exe $s.etat) -ne 0) {
    Write-Host "`nConnexion à $($s.nom) : suis les étapes dans le navigateur..." -ForegroundColor Cyan
    & $exe login | Out-Host
    if ((Get-Code $exe $s.etat) -ne 0) { return "$($s.nom) : installé, mais pas connecté. Relance le configurateur pour réessayer." }
  }
  if ($id -eq 'codex' -and -not (Test-Path (Join-Path $env:USERPROFILE '.codex\sessions'))) {
    return "$($s.nom) : prêt. La jauge se remplira après ta première demande à Codex."
  }
  return "$($s.nom) : prêt."
}

# La clé est chiffrée par Windows : seul ce compte, sur ce PC, peut la relire.
function Install-OpenRouter {
  if ($script:cleSaisie) {
    [IO.File]::WriteAllText($fichierCle, ($script:cleSaisie | ConvertFrom-SecureString), $utf8)
    $script:cleSaisie = $null
  }
  $lecteur = Join-Path $claude 'mods-perso\conso-delegation\outils\openrouter.ps1'
  $r = (& powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $lecteur) -join '' | ConvertFrom-Json
  switch ($r.erreur) {
    'absente' { return "OpenRouter : clé à saisir. Relance le configurateur et colle-la dans la fenêtre." }
    'cle' { return "OpenRouter : clé refusée. Vérifie-la, puis relance le configurateur." }
    'reseau' { return "OpenRouter : clé enregistrée, mais OpenRouter n'a pas répondu. La jauge réessaiera seule." }
  }
  return "OpenRouter : prêt."
}

function Read-Choix {
  try { return @(([IO.File]::ReadAllText($fichierChoix) | ConvertFrom-Json).jauges) } catch { return $null }
}

# ---------- Fenêtre ----------
function Show-Fenetre($etats, $image) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  [Windows.Forms.Application]::EnableVisualStyles()
  $textes = @{ pret = 'Prêt'; deconnecte = 'À connecter'; absent = 'À installer'; cle = 'Clé à saisir' }
  $couleurs = @{ pret = '#1D7A5A'; deconnecte = '#9A5B00'; absent = '#1F5FA8'; cle = '#1F5FA8' }
  $f = New-Object Windows.Forms.Form
  $f.Text = 'Barre de quotas - configuration'; $f.Font = New-Object Drawing.Font('Segoe UI', 10)
  $f.BackColor = 'White'; $f.StartPosition = 'CenterScreen'; $f.FormBorderStyle = 'FixedDialog'
  $f.MaximizeBox = $false; $f.MinimizeBox = $false
  $f.AutoScaleDimensions = New-Object Drawing.SizeF(96, 96); $f.AutoScaleMode = 'Dpi'
  $f.ClientSize = New-Object Drawing.Size(480, 468)
  function Add-Texte($t, $x, $y, $l, $h, $couleur, $police) {
    $e = New-Object Windows.Forms.Label
    $e.Text = $t; $e.Location = New-Object Drawing.Point($x, $y); $e.Size = New-Object Drawing.Size($l, $h)
    $e.ForeColor = $couleur; if ($police) { $e.Font = $police }
    $f.Controls.Add($e); return $e
  }
  $petite = New-Object Drawing.Font('Segoe UI', 9)
  [void](Add-Texte 'Quelles jauges veux-tu afficher ?' 24 20 432 28 '#202020' (New-Object Drawing.Font('Segoe UI Semibold', 13)))
  $deja = Read-Choix
  $cases = @(); $y = 64
  foreach ($j in $jauges) {
    $etat = if ($j.service) { $etats[$j.service] } else { 'pret' }
    $c = New-Object Windows.Forms.CheckBox
    $c.Text = $j.titre; $c.Tag = $j.cle; $c.Location = New-Object Drawing.Point(26, $y); $c.Size = New-Object Drawing.Size(300, 24)
    $c.Checked = if ($deja) { $deja -contains $j.cle } else { $etat -eq 'pret' }
    $f.Controls.Add($c); $cases += $c
    [void](Add-Texte $j.compte 43 ($y + 24) 290 20 '#606060' $petite)
    $e = Add-Texte $textes[$etat] 336 ($y + 2) 120 20 $couleurs[$etat] $petite
    $e.TextAlign = 'MiddleRight'
    $y += 54
    if ($j.cle -eq 'openrouter') {
      $champ = New-Object Windows.Forms.TextBox
      $champ.UseSystemPasswordChar = $true; $champ.Font = $petite
      $champ.Location = New-Object Drawing.Point(46, ($y - 4)); $champ.Size = New-Object Drawing.Size(286, 24)
      $caseCle = $c
      $champ.Add_TextChanged({ if ($champ.Text.Trim()) { $caseCle.Checked = $true } }.GetNewClosure())
      $lien = New-Object Windows.Forms.LinkLabel
      $lien.Text = if ($etat -eq 'pret') { 'Changer de clé' } else { 'Créer une clé' }
      $lien.Font = $petite; $lien.TextAlign = 'MiddleRight'
      $lien.Location = New-Object Drawing.Point(336, ($y - 3)); $lien.Size = New-Object Drawing.Size(120, 20)
      $lien.Add_LinkClicked({ Start-Process 'https://openrouter.ai/settings/keys' })
      $f.Controls.AddRange(@($champ, $lien))
      $y += 32
    }
  }
  [void](Add-Texte "Ce qui manque est installé par winget, depuis OpenAI et Google. Tu te connectes ensuite toi-même dans le navigateur." 24 ($y + 4) 432 40 '#606060' $petite)
  $ok = New-Object Windows.Forms.Button
  $ok.Text = 'Installer'; $ok.Size = New-Object Drawing.Size(110, 32); $ok.Location = New-Object Drawing.Point(346, 422)
  $ok.DialogResult = 'OK'
  $non = New-Object Windows.Forms.Button
  $non.Text = 'Annuler'; $non.Size = New-Object Drawing.Size(110, 32); $non.Location = New-Object Drawing.Point(228, 422)
  $non.DialogResult = 'Cancel'
  $f.Controls.AddRange(@($ok, $non)); $f.AcceptButton = $ok; $f.CancelButton = $non
  # Au moins une jauge, et une clé si OpenRouter est coché.
  $aCle = $etats['openrouter'] -eq 'pret'
  $maj = {
    $ok.Enabled = @($cases | Where-Object { $_.Checked }).Count -gt 0 -and (-not $caseCle.Checked -or $aCle -or $champ.Text.Trim())
  }.GetNewClosure()
  $champ.Add_TextChanged($maj)
  foreach ($c in $cases) { $c.Add_CheckedChanged($maj) }
  & $maj
  if ($image) {
    $f.ShowInTaskbar = $false; $f.StartPosition = 'Manual'; $f.Location = New-Object Drawing.Point(-3000, -3000); $f.Show()
    $b = New-Object Drawing.Bitmap($f.Width, $f.Height)
    $f.DrawToBitmap($b, (New-Object Drawing.Rectangle(0, 0, $f.Width, $f.Height)))
    $b.Save($image); $f.Close(); return $null
  }
  $f.TopMost = $true
  if ($f.ShowDialog() -ne 'OK') { return $null }
  if ($caseCle.Checked -and $champ.Text.Trim()) {
    $script:cleSaisie = ConvertTo-SecureString $champ.Text.Trim() -AsPlainText -Force
    $champ.Clear()
  }
  return @($cases | Where-Object { $_.Checked } | ForEach-Object { $_.Tag })
}

# ---------- Plugin ----------
function Install-Plugin($moteur) {
  $perso = Join-Path $claude 'mods-perso'
  $cible = Join-Path $perso 'conso-delegation'
  New-Item -ItemType Directory -Force $cible | Out-Null
  Copy-Item (Join-Path $PSScriptRoot 'plugin\*') $cible -Recurse -Force

  # Le catalogue local : les autres plugins déjà présents sont gardés.
  $catalogue = Join-Path $perso '.claude-plugin\marketplace.json'
  New-Item -ItemType Directory -Force (Split-Path $catalogue) | Out-Null
  $entree = [pscustomobject]@{ name = 'conso-delegation'; source = './conso-delegation'; description = 'Quotas Claude, Codex et Antigravity' }
  if (Test-Path $catalogue) {
    $c = [IO.File]::ReadAllText($catalogue) | ConvertFrom-Json
    $autres = @($c.plugins | Where-Object { $_ -and $_.name -ne 'conso-delegation' })
    Set-Champ $c 'plugins' @($autres + $entree)
  } else {
    $c = [pscustomobject]@{ name = 'mods-perso'; owner = [pscustomobject]@{ name = 'Perso' }; plugins = @($entree) }
  }
  [IO.File]::WriteAllText($catalogue, ($c | ConvertTo-Json -Depth 100), $utf8)

  $reglages = Join-Path $claude 'settings.json'
  if (Test-Path $reglages) {
    $sauvegarde = "$reglages.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
    Copy-Item $reglages $sauvegarde
    Write-Host "Sauvegarde des réglages : $sauvegarde"
  }
  & $moteur plugin marketplace add $perso | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "Claude a refusé le catalogue (code $LASTEXITCODE)." }
  & $moteur plugin install 'conso-delegation@mods-perso' | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "Claude a refusé le plugin (code $LASTEXITCODE)." }
  $liste = (& $moteur plugin list) -join "`n"
  if ($liste -notmatch 'conso-delegation@mods-perso') { throw "Le plugin n'apparaît pas dans la liste de Claude." }
}

# ---------- Déroulé ----------
try {
  $connues = @($jauges | ForEach-Object { $_.cle })
  if ($Choix) {
    $voulues = @($Choix -split '[,; ]+' | Where-Object { $_ })
    $fausses = @($voulues | Where-Object { $connues -notcontains $_ })
    if ($fausses.Count) { throw "Jauge inconnue : $($fausses -join ', '). Possibles : $($connues -join ', ')." }
  } else {
    Write-Host 'Vérification de ce qui est déjà installé...'
    $etats = @{ codex = (Get-Etat 'codex'); agy = (Get-Etat 'agy'); openrouter = (Get-Etat 'openrouter') }
    $voulues = @(Show-Fenetre $etats $Apercu | Where-Object { $_ })
    if ($Apercu) { exit 0 }
    if (-not $voulues.Count) { Write-Host "Annulé, rien n'a été modifié."; exit 0 }
  }

  $moteur = Find-Claude
  if (-not $moteur) {
    if (-not (Test-Path "$env:LOCALAPPDATA\AnthropicClaude") -and (Find-Commande 'winget' @())) {
      Write-Host "`nL'app Claude est nécessaire. Installation (Anthropic.Claude)..." -ForegroundColor Cyan
      & winget install --id Anthropic.Claude --exact --source winget | Out-Host
    }
    throw "ouvre l'app Claude, connecte-toi, ouvre une fois l'onglet Code, puis relance ce configurateur."
  }

  Install-Plugin $moteur
  [IO.File]::WriteAllText($fichierChoix, (@{ jauges = @($connues | Where-Object { $voulues -contains $_ }) } | ConvertTo-Json), $utf8)

  $bilan = @()
  foreach ($id in @($jauges | Where-Object { $_.service -and $voulues -contains $_.cle } | ForEach-Object { $_.service } | Select-Object -Unique)) {
    try { $bilan += if ($id -eq 'openrouter') { Install-OpenRouter } else { Install-Service $id } } catch { $bilan += "$(if ($id -eq 'openrouter') { 'OpenRouter' } else { $services[$id].nom }) : $($_.Exception.Message)" }
  }

  Write-Host "`nBarre de quotas installée." -ForegroundColor Green
  $bilan | ForEach-Object { Write-Host "- $_" }
  Write-Host "`nPremière installation : quitte complètement l'app Claude, puis rouvre-la."
  Write-Host 'Simple changement de jauges : il apparaît en 30 secondes environ.'
} catch {
  Write-Host "`nInstallation interrompue : $($_.Exception.Message)" -ForegroundColor Red
  exit 1
}
