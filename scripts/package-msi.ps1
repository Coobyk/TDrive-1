param(
    [Parameter(Mandatory = $true)][string]$AppExe,
    [string]$MediaDir = "",
    [Parameter(Mandatory = $true)][string]$Version,
    [Parameter(Mandatory = $true)][string]$OutputPath
)

# Builds a per-user WiX MSI installer from the built TDrive.exe and the staged
# media folder. Requires the WiX Toolset v3 (candle, light, heat).

$ErrorActionPreference = "Stop"

function Fail([string]$Message) { throw "package-msi: $Message" }

$numericVersion = $Version -replace '^v', ''
if ($numericVersion -notmatch '^[0-9]+\.[0-9]+\.[0-9]+$') {
    Fail "version must be major.minor.patch, got '$Version'"
}

if (-not (Test-Path -LiteralPath $AppExe -PathType Leaf)) {
    Fail "missing application binary $AppExe"
}

function Find-WixTool([string]$Name) {
    $command = Get-Command $Name -ErrorAction SilentlyContinue
    if ($command) { return $command.Source }
    foreach ($candidate in @(
        (Join-Path ${env:ProgramFiles(x86)} "WiX Toolset v3.11\bin\$Name"),
        (Join-Path ${env:ProgramFiles} "WiX Toolset v3.11\bin\$Name")
    )) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    Fail "WiX Toolset $Name was not found; install it with 'choco install wixtoolset'"
}

$candle = Find-WixTool "candle.exe"
$light = Find-WixTool "light.exe"
$heat = Find-WixTool "heat.exe"

$appPath = (Resolve-Path -LiteralPath $AppExe).Path
$appDir = Split-Path -Parent $appPath
$mediaPath = ""
if ($MediaDir -and (Test-Path -LiteralPath $MediaDir -PathType Container)) {
    $mediaPath = (Resolve-Path -LiteralPath $MediaDir).Path
}

$work = Join-Path ([System.IO.Path]::GetTempPath()) ("tdrive-msi-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $work | Out-Null

try {
    $featureRefs = '      <ComponentGroupRef Id="AppFiles" />'
    if ($mediaPath) { $featureRefs += "`n      <ComponentGroupRef Id=`"MediaFiles`" />" }

    $productWxs = @"
<?xml version="1.0" encoding="UTF-8"?>
<Wix xmlns="http://schemas.microsoft.com/wix/2006/wi">
  <Product Id="*" Name="TDrive" Language="1033" Version="$numericVersion" Manufacturer="TDrive" UpgradeCode="{8B3A8C52-64B1-4F0A-9C6A-4A7B9C2D5E31}">
    <Package InstallerVersion="500" Compressed="yes" InstallScope="perUser" />
    <MajorUpgrade DowngradeErrorMessage="A newer version of TDrive is already installed." />
    <MediaTemplate EmbedCab="yes" />
    <Directory Id="TARGETDIR" Name="SourceDir">
      <Directory Id="LocalAppDataFolder">
        <Directory Id="INSTALLDIR" Name="TDrive">
          <Directory Id="MEDIADIR" Name="media" />
        </Directory>
      </Directory>
    </Directory>
    <Feature Id="Main" Title="TDrive" Level="1">
$featureRefs
    </Feature>
  </Product>
</Wix>
"@
    $productWxsPath = Join-Path $work "product.wxs"
    Set-Content -LiteralPath $productWxsPath -Value $productWxs -Encoding UTF8

    $appWxsPath = Join-Path $work "app.wxs"
    & $heat file $appPath -cg AppFiles -gg -scom -sreg -sfrag -srd -dr INSTALLDIR -var var.SourceDir -out $appWxsPath
    if ($LASTEXITCODE -ne 0) { Fail "heat failed for the application binary" }

    $mediaWxsPath = ""
    if ($mediaPath) {
        $mediaWxsPath = Join-Path $work "media.wxs"
        & $heat dir $mediaPath -cg MediaFiles -gg -scom -sreg -sfrag -srd -dr MEDIADIR -var var.SourceDir -out $mediaWxsPath
        if ($LASTEXITCODE -ne 0) { Fail "heat failed for the media folder" }
    }

    $objects = @()
    $productObj = Join-Path $work "product.wixobj"
    & $candle -nologo -arch x64 -out $productObj $productWxsPath
    if ($LASTEXITCODE -ne 0) { Fail "candle failed for product.wxs" }
    $objects += $productObj

    $appObj = Join-Path $work "app.wixobj"
    & $candle -nologo -arch x64 "-dSourceDir=$appDir" -out $appObj $appWxsPath
    if ($LASTEXITCODE -ne 0) { Fail "candle failed for app.wxs" }
    $objects += $appObj

    if ($mediaWxsPath) {
        $mediaObj = Join-Path $work "media.wixobj"
        & $candle -nologo -arch x64 "-dSourceDir=$mediaPath" -out $mediaObj $mediaWxsPath
        if ($LASTEXITCODE -ne 0) { Fail "candle failed for media.wxs" }
        $objects += $mediaObj
    }

    $outDir = Split-Path -Parent $OutputPath
    if ($outDir) { New-Item -ItemType Directory -Force -Path $outDir | Out-Null }
    & $light -nologo -sice:ICE38 -sice:ICE64 -sice:ICE91 -out $OutputPath @objects
    if ($LASTEXITCODE -ne 0) { Fail "light failed" }
    if (-not (Test-Path -LiteralPath $OutputPath -PathType Leaf)) { Fail "$OutputPath was not created" }
    Write-Host "Created $OutputPath"
}
finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
