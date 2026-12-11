<#
Captures de la page CurseForge : toutes au même format, 1920 x 1080.
  powershell -ExecutionPolicy Bypass -Command "& .\tools\curseforge\shot.ps1 -In capture.png -Out 01-gear.png -Window 395,224,1800,1142 -Hide 'x,y,l,h;x,y,l,h'"
-Window : le cadre de l'addon dans la capture (gauche, haut, largeur, hauteur, en pixels). La capture est coupée en 16:9 autour de
  lui ; le jeu autour est flouté et assombri (discussion et autres addons illisibles), l'addon reste net.
-Hide : zones de l'addon rendues illisibles (noms des autres joueurs).
#>
param([Parameter(Mandatory)][string]$In, [Parameter(Mandatory)][string]$Out, [Parameter(Mandatory)][int[]]$Window, [string]$Hide = "",
  [int]$Margin = 56, [int]$Shade = 95, [int]$Round = 14, [int]$W = 1920, [int]$H = 1080)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$edge = New-Object System.Drawing.Imaging.ImageAttributes; $edge.SetWrapMode("TileFlipXY") # (bords pleins : rien ne transparaît)
# Copie une zone d'une image dans une zone d'une autre
function Copy-Zone($from, $zone, $to, $rect) {
  $g = [System.Drawing.Graphics]::FromImage($to)
  $g.CompositingMode = "SourceCopy"; $g.InterpolationMode = "HighQualityBicubic"; $g.PixelOffsetMode = "Half"
  $g.DrawImage($from, $rect, [single]$zone.X, [single]$zone.Y, [single]$zone.Width, [single]$zone.Height, [System.Drawing.GraphicsUnit]::Pixel, $edge)
  $g.Dispose()
}
function New-Rect($x, $y, $w, $h) { New-Object System.Drawing.Rectangle $x, $y, $w, $h }
# Floute une zone : réduite « by » fois (moyenne), puis agrandie
function Copy-Blurred($from, $zone, $to, $rect, $by) {
  $tiny = New-Object System.Drawing.Bitmap ([Math]::Max(2, [int]($zone.Width / $by))), ([Math]::Max(2, [int]($zone.Height / $by)))
  Copy-Zone $from $zone $tiny (New-Rect 0 0 $tiny.Width $tiny.Height)
  Copy-Zone $tiny (New-Rect 0 0 $tiny.Width $tiny.Height) $to $rect
  $tiny.Dispose()
}
$file = New-Object System.Drawing.Bitmap (Resolve-Path -LiteralPath $In).Path
$src = New-Object System.Drawing.Bitmap $file.Width, $file.Height
Copy-Zone $file (New-Rect 0 0 $file.Width $file.Height) $src (New-Rect 0 0 $file.Width $file.Height)
$file.Dispose()
$x, $y, $l, $t = $Window
foreach ($z in ($Hide -split ";" | Where-Object { $_ })) {
  $r = $z -split "," | ForEach-Object { [int]$_ }
  $zone = New-Rect $r[0] $r[1] $r[2] $r[3]
  Copy-Blurred $src $zone $src $zone 40
}
# Coupe 16:9 autour du cadre, sans sortir de la capture
$ch = $t + 2 * $Margin; $cw = $ch * $W / $H
if ($cw -lt $l + 2 * $Margin) { $cw = $l + 2 * $Margin; $ch = $cw * $H / $W }
$k = [Math]::Min(1, [Math]::Min($src.Width / $cw, $src.Height / $ch)); $cw = [int]($cw * $k); $ch = [int]($ch * $k)
$cx = [int][Math]::Min([Math]::Max(0, $x + $l / 2 - $cw / 2), $src.Width - $cw)
$cy = [int][Math]::Min([Math]::Max(0, $y + $t / 2 - $ch / 2), $src.Height - $ch)
$crop = New-Rect $cx $cy $cw $ch; $all = New-Rect 0 0 $W $H
$sharp = New-Object System.Drawing.Bitmap $W, $H; Copy-Zone $src $crop $sharp $all
$dst = New-Object System.Drawing.Bitmap $W, $H; Copy-Blurred $src $crop $dst $all 46
$s = $W / $cw
$wx = ($x - $cx) * $s; $wy = ($y - $cy) * $s; $ww = $l * $s; $wh = $t * $s; $d = 2 * $Round
$frame = New-Object System.Drawing.Drawing2D.GraphicsPath
$frame.AddArc($wx, $wy, $d, $d, 180, 90); $frame.AddArc($wx + $ww - $d, $wy, $d, $d, 270, 90)
$frame.AddArc($wx + $ww - $d, $wy + $wh - $d, $d, $d, 0, 90); $frame.AddArc($wx, $wy + $wh - $d, $d, $d, 90, 90); $frame.CloseFigure()
$g = [System.Drawing.Graphics]::FromImage($dst); $g.SmoothingMode = "AntiAlias"
$b = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb($Shade, 6, 8, 12)); $g.FillRectangle($b, $all); $b.Dispose()
for ($i = 22; $i -ge 1; $i--) { # ombre douce
  $p = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(9, 0, 0, 0)), ($i * 2); $p.LineJoin = "Round"; $g.DrawPath($p, $frame); $p.Dispose()
}
$b = New-Object System.Drawing.TextureBrush $sharp; $g.FillPath($b, $frame); $b.Dispose(); $g.Dispose()
$path = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine((Get-Location).Path, $Out))
$dst.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
$dst.Dispose(); $sharp.Dispose(); $src.Dispose()
"$path (échelle $([Math]::Round($s, 2)))"
