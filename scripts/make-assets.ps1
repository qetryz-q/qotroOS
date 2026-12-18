# Генерация графических ассетов q'otroOS:
# - Абстрактные тёмные геометрические обои 1920x1080 в стиле KDE Plasma Dark (без повторения логотипа)
# - Минималистичный splash.png 640x480 для загрузчика
# - Компактный светлый глиф Q (из Icon.png) только для кнопки «Пуск» и системной иконки
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$Root = $PSScriptRoot | Split-Path -Parent
$SrcIcon = Join-Path $Root 'Icon.png'
if (-not (Test-Path $SrcIcon)) { throw "Не найден $SrcIcon" }

$QotroShare = Join-Path $Root 'config\includes.chroot\usr\share\qotro'
$WallDir    = Join-Path $Root 'config\includes.chroot\usr\share\backgrounds\qotro'
$BootSys    = Join-Path $Root 'config\bootloaders-overrides\syslinux_common'
$BootGrub   = Join-Path $Root 'config\bootloaders-overrides\grub-pc'
New-Item -ItemType Directory -Force $QotroShare, $WallDir, $BootSys, $BootGrub | Out-Null

Copy-Item -Force $SrcIcon (Join-Path $QotroShare 'icon-dark.png')

# 1) Светлый чистый глиф для кнопки «Пуск»
$orig = New-Object System.Drawing.Bitmap($SrcIcon)
$light = New-Object System.Drawing.Bitmap($orig.Width, $orig.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
for ($y = 0; $y -lt $orig.Height; $y++) {
    for ($x = 0; $x -lt $orig.Width; $x++) {
        $p = $orig.GetPixel($x, $y)
        if ($p.A -gt 0) {
            $r = [int](235 - ($p.R * 215 / 255))
            $g = [int](242 - ($p.G * 215 / 255))
            $b = [int](250 - ($p.B * 210 / 255))
            $light.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $r, $g, $b))
        }
    }
}
$light.Save((Join-Path $QotroShare 'icon-light.png'), [System.Drawing.Imaging.ImageFormat]::Png)

function Save-Resized([System.Drawing.Bitmap]$src, [int]$size, [string]$dest) {
    $dst = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($dst)
    $g.SmoothingMode = 'HighQuality'
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.PixelOffsetMode = 'HighQuality'
    $g.DrawImage($src, 0, 0, $size, $size)
    $g.Dispose()
    New-Item -ItemType Directory -Force (Split-Path $dest -Parent) | Out-Null
    $dst.Save($dest, [System.Drawing.Imaging.ImageFormat]::Png)
    $dst.Dispose()
}

Save-Resized $light 28  (Join-Path $QotroShare 'icon-panel.png')
Save-Resized $light 128 (Join-Path $QotroShare 'icon-128.png')
Save-Resized $light 48  (Join-Path $Root 'config\includes.chroot\usr\share\icons\hicolor\48x48\apps\qotroos.png')
Save-Resized $light 128 (Join-Path $Root 'config\includes.chroot\usr\share\icons\hicolor\128x128\apps\qotroos.png')
Save-Resized $light 128 (Join-Path $Root 'config\includes.chroot\usr\share\icons\hicolor\128x128\apps\distributor-logo.png')

# 2) Абстрактные обои в стиле KDE Plasma Dark (многослойные геометрические грани и мягкий свет)
function Draw-AbstractWallpaper([int]$W, [int]$H, [bool]$BootText, [string]$OutPath) {
    $bmp = New-Object System.Drawing.Bitmap($W, $H, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.TextRenderingHint = 'AntiAliasGridFit'

    # Глубокий ночной градиент
    $rect = New-Object System.Drawing.Rectangle(0, 0, $W, $H)
    $bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
        $rect,
        [System.Drawing.Color]::FromArgb(255, 13, 17, 26),
        [System.Drawing.Color]::FromArgb(255, 22, 27, 42),
        135.0
    )
    $g.FillRectangle($bg, $rect)
    $bg.Dispose()

    # Мягкое рассеянное свечение (бирюза слева внизу + индиго справа вверху)
    function Draw-Glow([float]$cx, [float]$cy, [float]$r, [System.Drawing.Color]$col) {
        $p = New-Object System.Drawing.Drawing2D.GraphicsPath
        $p.AddEllipse($cx - $r, $cy - $r, $r * 2, $r * 2)
        $b = New-Object System.Drawing.Drawing2D.PathGradientBrush($p)
        $b.CenterColor = $col
        $b.SurroundColors = @([System.Drawing.Color]::FromArgb(0, $col.R, $col.G, $col.B))
        $g.FillPath($b, $p)
        $b.Dispose(); $p.Dispose()
    }

    Draw-Glow ($W * 0.28) ($H * 0.68) ($W * 0.45) ([System.Drawing.Color]::FromArgb(55, 32, 168, 224))
    Draw-Glow ($W * 0.78) ($H * 0.25) ($W * 0.42) ([System.Drawing.Color]::FromArgb(50, 108, 72, 214))
    Draw-Glow ($W * 0.55) ($H * 0.55) ($W * 0.30) ([System.Drawing.Color]::FromArgb(30, 24, 195, 185))

    # Многослойные угловатые грани (отсылка к эстетике прореза, но полностью абстрактно)
    function Fill-Poly([System.Drawing.PointF[]]$pts, [System.Drawing.Color]$c1, [System.Drawing.Color]$c2, [float]$angle) {
        $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush($rect, $c1, $c2, $angle)
        $g.FillPolygon($br, $pts)
        $br.Dispose()
    }

    $p1 = @(
        [System.Drawing.PointF]::new(0, $H * 0.55),
        [System.Drawing.PointF]::new($W * 0.46, $H * 0.14),
        [System.Drawing.PointF]::new($W * 0.68, $H * 0.48),
        [System.Drawing.PointF]::new($W * 0.30, $H),
        [System.Drawing.PointF]::new(0, $H)
    )
    Fill-Poly $p1 ([System.Drawing.Color]::FromArgb(75, 22, 34, 54)) ([System.Drawing.Color]::FromArgb(18, 45, 180, 230)) 35.0

    $p2 = @(
        [System.Drawing.PointF]::new($W * 0.36, $H),
        [System.Drawing.PointF]::new($W * 0.72, $H * 0.18),
        [System.Drawing.PointF]::new($W, $H * 0.42),
        [System.Drawing.PointF]::new($W, $H)
    )
    Fill-Poly $p2 ([System.Drawing.Color]::FromArgb(85, 18, 22, 38)) ([System.Drawing.Color]::FromArgb(38, 95, 70, 200)) 125.0

    $p3 = @(
        [System.Drawing.PointF]::new($W * 0.18, $H * 0.85),
        [System.Drawing.PointF]::new($W * 0.54, $H * 0.32),
        [System.Drawing.PointF]::new($W * 0.86, $H * 0.72),
        [System.Drawing.PointF]::new($W * 0.58, $H)
    )
    Fill-Poly $p3 ([System.Drawing.Color]::FromArgb(55, 38, 175, 225)) ([System.Drawing.Color]::FromArgb(10, 12, 18, 30)) 60.0

    # Тонкие световые рёбра граней
    $edge1 = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(45, 110, 220, 255), [math]::Max(1.0, $W / 1280.0))
    $g.DrawLine($edge1, [float]($W * 0.18), [float]($H * 0.85), [float]($W * 0.54), [float]($H * 0.32))
    $g.DrawLine($edge1, [float]($W * 0.54), [float]($H * 0.32), [float]($W * 0.86), [float]($H * 0.72))
    $edge1.Dispose()

    $edge2 = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(26, 200, 180, 255), [math]::Max(1.0, $W / 1600.0))
    $g.DrawLine($edge2, [float]($W * 0.36), [float]$H, [float]($W * 0.72), [float]($H * 0.18))
    $edge2.Dispose()

    if ($BootText) {
        $font = New-Object System.Drawing.Font('Segoe UI', 22, [System.Drawing.FontStyle]::Regular)
        $tb = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(215, 225, 238, 250))
        $g.DrawString("q'otroOS", $font, $tb, 36.0, 28.0)
        $font.Dispose(); $tb.Dispose()
    }

    $g.Dispose()
    $bmp.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
}

Draw-AbstractWallpaper 1920 1080 $false (Join-Path $WallDir 'qotro-wallpaper.png')
Draw-AbstractWallpaper 640  480  $true  (Join-Path $BootSys 'splash.png')
Copy-Item -Force (Join-Path $BootSys 'splash.png') (Join-Path $BootGrub 'splash.png')

$orig.Dispose()
$light.Dispose()
Write-Host "OK: обновлены абстрактные обои 1920x1080, splash.png и компактный глиф для панели"
