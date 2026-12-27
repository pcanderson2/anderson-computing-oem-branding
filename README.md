# Windows OEM Branding for Anderson Computing

This adds Anderson Computing branding to Windows 11's **Settings > System > About** page.

## Branding

- Manufacturer: `Anderson Computing`
- Support website: `https://andersoncomputing.net`
- Logo: one fixed BMP for both Windows light and dark modes

A white logo background works for both modes. Windows does not switch OEM logos automatically based on the active theme.

## Requirements

- Windows 11
- Administrator access
- Internet access

The repository includes `anderson-logo.svg`. The script downloads it directly from this repository, renders the SVG, crops the artwork, converts it to a 120 × 120, 24-bit BMP, and deletes the temporary downloaded SVG. It does not require you to download or save a separate local copy of the logo.

The SVG renderer supports the bundled logo's `<rect>` and absolute `M`, `L`, `C`, and `Z` path commands.

## Install

Open **PowerShell** as Administrator, change to the downloaded repository folder, and run:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\set-anderson-oem-branding.ps1
```

The script:

- Requires Administrator privileges.
- Converts the SVG logo to `C:\Windows\System32\AndersonComputing.bmp`.
- Sets the OEM information registry values.
- Adds the manufacturer and support URL shown in Windows.

You can specify another public SVG URL explicitly:

```powershell
.\set-anderson-oem-branding.ps1 -LogoUrl "https://raw.githubusercontent.com/pcanderson2/anderson-computing-oem-branding/main/anderson-logo.svg"
```

## Verify

Open **Settings > System > About**. The manufacturer and support information may be shown in a manufacturer card or in another OEM-information section, depending on the Windows 11 build.

To inspect the registry values:

```powershell
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
```

## Remove branding

Open PowerShell as Administrator:

```powershell
Remove-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation' -Recurse -Force
Remove-Item "$env:WINDIR\System32\AndersonComputing.bmp" -Force
```

This script only changes OEM branding settings. It does not activate Windows, replace system licenses, or add a digital product key.
