# Generates an EC P-256 signing keypair (.p12) and CSR (.csr) for Huawei Watch GT 4 debug signing
# using Git for Windows' bundled OpenSSL (no Java or Mac required).
#
# Output goes into .\signing\ which is strictly gitignored.
# NEVER commit signing/ or share mykey.p12 / password.txt!

param(
    [string]$Password = "",
    [string]$CommonName = "VietWatchNav"
)

$ErrorActionPreference = "Stop"

$openssl = "C:\Program Files\Git\usr\bin\openssl.exe"
if (-not (Test-Path $openssl)) {
    $cmd = Get-Command openssl -ErrorAction SilentlyContinue
    if ($cmd) {
        $openssl = $cmd.Source
    } else {
        Write-Error "Khong tim thay openssl.exe. Hay cai Git for Windows truoc."
        exit 1
    }
}

if ([string]::IsNullOrWhiteSpace($Password)) {
    $bytes = New-Object byte[] 12
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $Password = [Convert]::ToBase64String($bytes) -replace '[^a-zA-Z0-9]', 'A'
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $repoRoot "signing"
$profilesDir = Join-Path $outDir "profiles"
New-Item -ItemType Directory -Force -Path $profilesDir | Out-Null

$keyPem = Join-Path $outDir "mykey.key.pem"
$csrFile = Join-Path $outDir "mykey.csr"
$p12File = Join-Path $outDir "mykey.p12"
$pwdFile = Join-Path $outDir "password.txt"

Write-Host "1/3 Tao khoa EC P-256..."
& $openssl ecparam -name prime256v1 -genkey -noout -out $keyPem

Write-Host "2/3 Tao file CSR (upload len AppGallery Connect)..."
& $openssl req -new -key $keyPem -sha256 -subj "/C=VN/O=$CommonName/OU=$CommonName/CN=mykey" -out $csrFile

Write-Host "3/3 Dong goi keystore PKCS12 (.p12)..."
$selfCert = Join-Path $outDir "mykey-temp-self.pem"
& $openssl req -new -x509 -key $keyPem -sha256 -days 3650 -subj "/C=VN/O=$CommonName/OU=$CommonName/CN=mykey" -out $selfCert
& $openssl pkcs12 -export -inkey $keyPem -in $selfCert -name "mykey" -out $p12File -passout "pass:$Password"
Remove-Item -Force $selfCert -ErrorAction SilentlyContinue
Remove-Item -Force $keyPem -ErrorAction SilentlyContinue

[System.IO.File]::WriteAllText($pwdFile, $Password, [System.Text.UTF8Encoding]::new($false))

Write-Host ""
Write-Host "=== HOAN TAT! ===" -ForegroundColor Green
Write-Host "1. Upload file CSR sau len AppGallery Connect -> Certificates -> New (Debug):"
Write-Host "   $csrFile"
Write-Host "2. Tai file .cer ve, luu thanh:"
Write-Host "   $outDir\mykey-debug.cer"
Write-Host "3. Them UDID Watch GT 4 vao Devices (Sports watch), tao app package 'com.vietwatchnav.watch',"
Write-Host "   tao Debug Profile va tai file .p7b luu thanh:"
Write-Host "   $profilesDir\com.vietwatchnav.watch.p7b"
Write-Host "4. Mat khau keystore da duoc luu tai (KHONG chia se file nay):"
Write-Host "   $pwdFile"
