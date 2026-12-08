# Omny Forever logo: red candle, candlelight, single-colour (ice blue) infinity. GDI+ generator.
# Usage: powershell -ExecutionPolicy Bypass -File logo-blue.ps1
param([string]$OutDir = $PSScriptRoot)
Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'

$BG = '#15171C'
$PAL = @{ blue = '#8CD3F5'; orange = '#FF8A2A'; yellow = '#FFD24A'; green = '#5FD38D'; pink = '#FF66CC'; violet = '#B98CF5' }

function Col([string]$hex, [int]$a = 255) {
    [System.Drawing.Color]::FromArgb($a, [Convert]::ToInt32($hex.Substring(1, 2), 16), [Convert]::ToInt32($hex.Substring(3, 2), 16), [Convert]::ToInt32($hex.Substring(5, 2), 16))
}
function PF([double]$x, [double]$y) { New-Object System.Drawing.PointF([single]$x, [single]$y) }

function New-Canvas([int]$px) {
    $bmp = New-Object System.Drawing.Bitmap($px, $px, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = 'AntiAlias'; $g.PixelOffsetMode = 'HighQuality'; $g.CompositingQuality = 'HighQuality'
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.ScaleTransform($px / 1000.0, $px / 1000.0)   # design space is 1000 x 1000
    @{ Bmp = $bmp; G = $g }
}
function Save-Scaled($bmp, [int]$size, [string]$path) {
    $src = $bmp
    # halve repeatedly (clean box-like filtering), then one final bicubic step
    while ($src.Width -ge $size * 2) {
        $h = New-Object System.Drawing.Bitmap([int]($src.Width / 2), [int]($src.Width / 2), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $hg = [System.Drawing.Graphics]::FromImage($h)
        $hg.InterpolationMode = 'HighQualityBilinear'; $hg.PixelOffsetMode = 'HighQuality'; $hg.CompositingMode = 'SourceCopy'
        $ia = New-Object System.Drawing.Imaging.ImageAttributes; $ia.SetWrapMode('TileFlipXY')
        $hg.DrawImage($src, (New-Object System.Drawing.Rectangle(0, 0, $h.Width, $h.Height)), 0, 0, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
        $hg.Dispose(); if ($src -ne $bmp) { $src.Dispose() }; $src = $h
    }
    $out = New-Object System.Drawing.Bitmap($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $og = [System.Drawing.Graphics]::FromImage($out)
    $og.InterpolationMode = 'HighQualityBicubic'; $og.PixelOffsetMode = 'HighQuality'; $og.CompositingMode = 'SourceCopy'
    $ia = New-Object System.Drawing.Imaging.ImageAttributes; $ia.SetWrapMode('TileFlipXY')
    $og.DrawImage($src, (New-Object System.Drawing.Rectangle(0, 0, $size, $size)), 0, 0, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
    $og.Dispose(); if ($src -ne $bmp) { $src.Dispose() }
    $out.Save($path, [System.Drawing.Imaging.ImageFormat]::Png); $out.Dispose()
}

# ---------- curves ----------
function New-Curve($xs, $ys) {
    $n = $xs.Count; $s = New-Object double[] $n
    for ($i = 1; $i -lt $n; $i++) { $dx = $xs[$i] - $xs[$i - 1]; $dy = $ys[$i] - $ys[$i - 1]; $s[$i] = $s[$i - 1] + [math]::Sqrt($dx * $dx + $dy * $dy) }
    @{ X = $xs; Y = $ys; S = $s; Total = $s[$n - 1]; N = $n }
}
# Infinity from two circles joined by their crossing tangents (even, classic shape).
# Starts at the crossing, heads up-right, runs the right loop, crosses to upper-left, runs the left loop.
function Get-InfCircles([double]$cx, [double]$cy, [double]$d, [double]$r) {
    $xs = New-Object 'System.Collections.Generic.List[double]'; $ys = New-Object 'System.Collections.Generic.List[double]'
    $L = [math]::Sqrt($d * $d - $r * $r); $tx = $L * $L / $d; $ty = $L * $r / $d
    $a0 = [math]::Atan2(-$ty, $tx - $d); $sweep = -2 * $a0; $b0 = - [math]::PI - $a0
    $n = 100; for ($i = 0; $i -lt $n; $i++) { $f = $i / $n; $xs.Add($cx + $tx * $f); $ys.Add($cy - $ty * $f) }
    $n = 360; for ($i = 0; $i -lt $n; $i++) { $a = $a0 + $sweep * $i / $n; $xs.Add($cx + $d + $r * [math]::Cos($a)); $ys.Add($cy + $r * [math]::Sin($a)) }
    $n = 200; for ($i = 0; $i -lt $n; $i++) { $f = $i / $n; $xs.Add($cx + $tx - 2 * $tx * $f); $ys.Add($cy + $ty - 2 * $ty * $f) }
    $n = 360; for ($i = 0; $i -lt $n; $i++) { $a = $b0 - $sweep * $i / $n; $xs.Add($cx - $d + $r * [math]::Cos($a)); $ys.Add($cy + $r * [math]::Sin($a)) }
    $n = 100; for ($i = 0; $i -le $n; $i++) { $f = $i / $n; $xs.Add($cx - $tx + $tx * $f); $ys.Add($cy + $ty - $ty * $f) }
    New-Curve $xs $ys
}
# Lemniscate (Gerono): smooth ribbon-like loops. Starts at the crossing heading up-left.
function Get-InfLemniscate([double]$cx, [double]$cy, [double]$a, [double]$b) {
    $xs = New-Object 'System.Collections.Generic.List[double]'; $ys = New-Object 'System.Collections.Generic.List[double]'
    $n = 1400
    for ($i = 0; $i -le $n; $i++) { $t = [math]::PI / 2 + 2 * [math]::PI * $i / $n; $xs.Add($cx + $a * [math]::Cos($t)); $ys.Add($cy + $b * [math]::Sin(2 * $t)) }
    New-Curve $xs $ys
}
function Get-PointAt($c, [double]$s) {
    $lo = 0; $hi = $c.N - 1
    while ($hi - $lo -gt 1) { $m = [int](($lo + $hi) / 2); if ($c.S[$m] -le $s) { $lo = $m } else { $hi = $m } }
    $seg = $c.S[$hi] - $c.S[$lo]; $f = 0; if ($seg -gt 0) { $f = ($s - $c.S[$lo]) / $seg }
    , @(($c.X[$lo] + ($c.X[$hi] - $c.X[$lo]) * $f), ($c.Y[$lo] + ($c.Y[$hi] - $c.Y[$lo]) * $f))
}
# Points of the curve between arc lengths s0..s1 (may wrap around the closed curve).
function Get-Sub($c, [double]$s0, [double]$s1) {
    $out = New-Object 'System.Collections.Generic.List[System.Drawing.PointF]'
    $T = $c.Total
    while ($s0 -lt 0) { $s0 += $T; $s1 += $T }
    while ($s0 -ge $T) { $s0 -= $T; $s1 -= $T }
    $ranges = New-Object System.Collections.ArrayList
    if ($s1 -le $T) { [void]$ranges.Add(@($s0, $s1)) } else { [void]$ranges.Add(@($s0, $T)); [void]$ranges.Add(@(0.0, ($s1 - $T))) }
    foreach ($r in $ranges) {
        $p = Get-PointAt $c $r[0]; $out.Add((PF $p[0] $p[1]))
        for ($i = 0; $i -lt $c.N; $i++) { if ($c.S[$i] -gt $r[0] + 0.5 -and $c.S[$i] -lt $r[1] - 0.5) { $out.Add((PF $c.X[$i] $c.Y[$i])) } }
        $p = Get-PointAt $c $r[1]; $out.Add((PF $p[0] $p[1]))
    }
    , $out.ToArray()
}
function New-PolyPath($pts) { $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $p.AddLines([System.Drawing.PointF[]]$pts); , $p }
function New-Pen($color, [double]$w, [bool]$round = $false) {
    $pen = New-Object System.Drawing.Pen($color, [single]$w); $pen.LineJoin = 'Round'
    if ($round) { $pen.StartCap = 'Round'; $pen.EndCap = 'Round' }
    , $pen
}
function Stroke($g, $c, [double]$s0, [double]$s1, $color, [double]$w, [bool]$round = $false) {
    $path = New-PolyPath (Get-Sub $c $s0 $s1); $pen = New-Pen $color $w $round
    $g.DrawPath($pen, $path); $pen.Dispose(); $path.Dispose()
}
function Mix($c1, $c2, [double]$t) {
    [System.Drawing.Color]::FromArgb(255, [int]($c1.R + ($c2.R - $c1.R) * $t), [int]($c1.G + ($c2.G - $c1.G) * $t), [int]($c1.B + ($c2.B - $c1.B) * $t))
}
# Smooth colour sweep along the closed curve; $stops sit at the middle of each sixth.
function Get-SweepColor($stops, [double]$u) {
    $n = $stops.Count; $v = ($u - [math]::Floor($u)) * $n - 0.5; if ($v -lt 0) { $v += $n }
    $i = [int][math]::Floor($v); $f = $v - $i
    $f = [math]::Min(1, [math]::Max(0, ($f - 0.18) / 0.64)); $f = $f * $f * (3 - 2 * $f)
    Mix $stops[$i % $n] $stops[($i + 1) % $n] $f
}
function GradBand($g, $c, [double]$s0, [double]$s1, [double]$w, $stops) {
    $ds = 3.0
    for ($s = $s0; $s -lt $s1; $s += $ds) {
        $e = [math]::Min($s1, $s + 2 * $ds)
        Stroke $g $c $s $e (Get-SweepColor $stops (($s + $ds / 2) / $c.Total)) $w
    }
}
# Paints $shadowPath with $pen, clipped to $clipPath, shifted by dx/dy (cast shadow for over/under depth).
function Add-Shadow($g, $clipPath, $shadowPath, $pen, [double]$dx, [double]$dy, $excludePath = $null) {
    $st = $g.Save(); $g.SetClip($clipPath, [System.Drawing.Drawing2D.CombineMode]::Intersect)
    if ($excludePath) { $g.SetClip($excludePath, [System.Drawing.Drawing2D.CombineMode]::Exclude) }
    $g.TranslateTransform([single]$dx, [single]$dy); $g.DrawPath($pen, $shadowPath); $g.Restore($st)
}
function Get-StrokeOutline($c, [double]$s0, [double]$s1, [double]$w) {
    $p = New-PolyPath (Get-Sub $c $s0 $s1); $pen = New-Pen ([System.Drawing.Color]::Black) $w; $p.Widen($pen); $pen.Dispose(); , $p
}

# ---------- candle ----------
function Get-CandleBody([double]$cx, [double]$top, [double]$bottom, [double]$hw, [double]$ry) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $p.AddArc([single]($cx - $hw), [single]($top - $ry), [single](2 * $hw), [single](2 * $ry), 180, 180)
    $p.AddArc([single]($cx - $hw), [single]($bottom - 2 * $ry), [single](2 * $hw), [single](2 * $ry), 0, 180)
    $p.CloseFigure(); , $p
}
# $drips: array of @(x0 relative to cx, width, length)
function Get-CandleCap([double]$cx, [double]$top, [double]$hw, [double]$ry, [double]$o, $drips) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath([System.Drawing.Drawing2D.FillMode]::Winding)
    $p.AddEllipse([single]($cx - $hw - $o), [single]($top - $ry), [single](2 * ($hw + $o)), [single](2 * $ry))
    foreach ($d in $drips) {
        $x0 = $cx + $d[0]; $w = $d[1]; $len = $d[2]
        $p.AddRectangle((New-Object System.Drawing.RectangleF([single]$x0, [single]$top, [single]$w, [single]($len - $w / 2))))
        $p.AddEllipse([single]$x0, [single]($top + $len - $w), [single]$w, [single]$w)
    }
    , $p
}
function Get-CandleSilhouette([double]$cx, [double]$top, [double]$bottom, [double]$hw, [double]$ry, [double]$o, $drips) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath([System.Drawing.Drawing2D.FillMode]::Winding)
    $b = Get-CandleBody $cx $top $bottom $hw $ry; $c = Get-CandleCap $cx $top $hw $ry $o $drips
    $p.AddPath($b, $false); $p.AddPath($c, $false); $b.Dispose(); $c.Dispose(); , $p
}
function Draw-Candle($g, [double]$cx, [double]$top, [double]$bottom, [double]$hw, [double]$ry, [double]$o, $drips, [double]$halo, $haloColor) {
    $body = Get-CandleBody $cx $top $bottom $hw $ry
    $cap = Get-CandleCap $cx $top $hw $ry $o $drips
    $sil = Get-CandleSilhouette $cx $top $bottom $hw $ry $o $drips
    if ($halo -gt 0) { $pen = New-Pen $haloColor (2 * $halo); $g.DrawPath($pen, $sil); $pen.Dispose() }
    $b = New-Object System.Drawing.SolidBrush((Col '#D9352F')); $g.FillPath($b, $body); $b.Dispose()
    # body shading (clipped)
    $st = $g.Save(); $g.SetClip($body, [System.Drawing.Drawing2D.CombineMode]::Intersect)
    $b = New-Object System.Drawing.SolidBrush((Col '#B3252B'))
    $g.FillRectangle($b, [single]($cx + $hw * 0.42), [single]($top - $ry), [single]$hw, [single]($bottom - $top + 2 * $ry)); $b.Dispose()
    $pen = New-Pen (Col '#FF8576' 150) ($hw * 0.13) $true
    $g.DrawLine($pen, [single]($cx - $hw * 0.62), [single]($top + ($bottom - $top) * 0.42), [single]($cx - $hw * 0.62), [single]($bottom - 2.4 * $ry)); $pen.Dispose()
    # shadow under the wax cap
    $b = New-Object System.Drawing.SolidBrush((Col '#96192A')); $g.TranslateTransform(0, [single]($hw * 0.11)); $g.FillPath($b, $cap); $b.Dispose()
    $g.Restore($st)
    $b = New-Object System.Drawing.SolidBrush((Col '#F4594B')); $g.FillPath($b, $cap); $b.Dispose()
    # molten pool on top
    $b = New-Object System.Drawing.SolidBrush((Col '#C22A2C'))
    $g.FillEllipse($b, [single]($cx - $hw * 0.74), [single]($top - $ry * 0.60), [single](2 * $hw * 0.74), [single](2 * $ry * 0.60)); $b.Dispose()
    # small gloss on the cap
    $pen = New-Pen (Col '#FFB0A2' 200) ($hw * 0.10) $true
    foreach ($d in $drips) { if ($d[2] -gt $hw * 0.9 -and $d[1] -gt $hw * 0.3) { $x = $cx + $d[0] + $d[1] * 0.36; $g.DrawLine($pen, [single]$x, [single]($top + $d[2] * 0.42), [single]$x, [single]($top + $d[2] - $d[1] * 0.62)) } }
    $pen.Dispose()
    $body.Dispose(); $cap.Dispose(); , $sil
}
function Get-FlamePath([double]$cx, [double]$by, [double]$w, [double]$h, [double]$lean) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath
    $T = PF ($cx + $lean) ($by - $h); $R = PF ($cx + 0.5 * $w) ($by - 0.30 * $h); $B = PF $cx $by; $Lp = PF ($cx - 0.5 * $w) ($by - 0.30 * $h)
    $p.AddBezier($T, (PF ($cx + $lean + 0.04 * $w) ($by - 0.78 * $h)), (PF ($cx + 0.5 * $w) ($by - 0.56 * $h)), $R)
    $p.AddBezier($R, (PF ($cx + 0.5 * $w) ($by - 0.12 * $h)), (PF ($cx + 0.27 * $w) $by), $B)
    $p.AddBezier($B, (PF ($cx - 0.27 * $w) $by), (PF ($cx - 0.5 * $w) ($by - 0.12 * $h)), $Lp)
    $p.AddBezier($Lp, (PF ($cx - 0.5 * $w) ($by - 0.50 * $h)), (PF ($cx + $lean - 0.16 * $w) ($by - 0.70 * $h)), $T)
    $p.CloseFigure(); , $p
}
function Draw-Flame($g, [double]$cx, [double]$top, [double]$w, [double]$h, [double]$lean, [double]$halo, $haloColor, [bool]$blueCore = $true) {
    $by = $top - $h * 0.07
    # wick
    $pen = New-Pen (Col '#2B1B1B') ($w * 0.075) $true
    $g.DrawLine($pen, [single]$cx, [single]($top - 1), [single]($cx + $w * 0.02), [single]($by - $h * 0.10)); $pen.Dispose()
    $layers = @(@(1.0, '#FF6B1E', 0.0), @(0.70, '#FFAE2E', 0.035), @(0.43, '#FFE98A', 0.07))
    $first = $true
    foreach ($l in $layers) {
        $p = Get-FlamePath ($cx + $lean * (1 - $l[0]) * 0.25) ($by - $h * $l[2]) ($w * $l[0]) ($h * $l[0]) ($lean * $l[0])
        if ($first -and $halo -gt 0) { $pen = New-Pen $haloColor (2 * $halo); $g.DrawPath($pen, $p); $pen.Dispose() }
        $first = $false
        $b = New-Object System.Drawing.SolidBrush((Col $l[1])); $g.FillPath($b, $p); $b.Dispose(); $p.Dispose()
    }
    if ($blueCore) {
        $p = Get-FlamePath $cx ($by - $h * 0.085) ($w * 0.20) ($h * 0.24) ($lean * 0.2)
        $b = New-Object System.Drawing.SolidBrush((Col '#9FDCFA')); $g.FillPath($b, $p); $b.Dispose(); $p.Dispose()
    }
    # wick tip inside the flame
    $pen = New-Pen (Col '#2B1B1B') ($w * 0.06) $true
    $g.DrawLine($pen, [single]($cx + $w * 0.01), [single]($by - $h * 0.02), [single]($cx + $w * 0.02), [single]($by - $h * 0.12)); $pen.Dispose()
}
function Draw-Glow($g, [double]$cx, [double]$cy, [double]$r, [int]$alpha) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $p.AddEllipse([single]($cx - $r), [single]($cy - $r), [single](2 * $r), [single](2 * $r))
    $b = New-Object System.Drawing.Drawing2D.PathGradientBrush($p)
    $b.CenterColor = [System.Drawing.Color]::FromArgb($alpha, 255, 176, 72)
    $b.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 255, 150, 50))
    $n = 17; $bl = New-Object System.Drawing.Drawing2D.Blend($n); $pos = New-Object single[] $n; $fac = New-Object single[] $n
    for ($i = 0; $i -lt $n; $i++) { $t = $i / ($n - 1); $pos[$i] = $t; $fac[$i] = $t * $t * $t * (0.35 + 0.65 * $t) }
    $bl.Positions = $pos; $bl.Factors = $fac; $b.Blend = $bl
    $g.FillPath($b, $p); $b.Dispose(); $p.Dispose()
}
function Get-RoundRect([double]$x, [double]$y, [double]$w, [double]$h, [double]$r) {
    $p = New-Object System.Drawing.Drawing2D.GraphicsPath; $d = 2 * $r
    $p.AddArc([single]$x, [single]$y, [single]$d, [single]$d, 180, 90); $p.AddArc([single]($x + $w - $d), [single]$y, [single]$d, [single]$d, 270, 90)
    $p.AddArc([single]($x + $w - $d), [single]($y + $h - $d), [single]$d, [single]$d, 0, 90); $p.AddArc([single]$x, [single]($y + $h - $d), [single]$d, [single]$d, 90, 90)
    $p.CloseFigure(); , $p
}
function Draw-Background($g, [string]$kind) {
    if ($kind -eq 'full') {
        $b = New-Object System.Drawing.SolidBrush((Col $BG)); $g.FillRectangle($b, -5, -5, 1010, 1010); $b.Dispose()
    }
    else {
        $p = Get-RoundRect 0 0 1000 1000 205
        $lb = New-Object System.Drawing.Drawing2D.LinearGradientBrush((PF 0 0), (PF 0 1000), (Col '#20242D'), (Col '#111317'))
        $g.FillPath($lb, $p); $lb.Dispose(); $p.Dispose()
        $p = Get-RoundRect 7 7 986 986 198
        $pen = New-Pen (Col '#FFFFFF' 22) 6; $g.DrawPath($pen, $p); $pen.Dispose(); $p.Dispose()
    }
}

# ---------- blue variants ----------
# Band lit by the candle: ice blue that gets lighter the closer it is to the flame.
function LitBand($g, $c, [double]$s0, [double]$s1, [double]$w, [double]$fx, [double]$fy, [double]$reach, $near, $far) {
    $ds = 4.0; $tot = $c.Total
    for ($s = $s0; $s -lt $s1; $s += $ds) {
        $e = [math]::Min($s1, $s + 2 * $ds)
        $m = $s + $ds / 2; while ($m -lt 0) { $m += $tot }; while ($m -ge $tot) { $m -= $tot }
        $p = Get-PointAt $c $m
        $d = [math]::Sqrt(($p[0] - $fx) * ($p[0] - $fx) + ($p[1] - $fy) * ($p[1] - $fy))
        $k = [math]::Max(0, [math]::Min(1, 1 - $d / $reach)); $k = $k * $k
        Stroke $g $c $s $e (Mix $far $near $k) $w
    }
}
function Band($g, $c, [double]$s0, [double]$s1, $o, [double]$fx, [double]$fy) {
    if ($o.Lit) { LitBand $g $c $s0 $s1 $o.W $fx $fy $o.Reach (Col $o.Near) (Col $o.Far) }
    else { Stroke $g $c $s0 $s1 (Col $o.Blue) $o.W }
}
function Render-Blue([int]$px, $o) {
    $cv = New-Canvas $px; $g = $cv.G
    Draw-Background $g $o.Bg
    $cx = 500; $cy = $o.Cy; $W = $o.W; $L = $o.L
    if ($o.Shape -eq 'lem') { $c = Get-InfLemniscate $cx $cy $o.A $o.B } else { $c = Get-InfCircles $cx $cy $o.D $o.R }
    $T = $c.Total
    $top = $o.Top; $bottom = $o.Bottom; $hw = $o.Hw; $ry = $hw * 0.26; $ov = $o.Over; $drips = $o.Drips
    $gapCol = Col $o.Gap; $fx = $cx; $fy = $top - 110
    Draw-Glow $g $cx ($top - 95) $o.GlowR $o.GlowA
    # everything except the front diagonal
    Band $g $c ($L - 8) ($T - $L + 8) $o $fx $fy
    $sil = Get-CandleSilhouette $cx $top $bottom $hw $ry $ov $drips
    $back = Get-StrokeOutline $c (0.4 * $T) (0.6 * $T) $W
    $pen = New-Pen (Col '#06202F' 90) 46; Add-Shadow $g $back $sil $pen 0 0; $pen.Dispose(); $back.Dispose()
    $sil2 = Draw-Candle $g $cx $top $bottom $hw $ry $ov $drips 13 $gapCol
    Draw-Flame $g $cx ($top - $ry * 0.2) $o.Fw $o.Fh 10 0 $gapCol
    Draw-Glow $g $cx ($top - 120) ($o.Fh * 0.95) 60
    # front diagonal: soft shadow on the candle, a gap where it crosses the back strand, then the band
    $fp = New-PolyPath (Get-Sub $c ($T - $L) ($T + $L))
    $pen = New-Pen (Col '#000000' 85) ($W + 6); Add-Shadow $g $sil $fp $pen 0 20; $pen.Dispose()
    $back = Get-StrokeOutline $c (0.4 * $T) (0.6 * $T) $W
    $pen = New-Pen $gapCol ($W + 26); Add-Shadow $g $back $fp $pen 0 0 $sil; $pen.Dispose(); $fp.Dispose(); $back.Dispose()
    Band $g $c ($T - $L - 8) ($T + $L + 8) $o $fx $fy
    $sil.Dispose(); $sil2.Dispose(); $g.Dispose(); , $cv.Bmp
}

$dripsFull = @(@(-87, 31, 64), @(-56, 36, 128), @(-20, 30, 52), @(10, 40, 92), @(50, 37, 60))
$dripsSlim = @(@(-62, 30, 118), @(-32, 24, 52))
$dripsBold = @(@(-108, 40, 76), @(-68, 44, 150), @(-24, 38, 62), @(14, 48, 104), @(62, 46, 70))
$variants = [ordered]@{
    # a: flat ice blue, classic shape, full-bleed
    a = @{ Shape = 'circles'; D = 246; R = 150; W = 82; L = 190; Cy = 607; Top = 318; Bottom = 908; Hw = 80; Over = 7; Drips = $dripsFull
           Bg = 'full'; Gap = '#15171C'; Lit = $false; Blue = '#8CD3F5'; GlowR = 360; GlowA = 105; Fw = 132; Fh = 205 }
    # b: same shape, but the band is lit by the candle (lighter near the flame, deeper blue far away)
    b = @{ Shape = 'circles'; D = 246; R = 150; W = 82; L = 190; Cy = 607; Top = 318; Bottom = 908; Hw = 80; Over = 7; Drips = $dripsFull
           Bg = 'full'; Gap = '#15171C'; Lit = $true; Near = '#DDF3FF'; Far = '#4FA6DC'; Reach = 620; GlowR = 430; GlowA = 135; Fw = 132; Fh = 205 }
    # c: smooth ribbon (lemniscate), slim candle, rounded tile
    c = @{ Shape = 'lem'; A = 368; B = 176; W = 74; L = 165; Cy = 612; Top = 322; Bottom = 884; Hw = 62; Over = 0; Drips = $dripsSlim
           Bg = 'tile'; Gap = '#171A20'; Lit = $false; Blue = '#8CD3F5'; GlowR = 320; GlowA = 120; Fw = 118; Fh = 215 }
    # d: bold for small sizes: thick band, short fat candle, big flame, lit
    d = @{ Shape = 'circles'; D = 232; R = 142; W = 108; L = 178; Cy = 640; Top = 330; Bottom = 850; Hw = 96; Over = 8; Drips = $dripsBold
           Bg = 'full'; Gap = '#15171C'; Lit = $true; Near = '#DDF3FF'; Far = '#5AB0E4'; Reach = 600; GlowR = 400; GlowA = 125; Fw = 156; Fh = 232 }
}
foreach ($v in $variants.Keys) {
    $bmp = Render-Blue 4096 $variants[$v]
    Save-Scaled $bmp 1024 (Join-Path $OutDir "blue-$v-1024.png")
    Save-Scaled $bmp 400 (Join-Path $OutDir "blue-$v-400.png")
    Save-Scaled $bmp 64 (Join-Path $OutDir "blue-$v-64.png")
    $bmp.Dispose(); Write-Host "variant $v done"
}

