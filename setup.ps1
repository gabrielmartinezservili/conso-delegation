# No parameter: opens the window. -Choix claude,codex,gemini,tiers,openrouter: sets up without a window.
# -Apercu file.png: saves an image of the window without installing anything.
param([string]$Choix, [string]$Apercu)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$claude = Join-Path $env:USERPROFILE '.claude'
$fichierChoix = Join-Path $claude 'conso-delegation.json'
$fichierCle = Join-Path $claude 'conso-openrouter.cle'
$script:cleSaisie = $null

# ---------- Tools ----------
function Set-Champ($objet, $nom, $valeur) {
  if ($objet.PSObject.Properties[$nom]) { $objet.$nom = $valeur }
  else { $objet | Add-Member -NotePropertyName $nom -NotePropertyValue $valeur }
}
# Windows keeps what the Claude app installs in the app's own folder, which other programs see at another path.
function Find-Commande($nom, [string[]]$places) {
  $local = "$env:LOCALAPPDATA\"
  foreach ($p in $places) {
    if (Test-Path $p) { return $p }
    if (-not $p.StartsWith($local)) { continue }
    $range = Get-Item "${local}Packages\Claude_*\LocalCache\Local\$($p.Substring($local.Length))" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($range) { return $range.FullName }
  }
  $c = Get-Command $nom -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($c) { return $c.Source }
}
# The exit code of a command whose output does not matter.
function Get-Code($exe, [string[]]$arguments) {
  $ErrorActionPreference = 'Continue'
  try { & $exe @arguments *> $null; return $LASTEXITCODE } catch { return 1 }
}
# A program installed just now is not in this window's PATH yet.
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
  @{ cle = 'claude'; titre = 'Claude'; compte = 'Claude subscription'; service = $null },
  @{ cle = 'codex'; titre = 'Codex'; compte = 'ChatGPT subscription'; service = 'codex' },
  @{ cle = 'gemini'; titre = 'Gemini'; compte = 'Google account, through Antigravity'; service = 'agy' },
  @{ cle = 'tiers'; titre = 'Claude/GPT'; compte = 'Google account, through Antigravity'; service = 'agy' },
  @{ cle = 'openrouter'; titre = 'OpenRouter'; compte = 'API key, encrypted by Windows on this PC'; service = 'openrouter' }
)
function Get-Etat($id) {
  if ($id -eq 'openrouter') { if (Test-Path $fichierCle) { return 'pret' } else { return 'cle' } }
  $s = $services[$id]
  $exe = Find-Commande $s.commande $s.places
  if (-not $exe) { return 'absent' }
  if ((Get-Code $exe $s.etat) -eq 0) { return 'pret' }
  return 'deconnecte'
}
# Installs and signs in to what is missing. Returns one line for the summary.
function Install-Service($id) {
  $s = $services[$id]
  if (-not (Find-Commande $s.commande $s.places)) {
    $winget = Find-Commande 'winget' @()
    if (-not $winget) { return "$($s.nom): install it by hand (winget is missing on this PC): $($s.aide)" }
    Write-Host "`nInstalling $($s.nom) ($($s.paquet))..." -ForegroundColor Cyan
    & $winget install --id $s.paquet --exact --source winget | Out-Host
    Update-Path
  }
  $exe = Find-Commande $s.commande $s.places
  if (-not $exe) { return "$($s.nom): the installation did not complete. See $($s.aide)" }
  if ((Get-Code $exe $s.etat) -ne 0) {
    Write-Host "`nSigning in to $($s.nom): follow the steps in the browser..." -ForegroundColor Cyan
    & $exe login | Out-Host
    if ((Get-Code $exe $s.etat) -ne 0) { return "$($s.nom): installed, but not signed in. Run the setup again to retry." }
  }
  if ($id -eq 'codex' -and -not (Test-Path (Join-Path $env:USERPROFILE '.codex\sessions'))) {
    return "$($s.nom): ready. The gauge will fill in after your first Codex request."
  }
  return "$($s.nom): ready."
}

# The key is encrypted by Windows: only this account, on this PC, can read it back.
function Install-OpenRouter {
  if ($script:cleSaisie) {
    [IO.File]::WriteAllText($fichierCle, ($script:cleSaisie | ConvertFrom-SecureString), $utf8)
    $script:cleSaisie = $null
  }
  $lecteur = Join-Path $claude 'mods-perso\conso-delegation\outils\openrouter.ps1'
  $r = (& powershell -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $lecteur) -join '' | ConvertFrom-Json
  switch ($r.erreur) {
    'absente' { return "OpenRouter: key missing. Run the setup again and paste it in the window." }
    'cle' { return "OpenRouter: key rejected. Check it, then run the setup again." }
    'reseau' { return "OpenRouter: key saved, but OpenRouter did not answer. The gauge will retry on its own." }
  }
  return "OpenRouter: ready."
}

function Read-Choix {
  try { return @(([IO.File]::ReadAllText($fichierChoix) | ConvertFrom-Json).jauges) } catch { return $null }
}

# ---------- Window ----------
function Show-Fenetre($etats, $image) {
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  [Windows.Forms.Application]::EnableVisualStyles()
  $textes = @{ pret = 'Ready'; deconnecte = 'Sign-in needed'; absent = 'To install'; cle = 'Key needed' }
  $couleurs = @{ pret = '#1D7A5A'; deconnecte = '#9A5B00'; absent = '#1F5FA8'; cle = '#1F5FA8' }
  $f = New-Object Windows.Forms.Form
  $f.Text = 'Quota bar - setup'; $f.Font = New-Object Drawing.Font('Segoe UI', 10)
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
  [void](Add-Texte 'Which gauges do you want to show?' 24 20 432 28 '#202020' (New-Object Drawing.Font('Segoe UI Semibold', 13)))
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
      $lien.Text = if ($etat -eq 'pret') { 'Change key' } else { 'Create a key' }
      $lien.Font = $petite; $lien.TextAlign = 'MiddleRight'
      $lien.Location = New-Object Drawing.Point(336, ($y - 3)); $lien.Size = New-Object Drawing.Size(120, 20)
      $lien.Add_LinkClicked({ Start-Process 'https://openrouter.ai/settings/keys' })
      $f.Controls.AddRange(@($champ, $lien))
      $y += 32
    }
  }
  [void](Add-Texte "Anything missing is installed with winget, from OpenAI and Google. You then sign in yourself in the browser." 24 ($y + 4) 432 40 '#606060' $petite)
  $ok = New-Object Windows.Forms.Button
  $ok.Text = 'Install'; $ok.Size = New-Object Drawing.Size(110, 32); $ok.Location = New-Object Drawing.Point(346, 422)
  $ok.DialogResult = 'OK'
  $non = New-Object Windows.Forms.Button
  $non.Text = 'Cancel'; $non.Size = New-Object Drawing.Size(110, 32); $non.Location = New-Object Drawing.Point(228, 422)
  $non.DialogResult = 'Cancel'
  $f.Controls.AddRange(@($ok, $non)); $f.AcceptButton = $ok; $f.CancelButton = $non
  # At least one gauge, and a key if OpenRouter is checked.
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

  # The local catalog: other plugins already there are kept.
  $catalogue = Join-Path $perso '.claude-plugin\marketplace.json'
  New-Item -ItemType Directory -Force (Split-Path $catalogue) | Out-Null
  $entree = [pscustomobject]@{ name = 'conso-delegation'; source = './conso-delegation'; description = 'Claude, Codex, Antigravity and OpenRouter quotas' }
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
    Write-Host "Settings backup: $sauvegarde"
  }
  & $moteur plugin marketplace add $perso | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "Claude rejected the catalog (code $LASTEXITCODE)." }
  & $moteur plugin install 'conso-delegation@mods-perso' | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "Claude rejected the plugin (code $LASTEXITCODE)." }
  $liste = (& $moteur plugin list) -join "`n"
  if ($liste -notmatch 'conso-delegation@mods-perso') { throw "The plugin does not appear in Claude's list." }
}

# ---------- Main ----------
try {
  $connues = @($jauges | ForEach-Object { $_.cle })
  if ($Choix) {
    $voulues = @($Choix -split '[,; ]+' | Where-Object { $_ })
    $fausses = @($voulues | Where-Object { $connues -notcontains $_ })
    if ($fausses.Count) { throw "Unknown gauge: $($fausses -join ', '). Available: $($connues -join ', ')." }
  } else {
    Write-Host 'Checking what is already installed...'
    $etats = @{ codex = (Get-Etat 'codex'); agy = (Get-Etat 'agy'); openrouter = (Get-Etat 'openrouter') }
    $voulues = @(Show-Fenetre $etats $Apercu | Where-Object { $_ })
    if ($Apercu) { exit 0 }
    if (-not $voulues.Count) { Write-Host "Cancelled, nothing was changed."; exit 0 }
  }

  $moteur = Find-Claude
  if (-not $moteur) {
    if (-not (Test-Path "$env:LOCALAPPDATA\AnthropicClaude") -and (Find-Commande 'winget' @())) {
      Write-Host "`nThe Claude app is required. Installing (Anthropic.Claude)..." -ForegroundColor Cyan
      & winget install --id Anthropic.Claude --exact --source winget | Out-Host
    }
    throw "open the Claude app, sign in, open the Code tab once, then run this setup again."
  }

  Install-Plugin $moteur
  [IO.File]::WriteAllText($fichierChoix, (@{ jauges = @($connues | Where-Object { $voulues -contains $_ }) } | ConvertTo-Json), $utf8)

  $bilan = @()
  foreach ($id in @($jauges | Where-Object { $_.service -and $voulues -contains $_.cle } | ForEach-Object { $_.service } | Select-Object -Unique)) {
    try { $bilan += if ($id -eq 'openrouter') { Install-OpenRouter } else { Install-Service $id } } catch { $bilan += "$(if ($id -eq 'openrouter') { 'OpenRouter' } else { $services[$id].nom }): $($_.Exception.Message)" }
  }

  Write-Host "`nQuota bar installed." -ForegroundColor Green
  $bilan | ForEach-Object { Write-Host "- $_" }
  Write-Host "`nFirst installation: quit the Claude app completely, then open it again."
  Write-Host 'If you only changed gauges: the change shows up within about 30 seconds.'
} catch {
  Write-Host "`nSetup stopped: $($_.Exception.Message)" -ForegroundColor Red
  exit 1
}
