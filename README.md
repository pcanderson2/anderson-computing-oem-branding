# Windows OEM Branding for Anderson Computing

This adds Anderson Computing branding to Windows 11's **Settings > System > About** page.

## Branding

- Manufacturer: `Anderson Computing`
- Support website: `https://andersoncomputing.net`
- Computer name: `AC-Computer`
- Logo: one fixed BMP for both Windows light and dark modes

A white logo background works for both modes. Windows does not switch OEM logos automatically based on the active theme.

## Requirements

- Windows 11
- Administrator access
- Internet access

The repository includes `anderson-logo.svg`. The installer downloads it directly from this repository, renders and crops the artwork, converts it to a 120 × 120, 24-bit BMP, and deletes the temporary SVG. It does not require you to download or save a separate local copy of the logo.

The SVG renderer supports the bundled logo's `<rect>` and absolute `M`, `L`, `C`, and `Z` path commands.

## Install

Open **PowerShell as Administrator** and paste this entire block. It downloads the installer temporarily, runs it, and removes the downloaded script afterward; the installer separately downloads and removes the SVG.

```powershell
& {
    $ErrorActionPreference = 'Stop'
    Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
    $installer = Join-Path $env:TEMP ("anderson-oem-{0}.ps1" -f [guid]::NewGuid())
    try {
        Invoke-WebRequest `
            -Uri 'https://raw.githubusercontent.com/pcanderson2/anderson-computing-oem-branding/main/set-anderson-oem-branding.ps1' `
            -OutFile $installer `
            -UseBasicParsing
        & $installer
    }
    finally {
        Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue
    }
}
```

The installer requires Administrator privileges, sets the manufacturer and support URL, creates `C:\Windows\System32\AndersonComputing.bmp`, and renames the PC to `AC-Computer`. Restart Windows after installation for the computer-name change to take effect. The installer replaces any existing OEM `Manufacturer`, `SupportURL`, and `Logo` values.

## Verify

Paste this block into an Administrator PowerShell window to inspect the values and check that the BMP exists:

```powershell
$oemKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
Get-ItemProperty -Path $oemKey |
    Select-Object Manufacturer, SupportURL, Logo
Test-Path -LiteralPath "$env:WINDIR\System32\AndersonComputing.bmp"
```

The OEM logo and manufacturer/support information appear in **Settings > System > About**, depending on the Windows 11 build. The logo does not change the desktop, sign-in screen, or boot screen.

After restarting, paste this command into PowerShell to verify the computer name:

```powershell
hostname
```

## Remove branding

Paste this block into an Administrator PowerShell window. It removes only the three OEM values this installer sets and its BMP file, leaving other OEM information intact.

```powershell
$oemKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
Remove-ItemProperty -Path $oemKey -Name Manufacturer -ErrorAction SilentlyContinue
Remove-ItemProperty -Path $oemKey -Name SupportURL -ErrorAction SilentlyContinue
Remove-ItemProperty -Path $oemKey -Name Logo -ErrorAction SilentlyContinue
Remove-Item -LiteralPath "$env:WINDIR\System32\AndersonComputing.bmp" `
    -Force -ErrorAction SilentlyContinue
```

Removing the branding does not change the computer name back; rename it separately if needed.

This script only changes OEM branding settings. It does not activate Windows, replace system licenses, or add a digital product key.
