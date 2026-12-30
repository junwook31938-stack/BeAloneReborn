param(
    [switch]$SkipImport,
    [switch]$BuildOnly,
    [int]$Port = 8060
)

$ErrorActionPreference = "Stop"

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$GodotDir = Join-Path $RepoRoot "godot"
$OutDir = Join-Path $GodotDir "builds\web"
$OutHtml = Join-Path $OutDir "index.html"

$GodotBin = if ($env:GODOT_BIN -and $env:GODOT_BIN.Trim() -ne "") {
    $env:GODOT_BIN
} else {
    "C:\Tools\Godot4_8\Godot_v4.8-stable_win64.exe"
}

if (-not (Test-Path -LiteralPath $GodotBin)) {
    throw "Godot 실행 파일을 찾을 수 없습니다: $GodotBin (GODOT_BIN 환경변수를 설정하거나 기본 경로를 확인하세요.)"
}

if (-not (Test-Path -LiteralPath $GodotDir)) {
    throw "Godot 프로젝트 폴더를 찾을 수 없습니다: $GodotDir"
}

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

function Invoke-GodotStep {
    param(
        [string]$Label,
        [string[]]$Arguments
    )
    Write-Host "[$Label] $GodotBin $($Arguments -join ' ')" -ForegroundColor Cyan
    $proc = Start-Process -FilePath $GodotBin -ArgumentList $Arguments -WorkingDirectory $GodotDir -Wait -PassThru -NoNewWindow
    if ($proc.ExitCode -ne 0) {
        throw "[$Label] 실패 (ExitCode=$($proc.ExitCode))"
    }
}

if (-not $SkipImport) {
    Invoke-GodotStep -Label "Godot Import" -Arguments @("--headless", "--path", ".", "--import", "--quit")
}

Invoke-GodotStep -Label "Godot Web Export" -Arguments @("--headless", "--path", ".", "--export-release", "Web", "builds\web\index.html")

$RequiredFiles = @("index.html", "index.pck", "index.wasm")
foreach ($file in $RequiredFiles) {
    $fullPath = Join-Path $OutDir $file
    if (-not (Test-Path -LiteralPath $fullPath)) {
        throw "Web 빌드 산출물이 누락되었습니다: $fullPath"
    }
}

$pckInfo = Get-Item -LiteralPath (Join-Path $OutDir "index.pck")
$wasmInfo = Get-Item -LiteralPath (Join-Path $OutDir "index.wasm")
$pckMB = [math]::Round($pckInfo.Length / 1MB, 2)
$wasmMB = [math]::Round($wasmInfo.Length / 1MB, 2)
Write-Host "Web 빌드 완료: $OutHtml" -ForegroundColor Green
Write-Host "  - index.pck : $pckMB MB ($($pckInfo.Length) bytes)"
Write-Host "  - index.wasm: $wasmMB MB ($($wasmInfo.Length) bytes)"

if ($BuildOnly) {
    exit 0
}

$PythonExe = $null
$PythonArgs = @()
if (Get-Command python -ErrorAction SilentlyContinue) {
    $PythonExe = "python"
    $PythonArgs = @("-m", "http.server", "$Port", "--bind", "127.0.0.1")
} elseif (Get-Command py -ErrorAction SilentlyContinue) {
    $PythonExe = "py"
    $PythonArgs = @("-3", "-m", "http.server", "$Port", "--bind", "127.0.0.1")
} else {
    throw "로컬 HTTP 서버 실행에 필요한 python 또는 py -3 명령을 찾을 수 없습니다."
}

$Url = "http://127.0.0.1:$Port/"
Write-Host "로컬 웹 서버 시작: $Url (종료: Ctrl+C)" -ForegroundColor Yellow
Start-Process $Url
Push-Location $OutDir
try {
    & $PythonExe @PythonArgs
} finally {
    Pop-Location
}
