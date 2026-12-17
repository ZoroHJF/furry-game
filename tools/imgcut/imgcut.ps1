$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$OutputEncoding = [Console]::OutputEncoding
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$cs = Join-Path $here "ImgCut.cs"
$exe = Join-Path $here "imgcut.exe"
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$need = -not (Test-Path $exe)
if (-not $need) {
    $need = (Get-Item $cs).LastWriteTimeUtc -gt (Get-Item $exe).LastWriteTimeUtc
}
if ($need) {
    & $csc /nologo /r:System.Drawing.dll /out:$exe $cs
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
& $exe @args
exit $LASTEXITCODE
