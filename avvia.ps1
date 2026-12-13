param([switch]$Verifica)

$ErrorActionPreference = 'Stop'
$erlBin = Join-Path $env:LOCALAPPDATA 'Programs\Erlang OTP\bin'
$rebarBin = Join-Path $env:LOCALAPPDATA 'Programs\rebar3'
$env:Path = "$erlBin;$rebarBin;$env:Path"
$erl = (Get-Command erl.exe -ErrorAction Stop).Source
$rebar = (Get-Command rebar3.cmd -ErrorAction Stop).Source
$cookie = 'foglio_' + [guid]::NewGuid().ToString('N')
$secondaryNodes = @()

Push-Location $PSScriptRoot
try {
    & $rebar compile
    if ($LASTEXITCODE -ne 0) { throw "Compilazione fallita ($LASTEXITCODE)." }
    $ebin = Join-Path $PSScriptRoot '_build\default\lib\foglio_distribuito\ebin'
    foreach ($name in @('foglio2', 'foglio3')) {
        $arguments = @('-sname', $name, '-setcookie', $cookie, '-pa', "`"$ebin`"",
                       '-noshell', '-s', 'foglio_node', 'start')
        $secondaryNodes += Start-Process -FilePath $erl -ArgumentList $arguments -WindowStyle Hidden -PassThru
    }
    $arguments = @('-sname', 'foglio1', '-setcookie', $cookie, '-pa', $ebin,
                   '-s', 'foglio_node', 'start', '-s', 'foglio_node', 'connect')
    if ($Verifica) {
        $arguments += @('-noshell', '-s', 'foglio_demo', 'verifica')
    }
    & $erl @arguments
    if ($LASTEXITCODE -ne 0) { throw "Il nodo principale e' terminato con errore ($LASTEXITCODE)." }
}
finally {
    foreach ($secondaryNode in $secondaryNodes) {
        if (-not $secondaryNode.HasExited) { Stop-Process -Id $secondaryNode.Id -ErrorAction Stop }
    }
    Pop-Location
}
