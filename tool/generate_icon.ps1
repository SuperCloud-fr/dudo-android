$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

# Icône Android : le perroquet paco de la marque (le même que l'icône iOS),
# dans l'anneau de laiton sur le fond de taverne. Génère les mipmaps
# classiques, le foreground des icônes adaptatives et le logo de splash.

$Root = Resolve-Path (Join-Path $PSScriptRoot "..")
$Res = Join-Path $Root "android\app\src\main\res"

$Ink = [System.Drawing.Color]::FromArgb(255, 8, 6, 4)
$Wood = [System.Drawing.Color]::FromArgb(255, 29, 19, 12)
$Brass = [System.Drawing.Color]::FromArgb(255, 210, 162, 84)
$BrassBright = [System.Drawing.Color]::FromArgb(255, 242, 206, 134)
$Ivory = [System.Drawing.Color]::FromArgb(255, 244, 232, 207)
$Pip = [System.Drawing.Color]::FromArgb(255, 36, 26, 18)

function Draw-Background($g, [float]$s) {
    $rect = New-Object System.Drawing.RectangleF(0, 0, $s, $s)
    $bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, $Wood, $Ink, 45.0)
    $g.FillRectangle($bg, $rect)
    $bg.Dispose()

    $glowRect = New-Object System.Drawing.RectangleF(($s * 0.12), (-$s * 0.18), ($s * 1.0), ($s * 1.0))
    $glow = New-Object System.Drawing.Drawing2D.GraphicsPath
    $glow.AddEllipse($glowRect)
    $brush = New-Object System.Drawing.Drawing2D.PathGradientBrush($glow)
    $brush.CenterColor = [System.Drawing.Color]::FromArgb(80, 255, 217, 138)
    $brush.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 255, 217, 138))
    $g.FillPath($brush, $glow)
    $brush.Dispose()
    $glow.Dispose()
}

function Draw-Ring($g, [float]$cx, [float]$cy, [float]$radius, [float]$width) {
    $rect = New-Object System.Drawing.RectangleF(($cx - $radius), ($cy - $radius), ($radius * 2), ($radius * 2))
    $outer = New-Object System.Drawing.Pen($Brass, $width)
    $g.DrawEllipse($outer, $rect)
    $outer.Dispose()

    $innerRect = New-Object System.Drawing.RectangleF(
        ($cx - $radius + $width * 1.9),
        ($cy - $radius + $width * 1.9),
        (($radius - $width * 1.9) * 2),
        (($radius - $width * 1.9) * 2))
    $inner = New-Object System.Drawing.Pen(
        [System.Drawing.Color]::FromArgb(130, $BrassBright.R, $BrassBright.G, $BrassBright.B),
        [Math]::Max(1.0, $width * 0.35))
    $g.DrawEllipse($inner, $innerRect)
    $inner.Dispose()
}

function Draw-Parrot($g, [float]$cx, [float]$cy, [float]$scale) {
    # Silhouette signature du brief : tête, bec crochu, queue bifide.
    $parrot = New-Object System.Drawing.Drawing2D.GraphicsPath
    $parrot.StartFigure()
    $parrot.AddBezier(1, -14, 4.2, -14, 6.8, -11.8, 7.2, -9.2)
    $parrot.AddLine(7.2, -9.2, 12, -6.8)
    $parrot.AddBezier(12, -6.8, 12.8, -5.6, 12.8, -5.6, 11.6, -4.8)
    $parrot.AddLine(11.6, -4.8, 7.4, -4.2)
    $parrot.AddBezier(7.4, -4.2, 8.6, -1, 8.6, -1, 8, 2)
    $parrot.AddBezier(8, 2, 7.4, 5.6, 4.8, 8.2, 1.4, 9.2)
    $parrot.AddLine(1.4, 9.2, -8.5, 16)
    $parrot.AddLine(-8.5, 16, -4, 8.6)
    $parrot.AddLine(-4, 8.6, -7, 14)
    $parrot.AddLine(-7, 14, -2.6, 7.4)
    $parrot.AddBezier(-2.6, 7.4, -4.4, 4.8, -4.9, 0.6, -4, -3.6)
    $parrot.AddBezier(-4, -3.6, -3, -9.4, -0.6, -14, 1, -14)
    $parrot.CloseFigure()

    $matrix = New-Object System.Drawing.Drawing2D.Matrix(
        [float]$scale, 0, 0, [float]$scale,
        [float]($cx - 1.75 * $scale),
        [float]($cy - 1.0 * $scale))
    $parrot.Transform($matrix)
    $matrix.Dispose()

    # Ombre portée.
    $shadowMatrix = New-Object System.Drawing.Drawing2D.Matrix
    $shadowMatrix.Translate([float]($scale * 0.45), [float]($scale * 0.65))
    $parrotShadow = $parrot.Clone()
    $parrotShadow.Transform($shadowMatrix)
    $shadowMatrix.Dispose()
    $shadowBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(95, 0, 0, 0))
    $g.FillPath($shadowBrush, $parrotShadow)
    $shadowBrush.Dispose()
    $parrotShadow.Dispose()

    # Ivoire légèrement ombré : volume gravé.
    $ivoryFill = New-Object System.Drawing.Drawing2D.PathGradientBrush($parrot)
    $ivoryFill.CenterColor = $Ivory
    $ivoryFill.SurroundColors = @([System.Drawing.Color]::FromArgb(255, 216, 196, 161))
    $g.FillPath($ivoryFill, $parrot)
    $ivoryFill.Dispose()

    # Œil sombre et éclat de bougie.
    $eyeX = $cx + (2.5 - 1.75) * $scale
    $eyeY = $cy + (-9.0 - 1.0) * $scale
    $eyeRadius = 1.9 * $scale
    $eyeBrush = New-Object System.Drawing.SolidBrush($Pip)
    $g.FillEllipse(
        $eyeBrush,
        [float]($eyeX - $eyeRadius),
        [float]($eyeY - $eyeRadius),
        [float]($eyeRadius * 2),
        [float]($eyeRadius * 2))
    $eyeBrush.Dispose()

    $glint = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(235, 255, 255, 255))
    $glintRadius = 0.55 * $scale
    $g.FillEllipse(
        $glint,
        [float]($eyeX - $glintRadius * 1.2),
        [float]($eyeY - $glintRadius * 1.4),
        [float]($glintRadius * 2),
        [float]($glintRadius * 2))
    $glint.Dispose()
    $parrot.Dispose()
}

function New-Icon([int]$size, [bool]$withBackground, [bool]$round) {
    $bmp = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality

    if ($round -and $withBackground) {
        $clip = New-Object System.Drawing.Drawing2D.GraphicsPath
        $clip.AddEllipse(0, 0, $size, $size)
        $g.SetClip($clip)
    }

    if ($withBackground) { Draw-Background $g $size }

    $center = $size / 2.0
    $ringRadius = if ($withBackground) { $size * 0.405 } else { $size * 0.315 }
    $ringWidth = $size * $(if ($withBackground) { 0.030 } else { 0.045 })
    Draw-Ring $g $center $center $ringRadius $ringWidth

    $parrotScale = if ($withBackground) { $size * 0.62 / 30.0 } else { $size * 0.48 / 30.0 }
    Draw-Parrot $g $center $center $parrotScale

    $g.Dispose()
    return $bmp
}

function Save-Png($bitmap, [string]$path) {
    $dir = Split-Path -Parent $path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
}

$densities = @{
    "mdpi" = 1.0
    "hdpi" = 1.5
    "xhdpi" = 2.0
    "xxhdpi" = 3.0
    "xxxhdpi" = 4.0
}

foreach ($density in $densities.Keys) {
    $scale = $densities[$density]
    $legacy = [int](48 * $scale)
    $foreground = [int](108 * $scale)

    $bmp = New-Icon $legacy $true $false
    Save-Png $bmp (Join-Path $Res "mipmap-$density\ic_launcher.png")
    $bmp.Dispose()

    $bmp = New-Icon $legacy $true $true
    Save-Png $bmp (Join-Path $Res "mipmap-$density\ic_launcher_round.png")
    $bmp.Dispose()

    $bmp = New-Icon $foreground $false $false
    Save-Png $bmp (Join-Path $Res "mipmap-$density\ic_launcher_foreground.png")
    $bmp.Dispose()
}

$splash = New-Icon 384 $false $false
Save-Png $splash (Join-Path $Res "drawable-xxxhdpi\splash_logo.png")
$splash.Dispose()

Write-Output "Icons generated under $Res"
