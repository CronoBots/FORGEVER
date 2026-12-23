# Correction des erreurs de FORGEVER, lancée par le Planificateur de tâches à l'ouverture de la session Windows.
# Ne lance Claude que si la sauvegarde FORGEVER.lua a changé depuis le dernier passage réussi. Un seul passage à la fois.
$ErrorActionPreference = 'Stop'

$Depot     = 'C:\Users\vince\Documents\WOWFOREVER'
$Sauvegarde = 'C:\Program Files (x86)\World of Warcraft\_forever_\WTF\Account\BOSSOFWOW\SavedVariables\FORGEVER.lua'
$Dossier   = Join-Path $env:LOCALAPPDATA 'FORGEVER-correction'
$Regles    = Join-Path $Dossier 'regles.md'
$Empreinte = Join-Path $Dossier 'derniere_reussite.txt'   # empreinte SHA-256 de la sauvegarde au dernier passage réussi
$Lecture   = Join-Path $Dossier 'lecture'                  # le seul dossier hors du dépôt que Claude voit
$Copie     = Join-Path $Lecture 'FORGEVER.lua'             # copie lue par Claude (l'original n'est jamais touché)
$Resumes   = Join-Path $Dossier 'resumes'
$Journal   = Join-Path $Dossier 'resumes.log'              # une ligne par lancement, même quand rien n'a changé
New-Item -ItemType Directory -Force -Path $Dossier, $Resumes, $Lecture | Out-Null

# Accents : l'échange avec git et Claude se fait en UTF-8 (PowerShell 5.1 est en ASCII par défaut)
$OutputEncoding = New-Object System.Text.UTF8Encoding($false)
try { [Console]::OutputEncoding = $OutputEncoding } catch { }

# Claude n'est pas dans le PATH : c'est celui de l'application de bureau, dans un dossier qui change à chaque mise à jour
function Trouver-Claude {
  $c = Get-Command claude -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  $x = Get-ChildItem -Path (Join-Path $env:LOCALAPPDATA 'Claude-Data\*\claude-code\*\*\claude.exe') -ErrorAction SilentlyContinue |
    Sort-Object { try { [version]$_.Directory.Parent.Name } catch { [version]'0.0' } } | Select-Object -Last 1
  if ($x) { return $x.FullName }
  throw 'claude.exe introuvable'
}

function Ecrire-Journal($texte) {
  Add-Content -Path $Journal -Encoding UTF8 -Value ("{0:yyyy-MM-dd HH:mm}  {1}" -f (Get-Date), $texte)
}

function Notifier($titre, $texte) {
  try {
    [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
    [Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
    $esc = { param($s) [Security.SecurityElement]::Escape($s) }
    $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
    $xml.LoadXml("<toast><visual><binding template='ToastGeneric'><text>$(& $esc $titre)</text><text>$(& $esc $texte)</text></binding></visual></toast>")
    $app = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($app).Show([Windows.UI.Notifications.ToastNotification]::new($xml))
  } catch { Ecrire-Journal "notification impossible : $($_.Exception.Message)" }
}

# 1. Un seul passage à la fois
$verrou = New-Object System.Threading.Mutex($false, 'Local\FORGEVER-correction')
if (-not $verrou.WaitOne(0)) { Ecrire-Journal 'un passage tourne déjà : arrêt'; exit 0 }
try {
  # 2. La sauvegarde a-t-elle changé depuis le dernier passage réussi ?
  if (-not (Test-Path -LiteralPath $Sauvegarde)) { Ecrire-Journal 'sauvegarde introuvable'; Notifier 'FORGEVER : échec' 'Sauvegarde FORGEVER.lua introuvable.'; exit 1 }
  $hash = (Get-FileHash -LiteralPath $Sauvegarde -Algorithm SHA256).Hash
  $avant = if (Test-Path $Empreinte) { (Get-Content $Empreinte -Raw).Trim() } else { '' }
  if ($hash -eq $avant) { Ecrire-Journal 'sauvegarde inchangée : rien à faire'; exit 0 }

  # 3. Le dépôt doit être sur main, sans changement en cours (sinon on n'y touche pas)
  Set-Location $Depot
  $branche = (git rev-parse --abbrev-ref HEAD).Trim()
  $enCours = git status --porcelain
  if ($branche -ne 'main' -or $enCours) {
    Ecrire-Journal "dépôt pas prêt (branche $branche, changements en cours : $([bool]$enCours)) : arrêt"
    Notifier 'FORGEVER : pas lancé' "Le dépôt n'est pas sur main ou a des changements en cours. Rien n'a été fait."
    exit 1
  }
  # (git écrit aussi ses messages normaux sur la sortie d'erreur : seul son code de retour compte)
  $ErrorActionPreference = 'Continue'
  git pull --quiet --ff-only origin main 2>&1 | Out-Null
  $codePull = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  if ($codePull -ne 0) { throw "git pull refusé (code $codePull)" }
  $claude = Trouver-Claude
  # (pas connecté : le dire clairement, au lieu d'un échec sans raison)
  $ErrorActionPreference = 'Continue'
  & $claude auth status 2>&1 | Out-Null
  $codeAuth = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  if ($codeAuth -ne 0) {
    Ecrire-Journal 'claude pas connecté : arrêt (à faire une fois : claude auth login)'
    Notifier 'FORGEVER : connexion à faire' 'La commande claude n''est pas connectée. Lance « claude auth login » une fois.'
    exit 1
  }
  # (la suite de tests dure plus de 4 minutes ; Claude coupe une commande au bout de 2 par défaut)
  $env:BASH_DEFAULT_TIMEOUT_MS = '600000'; $env:BASH_MAX_TIMEOUT_MS = '600000'
  foreach ($outil in 'lua', 'python') { if (-not (Get-Command $outil -ErrorAction SilentlyContinue)) { throw "$outil introuvable" } }

  # 4. Copie en lecture seule de la sauvegarde, puis Claude avec les règles
  if (Test-Path $Copie) { (Get-Item $Copie).IsReadOnly = $false }
  Copy-Item -LiteralPath $Sauvegarde -Destination $Copie -Force
  (Get-Item $Copie).IsReadOnly = $true
  $consigne = (Get-Content $Regles -Raw -Encoding UTF8) + "`n`nCopie de la sauvegarde à lire : $Copie`n"

  $autorises = @(
    # (lire et modifier : seulement dans le dépôt et le dossier « lecture », grâce au mode acceptEdits)
    'Bash(lua tools/errors/lire_rapports.lua:*)',
    'Bash(sh tools/test/run_all.sh)',
    'Bash(python -X utf8 tools/notes/notes.py lua)',
    'Bash(git status:*)', 'Bash(git diff:*)', 'Bash(git log:*)', 'Bash(git show:*)', 'Bash(git blame:*)',
    'Bash(git add:*)', 'Bash(git commit:*)',
    'Bash(git fetch origin main)', 'Bash(git rebase origin/main)',
    'Bash(git push origin HEAD:main)'
  ) -join ','
  $interdits = @(
    'Bash(git push --force:*)', 'Bash(git push -f:*)', 'Bash(git reset --hard:*)',
    'Edit(**/*.toc)', 'Edit(.github/**)', 'Edit(.claude/**)',
    'WebFetch', 'WebSearch'
  ) -join ','

  $nom = 'resume_{0:yyyy-MM-dd_HHmm}.txt' -f (Get-Date)
  $fichier = Join-Path $Resumes $nom
  # (consigne envoyée par l'entrée standard ; aucun connecteur : ni courrier, ni Notion, ni navigateur)
  $ErrorActionPreference = 'Continue'
  $sortie = $consigne | & $claude -p --permission-mode acceptEdits --strict-mcp-config --add-dir $Lecture --allowedTools $autorises --disallowedTools $interdits 2>&1 | ForEach-Object { "$_" }
  $code = $LASTEXITCODE
  $ErrorActionPreference = 'Stop'
  $sortie | Out-File -FilePath $fichier -Encoding UTF8

  $etat = ($sortie | Select-String -Pattern '^ETAT:\s*(\w+)' | Select-Object -Last 1)
  $etat = if ($etat) { $etat.Matches[0].Groups[1].Value } else { 'ECHEC' }
  if ($code -ne 0) { $etat = 'ECHEC' }
  Ecrire-Journal "passage terminé : $etat (résumé : $nom)"

  # 5. Empreinte gardée seulement si le passage a réussi ; notification s'il y a du nouveau ou un échec
  if ($etat -ne 'ECHEC') { Set-Content -Path $Empreinte -Value $hash -Encoding ASCII }
  $court = (($sortie | Where-Object { $_ -notmatch '^ETAT:' }) -join ' ')
  if ($court.Length -gt 180) { $court = $court.Substring(0, 180) + '…' }
  if ($etat -eq 'NOUVEAU') { Notifier 'FORGEVER : du nouveau' $court }
  elseif ($etat -eq 'ECHEC') { Notifier 'FORGEVER : échec' "Voir $fichier" }
} catch {
  Ecrire-Journal "erreur du script : $($_.Exception.Message)"
  Notifier 'FORGEVER : échec' $_.Exception.Message
  exit 1
} finally {
  $verrou.ReleaseMutex(); $verrou.Dispose()
}
