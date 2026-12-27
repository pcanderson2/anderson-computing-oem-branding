[CmdletBinding()]
param(
    [Parameter()]
    [string]$LogoUrl = 'https://raw.githubusercontent.com/pcanderson2/anderson-computing-oem-branding/main/anderson-logo.svg'
)

$ErrorActionPreference = 'Stop'

function ConvertFrom-SvgColor {
    param([string]$Value)

    $match = [regex]::Match($Value, '^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6})$')
    if (-not $match.Success) {
        throw "Unsupported SVG fill color: $Value"
    }

    $hex = $match.Groups[1].Value
    if ($hex.Length -eq 3) {
        $hex = ($hex.ToCharArray() | ForEach-Object { "$_$_" }) -join ''
    }

    [System.Drawing.Color]::FromArgb(
        [Convert]::ToInt32($hex.Substring(0, 2), 16),
        [Convert]::ToInt32($hex.Substring(2, 2), 16),
        [Convert]::ToInt32($hex.Substring(4, 2), 16)
    )
}

function ConvertFrom-SvgPath {
    param([string]$Data)

    $tokens = [regex]::Matches(
        $Data,
        '[A-Za-z]|[-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?'
    ) | ForEach-Object { $_.Value }
    $path = [System.Drawing.Drawing2D.GraphicsPath]::new(
        [System.Drawing.Drawing2D.FillMode]::Alternate
    )
    $index = 0
    $command = ''
    $currentX = 0.0
    $currentY = 0.0
    $startX = 0.0
    $startY = 0.0
    $culture = [Globalization.CultureInfo]::InvariantCulture

    try {
        while ($index -lt $tokens.Count) {
            if ($tokens[$index] -match '^[A-Za-z]$') {
                $command = $tokens[$index]
                $index++
            }

            switch ($command) {
                'M' {
                    $currentX = [single]::Parse($tokens[$index++], $culture)
                    $currentY = [single]::Parse($tokens[$index++], $culture)
                    $startX = $currentX
                    $startY = $currentY
                    $path.StartFigure()
                    $command = 'L'
                }
                'L' {
                    $x = [single]::Parse($tokens[$index++], $culture)
                    $y = [single]::Parse($tokens[$index++], $culture)
                    $path.AddLine(
                        [single]$currentX,
                        [single]$currentY,
                        $x,
                        $y
                    )
                    $currentX = $x
                    $currentY = $y
                }
                'C' {
                    $x1 = [single]::Parse($tokens[$index++], $culture)
                    $y1 = [single]::Parse($tokens[$index++], $culture)
                    $x2 = [single]::Parse($tokens[$index++], $culture)
                    $y2 = [single]::Parse($tokens[$index++], $culture)
                    $x = [single]::Parse($tokens[$index++], $culture)
                    $y = [single]::Parse($tokens[$index++], $culture)
                    $startPoint = [System.Drawing.PointF]::new(
                        [single]$currentX,
                        [single]$currentY
                    )
                    $path.AddBezier(
                        $startPoint,
                        [System.Drawing.PointF]::new($x1, $y1),
                        [System.Drawing.PointF]::new($x2, $y2),
                        [System.Drawing.PointF]::new($x, $y)
                    )
                    $currentX = $x
                    $currentY = $y
                }
                'Z' {
                    $path.CloseFigure()
                    $currentX = $startX
                    $currentY = $startY
                    $command = ''
                }
                default {
                    throw "Unsupported SVG path command: $command"
                }
            }
        }

        return $path
    }
    catch {
        $path.Dispose()
        throw
    }
}

if (-not ([Security.Principal.WindowsPrincipal]::new(
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))) {
    throw 'Open PowerShell as Administrator, then run this script again.'
}

$destinationPath = Join-Path $env:WINDIR 'System32\AndersonComputing.bmp'
$oemKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
$logoExtension = [System.IO.Path]::GetExtension(([uri]$LogoUrl).AbsolutePath)
if ([string]::IsNullOrWhiteSpace($logoExtension)) {
    $logoExtension = '.svg'
}
$temporaryLogo = Join-Path ([System.IO.Path]::GetTempPath()) (
    "AndersonComputingLogo-{0}{1}" -f ([guid]::NewGuid()), $logoExtension
)

Add-Type -AssemblyName System.Drawing

$svgBitmap = $null
$svgGraphics = $null
$output = $null
$graphics = $null
$xmlReader = $null

try {
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $LogoUrl -OutFile $temporaryLogo -UseBasicParsing

    if (-not (Test-Path -LiteralPath $temporaryLogo -PathType Leaf)) {
        throw "The logo could not be downloaded from $LogoUrl"
    }

    $settings = [System.Xml.XmlReaderSettings]::new()
    $settings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $xmlReader = [System.Xml.XmlReader]::Create($temporaryLogo, $settings)
    $svg = [System.Xml.XmlDocument]::new()
    $svg.XmlResolver = $null
    $svg.Load($xmlReader)
    $xmlReader.Dispose()
    $xmlReader = $null

    $root = $svg.DocumentElement
    if ($root.LocalName -ne 'svg') {
        throw 'The downloaded logo is not an SVG document.'
    }

    $viewBox = @(
        $root.GetAttribute('viewBox') -split '[,\s]+' |
            Where-Object { $_ } |
            ForEach-Object { [single]::Parse($_, [Globalization.CultureInfo]::InvariantCulture) }
    )
    if ($viewBox.Count -ne 4 -or $viewBox[2] -le 0 -or $viewBox[3] -le 0) {
        throw 'The SVG must have a positive four-value viewBox.'
    }

    $sourceWidth = [int][Math]::Ceiling($viewBox[2])
    $sourceHeight = [int][Math]::Ceiling($viewBox[3])
    if ($sourceWidth -gt 2048 -or $sourceHeight -gt 2048) {
        throw 'The SVG viewBox must not exceed 2048 pixels in either dimension.'
    }

    $svgBitmap = [System.Drawing.Bitmap]::new(
        $sourceWidth,
        $sourceHeight,
        [System.Drawing.Imaging.PixelFormat]::Format24bppRgb
    )
    $svgGraphics = [System.Drawing.Graphics]::FromImage($svgBitmap)
    $svgGraphics.Clear([System.Drawing.Color]::White)
    $svgGraphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $svgGraphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $svgGraphics.TranslateTransform(-$viewBox[0], -$viewBox[1])

    $elements = $root.SelectNodes(
        "./*[local-name()='rect' or local-name()='path']"
    )
    foreach ($element in $elements) {
        $brush = $null
        $path = $null
        try {
            $brush = [System.Drawing.SolidBrush]::new(
                (ConvertFrom-SvgColor $element.GetAttribute('fill'))
            )

            if ($element.LocalName -eq 'rect') {
                $xValue = $element.GetAttribute('x')
                $yValue = $element.GetAttribute('y')
                if ([string]::IsNullOrWhiteSpace($xValue)) { $xValue = '0' }
                if ([string]::IsNullOrWhiteSpace($yValue)) { $yValue = '0' }
                $x = [single]::Parse($xValue, [Globalization.CultureInfo]::InvariantCulture)
                $y = [single]::Parse($yValue, [Globalization.CultureInfo]::InvariantCulture)
                $width = [single]::Parse($element.GetAttribute('width'), [Globalization.CultureInfo]::InvariantCulture)
                $height = [single]::Parse($element.GetAttribute('height'), [Globalization.CultureInfo]::InvariantCulture)
                $svgGraphics.FillRectangle($brush, $x, $y, $width, $height)
            }
            elseif ($element.LocalName -eq 'path') {
                $path = ConvertFrom-SvgPath $element.GetAttribute('d')
                $svgGraphics.FillPath($brush, $path)
            }
        }
        finally {
            if ($path) { $path.Dispose() }
            if ($brush) { $brush.Dispose() }
        }
    }

    $minX = $sourceWidth
    $minY = $sourceHeight
    $maxX = -1
    $maxY = -1
    for ($y = 0; $y -lt $sourceHeight; $y++) {
        for ($x = 0; $x -lt $sourceWidth; $x++) {
            $pixel = $svgBitmap.GetPixel($x, $y)
            if ($pixel.R -lt 248 -or $pixel.G -lt 248 -or $pixel.B -lt 248) {
                if ($x -lt $minX) { $minX = $x }
                if ($y -lt $minY) { $minY = $y }
                if ($x -gt $maxX) { $maxX = $x }
                if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    if ($maxX -lt $minX -or $maxY -lt $minY) {
        throw 'The SVG does not contain any visible non-white logo artwork.'
    }

    $margin = [int][Math]::Ceiling(
        [Math]::Max($maxX - $minX + 1, $maxY - $minY + 1) * 0.03
    )
    $cropLeft = [Math]::Max(0, $minX - $margin)
    $cropTop = [Math]::Max(0, $minY - $margin)
    $cropRight = [Math]::Min($sourceWidth - 1, $maxX + $margin)
    $cropBottom = [Math]::Min($sourceHeight - 1, $maxY + $margin)
    $sourceRectangle = [System.Drawing.Rectangle]::new(
        $cropLeft,
        $cropTop,
        $cropRight - $cropLeft + 1,
        $cropBottom - $cropTop + 1
    )

    $output = [System.Drawing.Bitmap]::new(
        120,
        120,
        [System.Drawing.Imaging.PixelFormat]::Format24bppRgb
    )
    $graphics = [System.Drawing.Graphics]::FromImage($output)
    $graphics.Clear([System.Drawing.Color]::White)
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality

    $sourceAspect = $sourceRectangle.Width / $sourceRectangle.Height
    $canvasSize = 112
    $canvasAspect = 1

    if ($sourceAspect -gt $canvasAspect) {
        $drawWidth = $canvasSize
        $drawHeight = [int][Math]::Round($canvasSize / $sourceAspect)
    }
    else {
        $drawHeight = $canvasSize
        $drawWidth = [int][Math]::Round($canvasSize * $sourceAspect)
    }

    $drawLeft = [int][Math]::Round((120 - $drawWidth) / 2)
    $drawTop = [int][Math]::Round((120 - $drawHeight) / 2)
    $destination = [System.Drawing.Rectangle]::new(
        $drawLeft,
        $drawTop,
        $drawWidth,
        $drawHeight
    )
    $graphics.DrawImage(
        $svgBitmap,
        $destination,
        $sourceRectangle,
        [System.Drawing.GraphicsUnit]::Pixel
    )

    $output.Save($destinationPath, [System.Drawing.Imaging.ImageFormat]::Bmp)
}
finally {
    if ($graphics) { $graphics.Dispose() }
    if ($svgGraphics) { $svgGraphics.Dispose() }
    if ($output) { $output.Dispose() }
    if ($svgBitmap) { $svgBitmap.Dispose() }
    if ($xmlReader) { $xmlReader.Dispose() }
    if (Test-Path -LiteralPath $temporaryLogo) {
        Remove-Item -LiteralPath $temporaryLogo -Force
    }
}

New-Item -Path $oemKey -Force | Out-Null
Set-ItemProperty -Path $oemKey -Name Manufacturer -Value 'Anderson Computing'
Set-ItemProperty -Path $oemKey -Name SupportURL -Value 'https://andersoncomputing.net'
Set-ItemProperty -Path $oemKey -Name Logo -Value $destinationPath

$computerName = 'AC-Computer'
if ($env:COMPUTERNAME -ne $computerName) {
    Rename-Computer -NewName $computerName -Force
    Write-Host "Computer name set to $computerName. Restart Windows to apply it."
}

Write-Host "OEM branding installed."
Write-Host "Logo: $destinationPath"
