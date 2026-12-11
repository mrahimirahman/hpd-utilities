param(
    # Folder JDK 17 untuk bina jre\ yang dibundle. Kosong = cari sendiri.
    [string]$Jdk17Home = '',
    # Jangan bundle Java (PC sasaran mesti ada Java 17 dalam PATH)
    [switch]$SkipJre,
    # Guna jar + frontend dist sedia ada, tak build semula
    [switch]$SkipBuild,
    [string]$NginxVersion = '1.26.2'
)

$ErrorActionPreference = 'Stop'

$root      = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path))
$backend   = Join-Path $root 'backend'
$frontend  = Join-Path $root 'frontend'
$portable  = Join-Path $root 'deploy\windows\portable'
$outRoot   = Join-Path $root 'portable-package'
$appDir    = Join-Path $outRoot 'hpd-utilities'
$zipPath   = Join-Path $outRoot 'hpd-utilities.zip'

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  HPD Utilities - Prepare Portable (.bat) " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# ─── BUILD ────────────────────────────────────────────────────────────────────
if (-not $SkipBuild) {
    Write-Host "[1/5] Building backend..." -ForegroundColor Yellow
    Push-Location $backend
    mvn clean package -DskipTests
    if ($LASTEXITCODE -ne 0) { Pop-Location; throw "Backend build gagal" }
    Pop-Location

    Write-Host "[2/5] Building frontend..." -ForegroundColor Yellow
    Push-Location $frontend
    cmd /c npm install
    cmd /c npx ng build
    if ($LASTEXITCODE -ne 0) { Pop-Location; throw "Frontend build gagal" }
    Pop-Location
} else {
    Write-Host "[1-2/5] Skip build (guna output sedia ada)" -ForegroundColor Gray
}

# ─── ASSEMBLE ─────────────────────────────────────────────────────────────────
Write-Host "[3/5] Assembling $appDir..." -ForegroundColor Yellow

if (Test-Path $outRoot) { Remove-Item -Recurse -Force $outRoot }
New-Item -ItemType Directory -Path $appDir, "$appDir\bin", "$appDir\logs" | Out-Null

Copy-Item (Join-Path $backend 'target\maintenance-system-0.0.1-SNAPSHOT.jar') "$appDir\app.jar"
Copy-Item (Join-Path $root 'deploy\ubuntu\env\hpd-utilities-backend.env') "$appDir\hpd-utilities-backend.env"

# .bat mesti CRLF, apa pun setting git di laptop ni
function Copy-Crlf($src, $dst) {
    $text = [System.IO.File]::ReadAllText($src) -replace "`r?`n", "`r`n"
    [System.IO.File]::WriteAllText($dst, $text, [System.Text.Encoding]::ASCII)
}
Get-ChildItem $portable -File -Filter *.bat | ForEach-Object { Copy-Crlf $_.FullName "$appDir\$($_.Name)" }
Copy-Crlf "$portable\bin\run-backend.bat" "$appDir\bin\run-backend.bat"
Copy-Crlf "$portable\BACA-SAYA.txt" "$appDir\BACA-SAYA.txt"

# ─── NGINX ────────────────────────────────────────────────────────────────────
Write-Host "[4/5] Adding nginx $NginxVersion..." -ForegroundColor Yellow

$nginxZip = Join-Path $env:TEMP "nginx-$NginxVersion.zip"
if (-not (Test-Path $nginxZip)) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest "https://nginx.org/download/nginx-$NginxVersion.zip" -OutFile $nginxZip
}
$nginxTmp = Join-Path $env:TEMP "hpd-nginx-extract"
if (Test-Path $nginxTmp) { Remove-Item -Recurse -Force $nginxTmp }
Expand-Archive $nginxZip $nginxTmp
Move-Item (Join-Path $nginxTmp "nginx-$NginxVersion") "$appDir\nginx"
Remove-Item -Recurse -Force $nginxTmp

# Frontend jadi nginx\html (Angular 17 keluarkan ke browser\)
Remove-Item -Recurse -Force "$appDir\nginx\html\*"
$dist = Join-Path $frontend 'dist\hospital-maintenance-frontend'
if (Test-Path "$dist\browser") { $dist = "$dist\browser" }
Copy-Item -Recurse "$dist\*" "$appDir\nginx\html\"

# nginx tak boleh baca UTF-8 BOM
$conf = [System.IO.File]::ReadAllText("$portable\nginx.conf")
[System.IO.File]::WriteAllText("$appDir\nginx\conf\nginx.conf", $conf, [System.Text.UTF8Encoding]::new($false))

# ─── JRE ──────────────────────────────────────────────────────────────────────
if (-not $SkipJre) {
    Write-Host "[5/5] Building bundled Java 17 runtime (jre\)..." -ForegroundColor Yellow
    if (-not $Jdk17Home) {
        $found = @(
            'C:\Program Files\Eclipse Adoptium\jdk-17*',
            'C:\Program Files\Java\jdk-17*',
            'C:\Program Files\Microsoft\jdk-17*'
        ) | ForEach-Object { Get-Item $_ -ErrorAction SilentlyContinue } |
            Where-Object { Test-Path "$($_.FullName)\jmods\java.base.jmod" } | Select-Object -First 1
        if (-not $found) { throw "JDK 17 (dengan jmods\) tak jumpa. Guna -Jdk17Home <path> atau -SkipJre." }
        $Jdk17Home = $found.FullName
    }
    Write-Host "  JDK: $Jdk17Home" -ForegroundColor Gray
    & "$Jdk17Home\bin\jlink.exe" --module-path "$Jdk17Home\jmods" --add-modules ALL-MODULE-PATH `
        --output "$appDir\jre" --strip-debug --no-header-files --no-man-pages --compress=2
    if ($LASTEXITCODE -ne 0) { throw "jlink gagal" }
} else {
    Write-Host "[5/5] Skip JRE - PC sasaran mesti ada Java 17" -ForegroundColor Gray
}

# ─── ZIP ──────────────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "Zipping..." -ForegroundColor Yellow
Compress-Archive -Path $appDir -DestinationPath $zipPath -CompressionLevel Optimal

$sizeMb = [math]::Round((Get-Item $zipPath).Length / 1MB, 1)
Write-Host ""
Write-Host "Siap!" -ForegroundColor Green
Write-Host "  Folder : $appDir" -ForegroundColor White
Write-Host "  Zip    : $zipPath ($sizeMb MB)" -ForegroundColor White
Write-Host ""
Write-Host "Seterusnya: copy zip ke PC hospital, extract supaya jadi C:\hpd-utilities\," -ForegroundColor Yellow
Write-Host "semak hpd-utilities-backend.env, run BUKA-FIREWALL.bat sekali, kemudian START-HPD.bat." -ForegroundColor Yellow
Write-Host ""
