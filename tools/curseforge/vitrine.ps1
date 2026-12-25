<#
Images « vitrine » de la galerie CurseForge, 1920 x 1080 : un titre et une phrase en haut, la fenêtre de l'addon nette
dessous, le jeu autour flouté et assombri. À partir d'une vraie capture du jeu (jamais un dessin).
  powershell -ExecutionPolicy Bypass -Command "& .\tools\curseforge\vitrine.ps1 -In capture.jpg -Out 01.png -Window 378,217,1762,1074 -Title 'Know your next upgrade' -Sub 'Chaque emplacement…' -Hide 'x,y,l,h'"
-Window : le cadre de l'addon dans la capture (gauche, haut, largeur, hauteur). -Hide : zones rendues illisibles (noms de joueurs).
#>
param([Parameter(Mandatory)][string]$In, [Parameter(Mandatory)][string]$Out, [Parameter(Mandatory)][int[]]$Window,
  [Parameter(Mandatory)][string]$Title, [string]$Sub = "", [string]$Hide = "", [int]$W = 1920, [int]$H = 1080)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$edge = New-Object System.Drawing.Imaging.ImageAttributes; $edge.SetWrapMode("TileFlipXY")
function New-Rect($x, $y, $w, $h) { New-Object System.Drawing.Rectangle ([int]$x), ([int]$y), ([int]$w), ([int]$h) }
function Copy-Zone($from, $zone, $to, $rect) {
  $g = [System.Drawing.Graphics]::FromImage($to)
  $g.CompositingMode = "SourceCopy"; $g.InterpolationMode = "HighQualityBicubic"; $g.PixelOffsetMode = "Half"
  $g.DrawImage($from, $rect, [single]$zone.X, [single]$zone.Y, [single]$zone.Width, [single]$zone.Height, [System.Drawing.GraphicsUnit]::Pixel, $edge)
  $g.Dispose()
}
function Copy-Blurred($from, $zone, $to, $rect, $by) {
  $tiny = New-Object System.Drawing.Bitmap ([Math]::Max(2, [int]($zone.Width / $by))), ([Math]::Max(2, [int]($zone.Height / $by)))
  Copy-Zone $from $zone $tiny (New-Rect 0 0 $tiny.Width $tiny.Height)
  Copy-Zone $tiny (New-Rect 0 0 $tiny.Width $tiny.Height) $to $rect
  $tiny.Dispose()
}
$file = New-Object System.Drawing.Bitmap (Resolve-Path -LiteralPath $In).Path
$src = New-Object System.Drawing.Bitmap $file.Width, $file.Height
Copy-Zone $file (New-Rect 0 0 $file.Width $file.Height) $src (New-Rect 0 0 $file.Width $file.Height); $file.Dispose()
foreach ($z in ($Hide -split ";" | Where-Object { $_ })) {
  $r = $z -split "," | ForEach-Object { [int]$_ }
  $zone = New-Rect $r[0] $r[1] $r[2] $r[3]; Copy-Blurred $src $zone $src $zone 40
}
$x, $y, $l, $t = $Window
$all = New-Rect 0 0 $W $H
# Fond : la capture entière, floutée, assombrie, plus sombre encore en haut (sous le titre)
$dst = New-Object System.Drawing.Bitmap $W, $H
$bh = [int]($src.Width * $H / $W); $by = [int][Math]::Max(0, ($src.Height - $bh) / 2)
Copy-Blurred $src (New-Rect 0 $by $src.Width ([Math]::Min($bh, $src.Height))) $dst $all 60
$g = [System.Drawing.Graphics]::FromImage($dst); $g.SmoothingMode = "AntiAlias"; $g.TextRenderingHint = "AntiAliasGridFit"
$b = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(150, 5, 9, 20)); $g.FillRectangle($b, $all); $b.Dispose()
$top = if ($Sub) { 196 } else { 150 }
$grad = New-Object System.Drawing.Drawing2D.LinearGradientBrush (New-Rect 0 0 $W ($top + 60)), ([System.Drawing.Color]::FromArgb(215, 4, 8, 20)), ([System.Drawing.Color]::FromArgb(0, 4, 8, 20)), 90
$g.FillRectangle($grad, 0, 0, $W, $top + 59); $grad.Dispose()
# Titre et phrase, centrés
$fmt = New-Object System.Drawing.StringFormat; $fmt.Alignment = "Center"; $fmt.LineAlignment = "Center"
$f1 = New-Object System.Drawing.Font "Segoe UI Semibold", 46, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
$f2 = New-Object System.Drawing.Font "Segoe UI", 25, ([System.Drawing.FontStyle]::Regular), ([System.Drawing.GraphicsUnit]::Pixel)
$white = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 245, 247, 252))
$soft = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 150, 190, 245))
$g.DrawString($Title, $f1, $white, (New-Object System.Drawing.RectangleF 0, 38, $W, 64), $fmt)
if ($Sub) { $g.DrawString($Sub, $f2, $soft, (New-Object System.Drawing.RectangleF 0, 108, $W, 40), $fmt) }
$gold = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 255, 209, 0))
$g.FillRectangle($gold, [int]($W / 2 - 36), ($top - 34), 72, 3); $gold.Dispose()
# Fenêtre de l'addon : nette, la plus grande possible sous le titre
$maxW = $W - 2 * 110; $maxH = $H - $top - 44
$s = [Math]::Min($maxW / $l, $maxH / $t); $ww = [int]($l * $s); $wh = [int]($t * $s)
$wx = [int](($W - $ww) / 2); $wy = $top + [int](($maxH - $wh) / 2)
$sharp = New-Object System.Drawing.Bitmap $W, $H
Copy-Zone $src (New-Rect $x $y $l $t) $sharp (New-Rect $wx $wy $ww $wh)
$d = 28
$frame = New-Object System.Drawing.Drawing2D.GraphicsPath
$frame.AddArc($wx, $wy, $d, $d, 180, 90); $frame.AddArc($wx + $ww - $d, $wy, $d, $d, 270, 90)
$frame.AddArc($wx + $ww - $d, $wy + $wh - $d, $d, $d, 0, 90); $frame.AddArc($wx, $wy + $wh - $d, $d, $d, 90, 90); $frame.CloseFigure()
for ($i = 26; $i -ge 1; $i--) { $p = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(9, 0, 0, 0)), ($i * 2); $p.LineJoin = "Round"; $g.DrawPath($p, $frame); $p.Dispose() }
$tb = New-Object System.Drawing.TextureBrush $sharp; $g.FillPath($tb, $frame); $tb.Dispose()
$p = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(120, 92, 150, 230)), 1.5; $g.DrawPath($p, $frame); $p.Dispose()
$g.Dispose()
$path = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine((Get-Location).Path, $Out))
$dst.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
$dst.Dispose(); $sharp.Dispose(); $src.Dispose()
"$path (échelle $([Math]::Round($s, 2)))"
