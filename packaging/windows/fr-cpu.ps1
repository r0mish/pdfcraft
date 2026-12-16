<#
.SYNOPSIS
  Build the French, CPU-only PdfCraft for Windows.

.DESCRIPTION
  The result opens in French and draws its window with the CPU's own rasterizer (Direct3D 12's
  WARP), so a Remote Desktop Services session, a virtual machine or a desktop with no GPU renders
  the same way as a machine with one: no hardware GPU is reached at all. Page rasterization is on
  the CPU in every build (pdfcraft-render draws pages with vello_cpu); what changes here is the
  window's compositor.

  This sets the three things a build must carry for that, then hands over to package.ps1:

    PDFCRAFT_DEFAULT_LANGUAGE=fr   the interface opens in French until someone chooses another
                                   language in Preferences, on an English Windows Server too.
    PDFCRAFT_DEFAULT_RENDERER=cpu  the window draws on the software rasterizer. PDFCRAFT_RENDERER
                                   at launch still wins, and `auto` hands the choice back to the
                                   machine for one run.
    CRAFT_I18N_DIR                 a craft-i18n checkout at the commit `craft-i18n.rev` pins, so the
                                   French catalogs are embedded. CRAFT_I18N_REQUIRED=1 makes a
                                   build that would otherwise ship English only fail instead of
                                   quietly producing an English binary.

  Everything else (signing, MSI checks, the portable zip) is package.ps1's.

.EXAMPLE
  pwsh packaging/windows/fr-cpu.ps1 -Arch x64

.EXAMPLE
  # Release binaries that already exist: only the MSI and the portable zip.
  pwsh packaging/windows/fr-cpu.ps1 -SkipBuild
#>
param(
  [ValidateSet('x64', 'x86', 'arm64')] [string] $Arch = 'x64',
  [switch] $SkipBuild
)
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path

# The craft-i18n checkout the French catalogs come from, at the pinned commit.
if (-not $env:CRAFT_I18N_DIR) {
  $rev = (Get-Content (Join-Path $Root 'craft-i18n.rev') -Raw).Trim()
  if (-not $rev) { throw 'craft-i18n.rev names no commit' }
  # Beside the repository, like the craft-fonts checkout `.cargo/config.toml` points at.
  $checkout = Join-Path (Split-Path $Root -Parent) 'craft-i18n'
  if (-not (Test-Path (Join-Path $checkout "locales\fr\pdfcraft.tsv"))) {
    Write-Output "==> fetching storytold/craft-i18n at $rev into $checkout"
    New-Item -ItemType Directory -Force -Path $checkout | Out-Null
    if (-not (Test-Path (Join-Path $checkout '.git'))) {
      & git -C $checkout init -q
      if ($LASTEXITCODE -ne 0) { throw "git init in $checkout failed" }
    }
    $remotes = & git -C $checkout remote
    if ($remotes -notcontains 'origin') {
      & git -C $checkout remote add origin https://github.com/storytold/craft-i18n.git
      if ($LASTEXITCODE -ne 0) { throw "adding craft-i18n's origin failed" }
    }
    & git -C $checkout fetch -q --depth 1 origin $rev
    if ($LASTEXITCODE -ne 0) { throw "fetching craft-i18n $rev failed" }
    & git -C $checkout checkout -q FETCH_HEAD
    if ($LASTEXITCODE -ne 0) { throw "checking out craft-i18n $rev failed" }
  }
  if (-not (Test-Path (Join-Path $checkout "locales\fr\pdfcraft.tsv"))) {
    throw "no French catalog in $checkout; set CRAFT_I18N_DIR to a craft-i18n checkout at $rev"
  }
  $env:CRAFT_I18N_DIR = $checkout
}

$env:CRAFT_I18N_REQUIRED = '1'
$env:PDFCRAFT_DEFAULT_LANGUAGE = 'fr'
$env:PDFCRAFT_DEFAULT_RENDERER = 'cpu'

$forward = @{ Arch = $Arch }
if ($SkipBuild) {
  $forward.SkipBuild = $true
  # These binaries are built here, without CRAFT_FONTS_DIR unless one was supplied.
  if (-not $env:CRAFT_FONTS_DIR) { $forward.BuiltWithoutCraftFonts = $true }
}
Write-Output "==> French, CPU-only $Arch build from $Root (CRAFT_I18N_DIR=$env:CRAFT_I18N_DIR)"
& (Join-Path $PSScriptRoot 'package.ps1') @forward
exit $LASTEXITCODE
