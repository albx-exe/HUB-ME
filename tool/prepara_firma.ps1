# Crea la chiave di firma fissa e copia negli appunti il valore da incollare nel
# Secret KEYSTORE_BASE64 di GitHub. La password la scrivi tu e non viene salvata.
# La chiave finisce in Documenti\hub-me-firma: conservane una copia.
$ErrorActionPreference = 'Stop'

$keytool = 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
$folder = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'hub-me-firma'
$keystore = Join-Path $folder 'hubme.jks'

New-Item -ItemType Directory -Force $folder | Out-Null

if (Test-Path $keystore) {
    Write-Host 'La chiave esiste gia: non viene sostituita.'
} else {
    Write-Host 'Scegli una password di almeno 6 caratteri, solo lettere e numeri.'
    & $keytool -genkeypair -keystore $keystore -alias hubme -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Hub-ME'
    if ($LASTEXITCODE -ne 0) { throw 'Chiave non creata.' }
}

Write-Host ''
Write-Host 'Riscrivi la password per leggere lo SHA-1, da usare in Google Cloud:'
& $keytool -list -v -keystore $keystore -alias hubme | Select-String 'SHA1'
if ($LASTEXITCODE -ne 0) { throw 'Password errata.' }

[Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore)) | Set-Clipboard
Write-Host ''
Write-Host 'Fatto. Incolla ora (Ctrl+V) nel Secret KEYSTORE_BASE64 su GitHub.'
Write-Host 'Non incollarlo in chat. La password va nel Secret KEYSTORE_PASSWORD.'
