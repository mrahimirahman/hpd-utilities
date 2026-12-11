$ErrorActionPreference = 'Stop'

$root = 'C:\trae_ai\hpd_utilities'
$release = Join-Path $root 'release'
$backend = Join-Path $root 'backend'
$frontend = Join-Path $root 'frontend'
$deployUbuntu = Join-Path $root 'deploy\ubuntu'

# Native tools (mvn, npm) write warnings to stderr, e.g. "Picked up JAVA_TOOL_OPTIONS".
# Under 'Stop' Windows PowerShell 5.1 turns those into terminating errors when output is
# redirected, so run them with 'Continue' and judge success by the exit code instead.
function Invoke-Native([string]$step, [scriptblock]$command) {
    $ErrorActionPreference = 'Continue'
    & $command
    if ($LASTEXITCODE -ne 0) {
        throw "$step failed with exit code $LASTEXITCODE"
    }
}

# Compress-Archive in PowerShell 5.1 stores entries with backslashes, which unzip on
# Ubuntu warns about (and exits non-zero). Write the entries with forward slashes.
function New-ZipFromFolder([string]$sourceDir, [string]$zipPath) {
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path $zipPath) {
        Remove-Item -Force $zipPath
    }
    $sourceDir = (Resolve-Path $sourceDir).Path.TrimEnd('\')
    $zip = [System.IO.Compression.ZipFile]::Open($zipPath, 'Create')
    try {
        Get-ChildItem -Path $sourceDir -Recurse -File | ForEach-Object {
            $entryName = $_.FullName.Substring($sourceDir.Length + 1).Replace('\', '/')
            [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $_.FullName, $entryName)
        }
    } finally {
        $zip.Dispose()
    }
}

if (Test-Path $release) {
    Remove-Item -Recurse -Force $release
}
New-Item -ItemType Directory -Path $release | Out-Null

# The Ubuntu staging server only has Java 8, so compile for 1.8 (pom.xml targets 17 for dev).
Push-Location $backend
Invoke-Native 'Backend build' { mvn clean package -DskipTests '-Djava.version=1.8' }
Pop-Location

Push-Location $frontend
Invoke-Native 'npm install' { cmd /c npm install }
Invoke-Native 'Frontend build' { cmd /c npx ng build }
Pop-Location

Copy-Item (Join-Path $backend 'target\maintenance-system-0.0.1-SNAPSHOT.jar') $release
Copy-Item (Join-Path $deployUbuntu 'env\hpd-utilities-backend.env') $release
Copy-Item -Recurse $deployUbuntu (Join-Path $release 'ubuntu-deploy')

$dist = Join-Path $frontend 'dist\hospital-maintenance-frontend'
$zip = Join-Path $release 'hospital-maintenance-frontend.zip'
New-ZipFromFolder $dist $zip

Write-Host 'Release artifacts prepared in:' $release
