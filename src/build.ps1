$ErrorActionPreference = "Stop"

$csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$wpfDir = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\WPF"
$fxDir = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319"

$tmpExe = Join-Path $PSScriptRoot "StrikeRoulette_build.exe"
$bakExe = Join-Path $env:TEMP "StrikeRoulette_prev_instance.bak"
$outDir = Split-Path -Parent $PSScriptRoot
# Working exe (not a release, not uploaded to GitHub). Korean name as unicode escapes (PowerShell 5.1 reads BOM-less UTF-8 as ANSI)
$korName = "$([char]0xB79C)$([char]0xB364)$([char]0xAC8C)$([char]0xC784).exe"
$outExe = Join-Path $outDir $korName

# Pack the Pretendard fonts as WPF resources (<assembly name>.g.resources) so they live only inside the exe.
# Keys must be lowercase paths for pack://application:,,,/ lookup.
$resFile = Join-Path $PSScriptRoot "StrikeRoulette_build.g.resources"
$writer = New-Object System.Resources.ResourceWriter($resFile)
try {
    foreach ($w in @("Regular", "Medium", "SemiBold", "Bold")) {
        $bytes = [System.IO.File]::ReadAllBytes((Join-Path $PSScriptRoot "fonts\Pretendard-$w.otf"))
        $writer.AddResource(("fonts/pretendard-{0}.otf" -f $w.ToLowerInvariant()), (New-Object System.IO.MemoryStream(, $bytes)))
    }
} finally {
    $writer.Close()
}

Push-Location $PSScriptRoot
try {
    & $csc `
        /nologo `
        /target:winexe `
        /optimize+ `
        /codepage:65001 `
        /utf8output `
        "/win32icon:app.ico" `
        "/resource:app.ico,StrikeRoulette.app.ico" `
        "/resource:StrikeRoulette_build.g.resources,StrikeRoulette_build.g.resources" `
        "/out:StrikeRoulette_build.exe" `
        "/r:$wpfDir\PresentationFramework.dll" `
        "/r:$wpfDir\PresentationCore.dll" `
        "/r:$wpfDir\WindowsBase.dll" `
        "/r:$fxDir\System.Xaml.dll" `
        "/r:$fxDir\System.Drawing.dll" `
        "Program.cs" `
        "LadderTab.cs" `
        "LotsTab.cs" `
        "TeamSplitTab.cs"

    if ($LASTEXITCODE -ne 0) {
        throw "Compilation failed with exit code $LASTEXITCODE"
    }
} finally {
    Pop-Location
    Remove-Item -LiteralPath $resFile -Force -ErrorAction SilentlyContinue
}

if (Test-Path -LiteralPath $outExe) {
    try {
        Remove-Item -LiteralPath $outExe -Force -ErrorAction Stop
    } catch {
        # A running exe is locked: move it aside to TEMP (NTFS FILE_SHARE_DELETE)
        Remove-Item -LiteralPath $bakExe -Force -ErrorAction SilentlyContinue
        Move-Item -Force -LiteralPath $outExe -Destination $bakExe
    }
}
Move-Item -Force -LiteralPath $tmpExe -Destination $outExe
try { Start-Process -FilePath "ie4uinit.exe" -ArgumentList "-show" -NoNewWindow -ErrorAction SilentlyContinue } catch {}
Write-Output "Successfully built EXE!"
Get-Item -LiteralPath $outExe | ForEach-Object {
    Write-Output ("File: " + $_.FullName + " (" + $_.Length + " bytes)")
}
