# Sirve esta carpeta en http://localhost:8080/ (necesario para iniciar sesion con monday)
# y hace de puente seguro con monday.com (OAuth 2.1 + PKCE): el Client secret y los tokens
# viven aqui, cifrados con DPAPI (solo tu usuario de Windows puede leerlos); el navegador nunca los ve.
# Uso: clic derecho -> "Ejecutar con PowerShell", o:  powershell -ExecutionPolicy Bypass -File servir.ps1
param([int]$Port = 8080, [switch]$NoBrowser)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = $PSScriptRoot
$cfgFile = Join-Path $root "monday-config.json"   # Client ID + secret cifrado (lo crea configurar-monday.ps1)
$tokFile = Join-Path $root "monday-tokens.json"   # access/refresh token cifrados
$origin = "http://localhost:$Port"
$redirect = "$origin/monday/callback"
$types = @{ ".html" = "text/html; charset=utf-8"; ".js" = "text/javascript; charset=utf-8"; ".md" = "text/plain; charset=utf-8"; ".png" = "image/png" }
$pending = @{}   # state -> code_verifier de los inicios de sesion en curso

# ── Utilidades ───────────────────────────────────────────────────────────────
function Protect([string]$s) { ConvertTo-SecureString $s -AsPlainText -Force | ConvertFrom-SecureString }
function Unprotect([string]$e) {
  $b = [Runtime.InteropServices.Marshal]::SecureStringToBSTR((ConvertTo-SecureString $e))
  try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($b) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($b) }
}
function B64Url([byte[]]$b) { [Convert]::ToBase64String($b).TrimEnd('=').Replace('+', '-').Replace('/', '_') }
function RandB64Url([int]$n) {
  $b = New-Object byte[] $n
  $g = New-Object Security.Cryptography.RNGCryptoServiceProvider; $g.GetBytes($b); $g.Dispose()
  B64Url $b
}
function Get-Cfg { if (Test-Path $cfgFile) { Get-Content $cfgFile -Raw | ConvertFrom-Json } }
function Get-Url($cfg, [string]$name, [string]$default) { if ($cfg.$name) { [string]$cfg.$name } else { $default } }
function Get-Tokens { if (Test-Path $tokFile) { Get-Content $tokFile -Raw | ConvertFrom-Json } }
function Now-Ms { [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() }
function Esc([string]$s) { [Net.WebUtility]::HtmlEncode($s) }

function Send($c, [int]$status, [string]$type, [string]$text) {
  $bytes = [Text.Encoding]::UTF8.GetBytes($text)
  $c.Response.StatusCode = $status
  $c.Response.ContentType = $type
  $c.Response.OutputStream.Write($bytes, 0, $bytes.Length)
}
function Send-Json($c, [int]$status, $obj) { Send $c $status "application/json; charset=utf-8" ($obj | ConvertTo-Json -Compress) }
function Page($c, [string]$title, [string]$msg) {
  Send $c 200 "text/html; charset=utf-8" "<!doctype html><meta charset=utf-8><title>$(Esc $title)</title><body style='font:16px Segoe UI,sans-serif;max-width:560px;margin:60px auto'><h2>$(Esc $title)</h2><p>$(Esc $msg)</p><p><a href='/index.html'>Volver al dashboard</a></p>"
}
function Read-Body($c) { $r = New-Object IO.StreamReader($c.Request.InputStream, [Text.Encoding]::UTF8); try { $r.ReadToEnd() } finally { $r.Dispose() } }

# Respuesta de error HTTP de Invoke-*: devuelve codigo y texto
function Http-Error($err) {
  $resp = $err.Exception.Response
  if (-not $resp) { return @{ status = 0; text = $err.Exception.Message } }
  $txt = ""
  try { $sr = New-Object IO.StreamReader($resp.GetResponseStream()); $txt = $sr.ReadToEnd(); $sr.Dispose() } catch {}
  @{ status = [int]$resp.StatusCode; text = $txt }
}

# ── OAuth con monday ─────────────────────────────────────────────────────────
function Token-Request($cfg, [hashtable]$p) {
  $body = @{ client_id = $cfg.clientId; client_secret = (Unprotect $cfg.secret) } + $p
  Invoke-RestMethod -Method Post -Uri (Get-Url $cfg "tokenUrl" "https://auth.monday.com/oauth_ms/oauth/token") -Body $body -ContentType "application/x-www-form-urlencoded" -TimeoutSec 30
}
# Guarda el par de tokens ANTES de usar el access token nuevo (el refresh token rota y es de un solo uso).
function Save-Tokens($r) {
  $prev = Get-Tokens
  $refresh = if ($r.refresh_token) { [string]$r.refresh_token } elseif ($prev -and $prev.refresh) { Unprotect $prev.refresh } else { "" }
  $secs = if ($r.expires_in) { [int64]$r.expires_in } else { 3600 }
  @{ access = (Protect ([string]$r.access_token)); refresh = $(if ($refresh) { Protect $refresh } else { "" }); expiresAt = ((Now-Ms) + $secs * 1000) } |
    ConvertTo-Json | Set-Content $tokFile -Encoding UTF8
}
# Devuelve un access token vigente (renueva 5 min antes de caducar) o $null si hay que iniciar sesion de nuevo.
function Get-Access($cfg, [switch]$Force) {
  $t = Get-Tokens
  if (-not $t) { return $null }
  if ($Force -or (Now-Ms) -ge ([int64]$t.expiresAt - 300000)) {
    if (-not $t.refresh) { Remove-Item $tokFile -Force -ErrorAction SilentlyContinue; return $null }
    try { Save-Tokens (Token-Request $cfg @{ grant_type = "refresh_token"; refresh_token = (Unprotect $t.refresh) }) }
    catch {
      $e = Http-Error $_
      if ($e.status -ge 400 -and $e.status -lt 500) { Remove-Item $tokFile -Force -ErrorAction SilentlyContinue; return $null }  # invalid_grant / invalid_client: nuevo inicio de sesion, sin bucles
      throw
    }
    $t = Get-Tokens
  }
  Unprotect $t.access
}
function Invoke-Monday($cfg, [string]$access, [string]$body, [string]$ver) {
  try {
    $r = Invoke-WebRequest -Method Post -Uri (Get-Url $cfg "apiUrl" "https://api.monday.com/v2") -UseBasicParsing -TimeoutSec 60 `
      -Headers @{ Authorization = "Bearer $access"; "API-Version" = $ver } -ContentType "application/json" -Body ([Text.Encoding]::UTF8.GetBytes($body))
    @{ status = [int]$r.StatusCode; text = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) }
  } catch { Http-Error $_ }
}

function Handle-Monday($c, [string]$path) {
  $req = $c.Request
  $cfg = Get-Cfg
  switch ($path) {
    "/monday/status" {
      Send-Json $c 200 @{ configured = [bool]$cfg; signedIn = [bool](Test-Path $tokFile) }
    }
    "/monday/login" {
      if (-not $cfg) { Page $c "monday sin configurar" "Ejecuta configurar-monday.ps1 para guardar el Client ID y el secret."; return }
      $verifier = RandB64Url 48; $state = RandB64Url 16
      $pending[$state] = $verifier
      $challenge = B64Url ([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::ASCII.GetBytes($verifier)))
      $q = [ordered]@{ client_id = $cfg.clientId; redirect_uri = $redirect; state = $state; code_challenge = $challenge; code_challenge_method = "S256" }
      if ($cfg.scope) { $q["scope"] = $cfg.scope }
      $qs = ($q.GetEnumerator() | ForEach-Object { $_.Key + "=" + [Uri]::EscapeDataString([string]$_.Value) }) -join "&"
      $c.Response.StatusCode = 302
      $c.Response.RedirectLocation = (Get-Url $cfg "authUrl" "https://auth.monday.com/oauth2/authorize") + "?" + $qs
    }
    "/monday/callback" {
      $qs = [Web.HttpUtility]::ParseQueryString($req.Url.Query)
      $state = $qs["state"]
      if (-not $state -or -not $pending.ContainsKey($state)) { Page $c "No se pudo iniciar sesion" "El estado de la solicitud no coincide. Vuelve a iniciar sesion desde el dashboard."; return }
      $verifier = $pending[$state]; $pending.Remove($state)
      if ($qs["error"]) { Page $c "monday no autorizo el acceso" ([string]$qs["error"] + " " + [string]$qs["error_description"]); return }
      try {
        Save-Tokens (Token-Request $cfg @{ grant_type = "authorization_code"; code = $qs["code"]; redirect_uri = $redirect; code_verifier = $verifier })
      } catch {
        $e = Http-Error $_
        Page $c "No se pudo completar el inicio de sesion" ("HTTP " + $e.status + " " + $e.text); return
      }
      $c.Response.StatusCode = 302
      $c.Response.RedirectLocation = "/index.html?monday=ok"
    }
    "/monday/graphql" {
      if ($req.HttpMethod -ne "POST" -or $req.Headers["Origin"] -ne $origin) { Send-Json $c 403 @{ errors = @(@{ message = "Origen no permitido" }) }; return }
      $body = Read-Body $c
      $ver = if ($req.Headers["API-Version"]) { $req.Headers["API-Version"] } else { "2024-01" }
      $access = if ($cfg) { Get-Access $cfg } else { $null }
      if (-not $access) { Send-Json $c 401 @{ errors = @(@{ message = "Sesion de monday no iniciada" }) }; return }
      $res = Invoke-Monday $cfg $access $body $ver
      if ($res.status -eq 401) {   # token invalido: renovar una vez y reintentar una vez
        $access = Get-Access $cfg -Force
        if (-not $access) { Send-Json $c 401 @{ errors = @(@{ message = "Sesion de monday expirada" }) }; return }
        $res = Invoke-Monday $cfg $access $body $ver
      }
      Send $c $(if ($res.status -gt 0) { $res.status } else { 502 }) "application/json; charset=utf-8" $res.text   # 403 se devuelve tal cual (permisos), sin renovar
    }
    "/monday/logout" {
      if ($req.HttpMethod -ne "POST" -or $req.Headers["Origin"] -ne $origin) { Send-Json $c 403 @{ errors = @(@{ message = "Origen no permitido" }) }; return }
      $t = Get-Tokens
      if ($cfg -and $t -and $t.refresh) {
        try { Invoke-RestMethod -Method Post -Uri (Get-Url $cfg "revokeUrl" "https://auth.monday.com/oauth_ms/oauth/revoke") -TimeoutSec 20 -ContentType "application/x-www-form-urlencoded" `
          -Body @{ token = (Unprotect $t.refresh); token_type_hint = "refresh_token"; client_id = $cfg.clientId; client_secret = (Unprotect $cfg.secret) } | Out-Null } catch {}
      }
      Remove-Item $tokFile -Force -ErrorAction SilentlyContinue
      Send-Json $c 200 @{ signedIn = $false }
    }
    default { $c.Response.StatusCode = 404 }
  }
}

# ── Servidor ─────────────────────────────────────────────────────────────────
$l = New-Object System.Net.HttpListener
$l.Prefixes.Add("$origin/")
$l.Start()
Write-Host "Dashboard BMR en  $origin/index.html   (Ctrl+C para detener)"
if (Test-Path $cfgFile) { Write-Host "monday: configurado. Redirect URL registrada en la app debe ser  $redirect" }
else { Write-Host "monday: sin configurar (opcional). Para usarlo con inicio de sesion ejecuta configurar-monday.ps1" }
if (-not $NoBrowser) { Start-Process "$origin/index.html" }

try {
  while ($l.IsListening) {
    $c = $l.GetContext()
    try {
      $abs = $c.Request.Url.AbsolutePath
      if ($abs.StartsWith("/monday/")) { Handle-Monday $c $abs }
      else {
        $rel = [Uri]::UnescapeDataString($abs).TrimStart("/")
        if ($rel -eq "") { $rel = "index.html" }
        $path = [IO.Path]::GetFullPath((Join-Path $root $rel))
        $name = [IO.Path]::GetFileName($path)
        # nunca se sirven la configuracion ni los tokens de monday
        if ($path.StartsWith($root + "\") -and $name -notlike "monday-*" -and (Test-Path $path -PathType Leaf)) {
          $ext = [IO.Path]::GetExtension($path).ToLower()
          $c.Response.ContentType = if ($types.ContainsKey($ext)) { $types[$ext] } else { "application/octet-stream" }
          $bytes = [IO.File]::ReadAllBytes($path)
          $c.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        } else {
          $c.Response.StatusCode = 404
        }
      }
    } catch {
      try { Send $c 500 "text/plain; charset=utf-8" ("Error interno: " + $_.Exception.Message) } catch {}
    } finally {
      try { $c.Response.Close() } catch {}
    }
  }
} finally { $l.Stop() }
