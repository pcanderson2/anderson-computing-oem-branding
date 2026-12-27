[CmdletBinding()]
param(
    [Parameter()]
    [string]$LogoUrl = 'https://raw.githubusercontent.com/pcanderson2/anderson-computing-oem-branding/main/anderson-logo.png'
)

$ErrorActionPreference = 'Stop'

if (-not ([Security.Principal.WindowsPrincipal]::new(
    [Security.Principal.WindowsIdentity]::GetCurrent()
).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))) {
    throw 'Open PowerShell as Administrator, then run this script again.'
}

$destinationPath = Join-Path $env:WINDIR 'System32\AndersonComputing.bmp'
$oemKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
$logoExtension = [System.IO.Path]::GetExtension(([uri]$LogoUrl).AbsolutePath)
if ([string]::IsNullOrWhiteSpace($logoExtension)) {
    $logoExtension = '.png'
}
$temporaryLogo = Join-Path ([System.IO.Path]::GetTempPath()) (
    "AndersonComputingLogo-{0}{1}" -f ([guid]::NewGuid()), $logoExtension
)

Add-Type -AssemblyName System.Drawing

$source = $null
$output = $null
$graphics = $null

try {
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $LogoUrl -OutFile $temporaryLogo -UseBasicParsing

    if (-not (Test-Path -LiteralPath $temporaryLogo -PathType Leaf)) {
        throw "The logo could not be downloaded from $LogoUrl"
    }

    $source = [System.Drawing.Image]::FromFile($temporaryLogo)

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

    $sourceAspect = $source.Width / $source.Height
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
    $graphics.DrawImage($source, $destination)

    $output.Save($destinationPath, [System.Drawing.Imaging.ImageFormat]::Bmp)
}
finally {
    if ($graphics) { $graphics.Dispose() }
    if ($output) { $output.Dispose() }
    if ($source) { $source.Dispose() }
    if (Test-Path -LiteralPath $temporaryLogo) {
        Remove-Item -LiteralPath $temporaryLogo -Force
    }
}

New-Item -Path $oemKey -Force | Out-Null
Set-ItemProperty -Path $oemKey -Name Manufacturer -Value 'Anderson Computing'
Set-ItemProperty -Path $oemKey -Name SupportURL -Value 'https://andersoncomputing.net'
Set-ItemProperty -Path $oemKey -Name Logo -Value $destinationPath

Write-Host "OEM branding installed."
Write-Host "Logo: $destinationPath"
