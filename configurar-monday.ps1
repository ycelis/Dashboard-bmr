# Guarda el Client ID y el Client secret de tu app de monday (OAuth 2.1) para servir.ps1.
# El secret se pide aqui, en la consola (NO en el chat), y se guarda cifrado con DPAPI:
# solo tu usuario de Windows en este equipo puede descifrarlo.
# Uso: powershell -ExecutionPolicy Bypass -File configurar-monday.ps1
param([int]$Port = 8080)

$cfgFile = Join-Path $PSScriptRoot "monday-config.json"
$redirect = "http://localhost:$Port/monday/callback"
$defaultScope = "me:read boards:read boards:write items:read items:write updates:read updates:write users:read"

Write-Host ""
Write-Host "1) En monday: avatar > Developers > Create app > OAuth 2.1."
Write-Host "2) Scopes sugeridos:  $defaultScope"
Write-Host "3) Redirect URL (exacta, sin '/' al final):"
Write-Host "      $redirect" -ForegroundColor Cyan
Write-Host ""

$clientId = (Read-Host "Client ID").Trim()
if (-not $clientId) { Write-Host "Cancelado: falta el Client ID."; exit 1 }
$secret = Read-Host "Client secret (no se muestra)" -AsSecureString
if ($secret.Length -eq 0) { Write-Host "Cancelado: falta el Client secret."; exit 1 }
$scope = (Read-Host "Scopes [Enter = $defaultScope]").Trim()
if (-not $scope) { $scope = $defaultScope }

@{ clientId = $clientId; secret = ($secret | ConvertFrom-SecureString); scope = $scope } |
  ConvertTo-Json | Set-Content $cfgFile -Encoding UTF8

Write-Host ""
Write-Host "Listo. Guardado (secret cifrado) en monday-config.json." -ForegroundColor Green
Write-Host "Abre el dashboard con 'Abrir dashboard.cmd', ve a Configuracion, elige 'Monday (tablero)' y pulsa 'Iniciar sesion con monday'."
