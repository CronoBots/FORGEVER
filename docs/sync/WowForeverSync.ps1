# WOWFOREVER — synchroniseur automatique (Windows) : DERNIÈRE VERSION, qui se retire d'elle-même
# Le site Forever Optimizer et son espace de guilde sont fermés : plus rien à envoyer. Les synchroniseurs déjà
# installés reçoivent cette version par leur mise à jour automatique (une fois par jour) ; au passage suivant, elle
# supprime la tâche planifiée et le dossier %LOCALAPPDATA%\WowForeverSync, puis prévient une seule fois.
# Rien n'est envoyé nulle part. L'addon en jeu n'est pas concerné.
param([switch]$Install, [switch]$Uninstall, [switch]$Now)

$ErrorActionPreference = 'SilentlyContinue'
# Lignes de réglage gardées pour que la mise à jour automatique des anciennes versions accepte ce fichier
$Slug = '__SLUG__'
$Code = '__CODE__'
$Dir  = Join-Path $env:LOCALAPPDATA 'WowForeverSync'
$Task = 'WowForeverSync'

# Plus de synchronisation : le site est fermé
function Invoke-Sync { return 'Le site Forever Optimizer est fermé : plus de synchronisation.' }

function Remove-Sync {
  $had = (Test-Path $Dir)
  schtasks.exe /Delete /TN $Task /F 2>$null | Out-Null
  Remove-Item -Path $Dir -Recurse -Force -ErrorAction SilentlyContinue
  return $had
}

$had = Remove-Sync
if ($had -or $Install -or $Uninstall) {
  try {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.MessageBox]::Show("Le site Forever Optimizer est fermé : la synchronisation automatique a été retirée de ce PC.`n`nL'addon en jeu fonctionne comme avant.", 'Forever Optimizer') | Out-Null
  } catch { }
}
