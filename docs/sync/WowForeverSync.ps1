# WOWFOREVER — synchroniseur automatique (Windows)
# Relit la sauvegarde de l'addon WowForeverOptimizer (écrite par le jeu à chaque déconnexion ou /reload)
# et envoie à l'espace de guilde : la guilde (fiches, sorties, recettes), la banque de guilde (contenu, dépôts et
# retraits) et tes personnages (onglet Perso du site). Se met à jour tout seul une fois par jour.
# Installé par le fichier téléchargé depuis le site (Guilde -> Réglages) : il tourne toutes les 5 minutes, sans fenêtre.
param([switch]$Install, [switch]$Uninstall, [switch]$Now)

$ErrorActionPreference = 'Stop'
$Slug = '__SLUG__'
$Code = '__CODE__'
$Url  = 'https://pnizdddritizjbsksoir.supabase.co/functions/v1/wowforever-guild'
$Key  = 'sb_publishable_FzetjMxWmdjSaTHWl1uZSg_HhMyErQI'
$Dir  = Join-Path $env:LOCALAPPDATA 'WowForeverSync'
$Task = 'WowForeverSync'
$StateFile = Join-Path $Dir 'state.json'
$LogFile = Join-Path $Dir 'sync.log'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Write-Log([string]$m) {
  try {
    if (-not (Test-Path $Dir)) { New-Item -ItemType Directory -Path $Dir -Force | Out-Null }
    if ((Test-Path $LogFile) -and (Get-Item $LogFile).Length -gt 200KB) { Remove-Item $LogFile -Force }
    Add-Content -Path $LogFile -Value ("{0:yyyy-MM-dd HH:mm:ss} {1}" -f (Get-Date), $m) -Encoding UTF8
  } catch { }
}

# Dossiers WTF\Account de WoW Forever (registre de Blizzard, emplacements habituels, tous les disques)
function Find-Accounts {
  $roots = New-Object System.Collections.Generic.List[string]
  foreach ($k in 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft', 'HKLM:\SOFTWARE\Blizzard Entertainment\World of Warcraft') {
    try { $p = (Get-ItemProperty -Path $k -ErrorAction Stop).InstallPath; if ($p) { $roots.Add((Split-Path ($p.TrimEnd('\')) -Parent)) } } catch { }
  }
  foreach ($d in (Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue)) {
    foreach ($sub in 'Program Files (x86)\World of Warcraft', 'Program Files\World of Warcraft', 'World of Warcraft', 'Games\World of Warcraft', 'Jeux\World of Warcraft', 'Battle.net\World of Warcraft') {
      $roots.Add((Join-Path $d.Root $sub))
    }
  }
  $out = @()
  foreach ($r in ($roots | Select-Object -Unique)) {
    $acc = Join-Path $r '_forever_\WTF\Account'
    if (Test-Path $acc) { $out += $acc }
  }
  return $out | Select-Object -Unique
}

# Chaîne Lua telle que le jeu l'écrit ("…" avec \" \\ \n \ddd) -> texte
function ConvertFrom-LuaString([string]$s) {
  $sb = New-Object System.Text.StringBuilder
  $i = 0
  while ($i -lt $s.Length) {
    $c = $s[$i]
    if ($c -eq [char]92 -and $i + 1 -lt $s.Length) {
      $n = $s[$i + 1]
      if ($n -ceq [char]'n' -or $n -eq [char]10) { [void]$sb.Append([char]10); $i += 2 }
      elseif ($n -ceq [char]'r') { $i += 2 }
      elseif ($n -ceq [char]'t') { [void]$sb.Append([char]9); $i += 2 }
      elseif ($n -ge [char]'0' -and $n -le [char]'9') {
        $m = [regex]::Match($s.Substring($i + 1), '^\d{1,3}')
        [void]$sb.Append([char][int]$m.Value); $i += 1 + $m.Length
      }
      else { [void]$sb.Append($n); $i += 2 }
    }
    else { [void]$sb.Append($c); $i++ }
  }
  return $sb.ToString()
}

function Send-Wfo($body) {
  $body.slug = $script:Slug; $body.code = $script:Code
  $json = $body | ConvertTo-Json -Depth 6 -Compress
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
  return Invoke-RestMethod -Method Post -Uri $Url -Headers @{ apikey = $Key } -ContentType 'application/json; charset=utf-8' -Body $bytes -TimeoutSec 60
}

function Get-State {
  try { if (Test-Path $StateFile) { return Get-Content $StateFile -Raw -Encoding UTF8 | ConvertFrom-Json } } catch { }
  return [pscustomobject]@{ account = [guid]::NewGuid().ToString('N').Substring(0, 16); files = @{} }
}

# Connexion automatique : la guilde lue dans la sauvegarde de l'addon, sans identifiant ni code à saisir
function Set-StateValue($state, [string]$name, $value) {
  if ($state.PSObject.Properties[$name]) { $state.$name = $value } else { $state | Add-Member -NotePropertyName $name -NotePropertyValue $value }
}
function Connect-Guild($state, [string]$txt, $chars) {
  if ($state.slug -and $state.code) { $script:Slug = $state.slug; $script:Code = $state.code; return $true }
  if ($script:Slug -and $script:Slug -ne '__SLUG__') { return $true }
  $g = [regex]::Match($txt, '\["syncGuild"\]\s*=\s*"WFOG2\|([^|"]+)')
  if (-not $g.Success -or $chars.Count -eq 0) { Write-Log 'Pas encore de guilde dans la sauvegarde de l''addon.'; return $false }
  $guild = ($g.Groups[1].Value -split '@')[0]
  $char = ((@($chars.Keys) | Select-Object -First 10) -join ',')
  $json = (@{ action = 'auto'; guild = $guild; char = $char; account = $state.account } | ConvertTo-Json -Compress)
  try {
    $r = Invoke-RestMethod -Method Post -Uri $Url -Headers @{ apikey = $Key } -ContentType 'application/json; charset=utf-8' -Body ([System.Text.Encoding]::UTF8.GetBytes($json)) -TimeoutSec 60
    Set-StateValue $state 'slug' $r.slug; Set-StateValue $state 'code' $r.code
    $script:Slug = $r.slug; $script:Code = $r.code
    Set-StateValue $state 'guild' $guild
    Write-Log "Guilde connectée automatiquement : $guild ($($r.role))."
    return $true
  } catch { Write-Log "Connexion de la guilde : $($_.Exception.Message)"; return $false }
}
# Nom de guilde comparable, comme le fait le serveur (espaces réduits, minuscules)
function Get-NameKey([string]$s) {
  if (-not $s) { return '' }
  return ($s.Trim() -replace '\s+', ' ').ToLowerInvariant()
}
# Guilde de l'espace connecté : retenue à la connexion, sinon demandée une fois au serveur
function Get-ConnectedGuild($state) {
  if ($state.guild) { return [string]$state.guild }
  try {
    $r = Send-Wfo @{ action = 'get' }
    if ($r.guild -and $r.guild.name) { Set-StateValue $state 'guild' ([string]$r.guild.name); return [string]$r.guild.name }
  } catch { Write-Log "Guilde connectée : $($_.Exception.Message)" }
  return ''
}
# Guilde écrite en tête d'un export de l'addon (« WFOG2|guilde@…|… », « WFOB1|guilde|… »)
function Get-HeaderGuild([string]$raw) {
  $f = $raw -split '\|'
  if ($f.Count -lt 2) { return '' }
  return Get-NameKey (($f[1] -split '@')[0])
}
# Lien personnel (une seule fois) : ouvre le site connecté à ta guilde et à tes personnages, à ouvrir aussi sur le téléphone
function Show-PersonalLink($state) {
  if ($state.linkShown -or -not $script:Slug -or $script:Slug -eq '__SLUG__') { return }
  $link = "https://cronobots.github.io/WOWFOREVER/#wfo=$($script:Slug).$($script:Code).$($state.account)"
  Set-StateValue $state 'link' $link; Set-StateValue $state 'linkShown' $true
  Write-Log "Lien personnel : $link"
  try { Start-Process $link } catch { }
}

function Invoke-Sync([switch]$Force) {
  $state = Get-State
  $files = @{}
  if ($state.files -is [hashtable]) { foreach ($k in $state.files.Keys) { $files[$k] = $state.files[$k] } }
  elseif ($state.files) { foreach ($p in $state.files.PSObject.Properties) { $files[$p.Name] = $p.Value } }
  $accounts = Find-Accounts
  if (-not $accounts) { Write-Log 'WoW Forever introuvable (dossier _forever_\WTF\Account).'; return 'WoW Forever introuvable sur ce PC.' }
  $sent = 0; $msg = @()
  $connected = $null
  foreach ($acc in $accounts) {
    foreach ($f in (Get-ChildItem -Path $acc -Filter 'WowForeverOptimizer.lua' -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Directory.Name -eq 'SavedVariables' })) {
      $stamp = $f.LastWriteTimeUtc.Ticks.ToString()
      if (-not $Force -and $files[$f.FullName] -eq $stamp) { continue }
      $txt = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
      $ok = $true
      # Personnages : ["Nom-Royaume"] = "WFO2|…"
      $chars = @{}
      foreach ($m in [regex]::Matches($txt, '\["([^"\]]+)"\]\s*=\s*"(WFO2\|(?:[^"\\]|\\.)*)"')) { $chars[$m.Groups[1].Value] = ConvertFrom-LuaString $m.Groups[2].Value }
      if (-not (Connect-Guild $state $txt $chars)) { continue }
      # La liste et la banque ne partent que vers l'espace de leur guilde (sauvegarde écrite par un personnage d'une
      # autre guilde : rien n'est envoyé, au lieu de mélanger les deux guildes)
      if ($null -eq $connected) { $connected = Get-NameKey (Get-ConnectedGuild $state) }
      if ($chars.Count -gt 0) {
        try { $r = Send-Wfo @{ action = 'chars'; chars = $chars; account = $state.account }; $msg += "$($chars.Count) personnage(s)"; $sent++ }
        catch { $ok = $false; Write-Log "Envoi des personnages : $($_.Exception.Message)" }
      }
      # Guilde : ["syncGuild"] = "WFOG2|…" (lignes séparées par ^^)
      $g = [regex]::Match($txt, '\["syncGuild"\]\s*=\s*"((?:[^"\\]|\\.)*)"')
      if ($g.Success) {
        $raw = ConvertFrom-LuaString $g.Groups[1].Value
        if (-not $connected -or (Get-HeaderGuild $raw) -ne $connected) { Write-Log "Liste de la guilde « $(Get-HeaderGuild $raw) » non envoyée : ce n'est pas la guilde de l'espace connecté." }
        else {
          try { $r = Send-Wfo @{ action = 'publish'; raw = $raw; auto = $true }; $msg += 'guilde'; $sent++ }
          catch { $ok = $false; Write-Log "Envoi de la guilde : $($_.Exception.Message)" }
        }
      }
      # Objets vus en jeu (client français) : ["syncItems"] = { [id] = "Nom~niveau requis", … }
      $blk = [regex]::Match($txt, '\["syncItems"\]\s*=\s*\{(.*?)\n\s*\}', 'Singleline')
      if ($blk.Success) {
        $items = @{}
        foreach ($m in [regex]::Matches($blk.Groups[1].Value, '\[(\d+)\]\s*=\s*"((?:[^"\\]|\\.)*)"')) { $items[$m.Groups[1].Value] = ConvertFrom-LuaString $m.Groups[2].Value }
        if ($items.Count -gt 0) {
          try { $r = Send-Wfo @{ action = 'items'; items = $items; locale = 'frFR' }; $msg += "$($items.Count) objet(s)"; $sent++ }
          catch { $ok = $false; Write-Log "Envoi des objets : $($_.Exception.Message)" }
        }
      }
      # Marchands : ["syncVendor"] = { [id] = "prix~monnaies~grade", … }
      $vb = [regex]::Match($txt, '\["syncVendor"\]\s*=\s*\{(.*?)\n\s*\}', 'Singleline')
      if ($vb.Success) {
        $vend = @{}
        foreach ($m in [regex]::Matches($vb.Groups[1].Value, '\[(\d+)\]\s*=\s*"((?:[^"\\]|\\.)*)"')) { $vend[$m.Groups[1].Value] = ConvertFrom-LuaString $m.Groups[2].Value }
        if ($vend.Count -gt 0) {
          try { $r = Send-Wfo @{ action = 'items'; vendor = $vend; locale = 'frFR' }; $msg += "$($vend.Count) prix de marchand"; $sent++ }
          catch { $ok = $false; Write-Log "Envoi des marchands : $($_.Exception.Message)" }
        }
      }
      # Banque de guilde : ["syncBank"] = "WFOB1|…" (contenu + journal des dépôts et retraits)
      $gb = [regex]::Match($txt, '\["syncBank"\]\s*=\s*"((?:[^"\\]|\\.)*)"')
      if ($gb.Success) {
        $raw = ConvertFrom-LuaString $gb.Groups[1].Value
        if (-not $connected -or (Get-HeaderGuild $raw) -ne $connected) { Write-Log "Banque de la guilde « $(Get-HeaderGuild $raw) » non envoyée : ce n'est pas la guilde de l'espace connecté." }
        else {
          try { $r = Send-Wfo @{ action = 'bank'; raw = $raw }; $msg += "banque de guilde (+$($r.added))"; $sent++ }
          catch { $ok = $false; Write-Log "Envoi de la banque : $($_.Exception.Message)" }
        }
      }
      # Hôtel des ventes, inventaires de tes personnages, monstres rares et trésors (addon 3.8)
      foreach ($pair in @(@('syncAH', 'ah', 'prix HV'), @('syncInv', 'inv', 'inventaires'), @('syncRares', 'rares', 'rares'))) {
        $mm = [regex]::Match($txt, '\["' + $pair[0] + '"\]\s*=\s*"((?:[^"\\]|\\.)*)"')
        if ($mm.Success) {
          try { $r = Send-Wfo @{ action = $pair[1]; raw = (ConvertFrom-LuaString $mm.Groups[1].Value); account = $state.account }; $msg += "$($pair[2]) ($($r.n))"; $sent++ }
          catch { $ok = $false; Write-Log "Envoi $($pair[2]) : $($_.Exception.Message)" }
        }
      }
      if ($ok) { $files[$f.FullName] = $stamp }
    }
  }
  $state.files = $files
  if ($sent) { Show-PersonalLink $state }
  try { $state | ConvertTo-Json -Depth 4 | Set-Content -Path $StateFile -Encoding UTF8 } catch { }
  if ($sent) { Write-Log ("Envoyé : " + ($msg -join ', ')) }
  return $(if ($sent) { "Envoyé : " + ($msg -join ', ') } else { 'Rien de nouveau (la sauvegarde du jeu est écrite à la déconnexion ou après /reload).' })
}

if ($Uninstall) {
  schtasks.exe /Delete /TN $Task /F 2>$null | Out-Null
  Remove-Item -Path $Dir -Recurse -Force -ErrorAction SilentlyContinue
  Add-Type -AssemblyName System.Windows.Forms
  [System.Windows.Forms.MessageBox]::Show('Synchronisation Forever Optimizer désinstallée.', 'Forever Optimizer') | Out-Null
  return
}

if ($Install) {
  New-Item -ItemType Directory -Path $Dir -Force | Out-Null
  $self = Join-Path $Dir 'sync.ps1'
  if ($PSCommandPath -ne $self) { Copy-Item -Path $PSCommandPath -Destination $self -Force }
  # Lanceur sans fenêtre : tâche planifiée toutes les 5 minutes pour ton compte Windows (pas besoin d'être administrateur)
  $vbs = Join-Path $Dir 'run.vbs'
  $line = 'CreateObject("WScript.Shell").Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -File ""' + $self + '""", 0, False'
  Set-Content -Path $vbs -Value $line -Encoding ASCII
  schtasks.exe /Create /F /SC MINUTE /MO 5 /TN $Task /TR ("wscript.exe `"" + $vbs + "`"") | Out-Null
  $accounts = Find-Accounts
  $res = Invoke-Sync -Force
  Add-Type -AssemblyName System.Windows.Forms
  $where = if ($accounts) { "WoW Forever trouvé : " + ($accounts -join ', ') } else { "WoW Forever n'a pas été trouvé : vérifie qu'il est installé, puis relance ce fichier." }
  [System.Windows.Forms.MessageBox]::Show("Synchronisation automatique installée.`n`n$where`n`n$res`n`nElle tourne toute seule toutes les 5 minutes. Tes données partent après chaque déconnexion ou /reload en jeu.", 'WOWFOREVER') | Out-Null
  return
}

# Mise à jour automatique (une fois par jour) : dernière version publiée sur le site, avec ta guilde et ton code
function Update-Self {
  try {
    $self = Join-Path $Dir 'sync.ps1'
    if ($PSCommandPath -ne $self) { return }
    $mark = Join-Path $Dir 'updated.txt'
    if ((Test-Path $mark) -and ((Get-Item $mark).LastWriteTime -gt (Get-Date).AddHours(-24))) { return }
    Set-Content -Path $mark -Value (Get-Date -Format o) -Encoding ASCII
    $new = (Invoke-WebRequest -UseBasicParsing -Uri 'https://cronobots.github.io/WOWFOREVER/sync/WowForeverSync.ps1' -TimeoutSec 30).Content
    if ($new -is [byte[]]) { $new = [System.Text.Encoding]::UTF8.GetString($new) }
    $new = $new.TrimStart([char]0xFEFF)
    if (-not ($new -match '^\s*# WOWFOREVER' -and $new -match 'function Invoke-Sync')) { return }
    # Seules les deux lignes de réglage reçoivent ta guilde et ton code
    $q = [char]39
    $lines = $new -split "`r?`n"
    $hasSlug = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match '^\$Slug = ') { $lines[$i] = '$Slug = ' + $q + $Slug.Replace("$q", "$q$q") + $q; $hasSlug = $true }
      elseif ($lines[$i] -match '^\$Code = ') { $lines[$i] = '$Code = ' + $q + $Code.Replace("$q", "$q$q") + $q }
    }
    if (-not $hasSlug) { return }
    $new = $lines -join "`r`n"
    $old = [System.IO.File]::ReadAllText($self, [System.Text.Encoding]::UTF8)
    if ($new -ne $old) {
      [System.IO.File]::WriteAllText($self, $new, (New-Object System.Text.UTF8Encoding($true)))
      Write-Log 'Synchroniseur mis à jour.'
    }
  } catch { Write-Log "Mise à jour : $($_.Exception.Message)" }
}

try { $r = Invoke-Sync -Force:$Now; if ($Now) { Write-Output $r } } catch { Write-Log "Erreur : $($_.Exception.Message)" }
Update-Self
