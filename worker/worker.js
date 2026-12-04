// Cloudflare Worker: puente OAuth 2.1 (PKCE) entre el dashboard BMR (GitHub Pages) y monday.com.
// Hace lo mismo que servir.ps1, pero en la nube, para que el dashboard funcione desde un link público.
//
// Configuración (Workers > tu worker > Settings > Variables and secrets / Bindings):
//   CLIENT_ID       (variable)  Client ID de la app de monday
//   CLIENT_SECRET   (secret)    Client secret de la app de monday
//   ALLOWED_ORIGIN  (variable)  Origen de la página, sin "/" final. Ej.: https://usuario.github.io
//   SCOPE           (variable, opcional) scopes separados por espacio
//   SESSIONS        (KV namespace binding) guarda tokens y logins en curso
//
// El navegador solo guarda un id de sesión aleatorio; el secret y los tokens de monday nunca salen del Worker.

const AUTH_URL = "https://auth.monday.com/oauth2/authorize";
const TOKEN_URL = "https://auth.monday.com/oauth_ms/oauth/token";
const REVOKE_URL = "https://auth.monday.com/oauth_ms/oauth/revoke";
const API_URL = "https://api.monday.com/v2";
const DEFAULT_SCOPE = "me:read boards:read boards:write items:read items:write updates:read updates:write users:read";
const SESSION_TTL = 60 * 60 * 24 * 30; // 30 días sin uso
const PENDING_TTL = 600;               // 10 min para completar el login

const b64url = bytes => btoa(String.fromCharCode(...new Uint8Array(bytes))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const rand = n => b64url(crypto.getRandomValues(new Uint8Array(n)));
const esc = s => String(s ?? "").replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
const SID_RE = /^[A-Za-z0-9_-]{32,}$/;

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    const cors = {
      "Access-Control-Allow-Origin": env.ALLOWED_ORIGIN,
      "Access-Control-Allow-Headers": "Content-Type, API-Version, Authorization",
      "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
      "Vary": "Origin"
    };
    const json = (obj, status = 200) => new Response(JSON.stringify(obj), { status, headers: { ...cors, "Content-Type": "application/json; charset=utf-8" } });
    const page = (title, msg) => new Response(
      `<!doctype html><meta charset=utf-8><title>${esc(title)}</title><body style="font:16px Segoe UI,sans-serif;max-width:560px;margin:60px auto"><h2>${esc(title)}</h2><p>${esc(msg)}</p><p><a href="${esc(env.ALLOWED_ORIGIN)}">Volver al dashboard</a></p>`,
      { status: 200, headers: { "Content-Type": "text/html; charset=utf-8" } });

    if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors });

    try {
      const redirectUri = url.origin + "/monday/callback";
      const configured = !!(env.CLIENT_ID && env.CLIENT_SECRET && env.ALLOWED_ORIGIN && env.SESSIONS);

      if (url.pathname === "/monday/status") {
        const sid = sidOf(req);
        return json({ configured, signedIn: !!(sid && await env.SESSIONS.get("s:" + sid)) });
      }

      if (url.pathname === "/monday/login") {
        if (!configured) return page("monday sin configurar", "Faltan CLIENT_ID, CLIENT_SECRET, ALLOWED_ORIGIN o el KV SESSIONS en el Worker.");
        const ret = url.searchParams.get("return") || "";
        let retOk = false;
        try { retOk = new URL(ret).origin === env.ALLOWED_ORIGIN; } catch (e) {}
        if (!retOk) return page("Origen no permitido", "La página de retorno no coincide con ALLOWED_ORIGIN.");
        const verifier = rand(48), state = rand(16);
        await env.SESSIONS.put("p:" + state, JSON.stringify({ verifier, ret }), { expirationTtl: PENDING_TTL });
        const challenge = b64url(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(verifier)));
        const q = new URLSearchParams({
          client_id: env.CLIENT_ID, redirect_uri: redirectUri, state,
          code_challenge: challenge, code_challenge_method: "S256", scope: env.SCOPE || DEFAULT_SCOPE
        });
        return Response.redirect(AUTH_URL + "?" + q, 302);
      }

      if (url.pathname === "/monday/callback") {
        const state = url.searchParams.get("state") || "";
        const p = state && await env.SESSIONS.get("p:" + state, "json");
        if (!p) return page("No se pudo iniciar sesión", "El estado de la solicitud no coincide o expiró. Vuelve a iniciar sesión desde el dashboard.");
        await env.SESSIONS.delete("p:" + state);
        const err = url.searchParams.get("error");
        if (err) return page("monday no autorizó el acceso", err + " " + (url.searchParams.get("error_description") || ""));
        const r = await tokenRequest(env, { grant_type: "authorization_code", code: url.searchParams.get("code") || "", redirect_uri: redirectUri, code_verifier: p.verifier });
        if (!r.ok) return page("No se pudo completar el inicio de sesión", "HTTP " + r.status + " " + r.text);
        const sid = rand(32);
        await saveTokens(env, sid, r.data, null);
        return Response.redirect(p.ret + "#session=" + sid, 302);
      }

      if (url.pathname === "/monday/graphql") {
        if (req.method !== "POST" || req.headers.get("Origin") !== env.ALLOWED_ORIGIN) return json({ errors: [{ message: "Origen no permitido" }] }, 403);
        const sid = sidOf(req);
        let access = configured && sid ? await getAccess(env, sid) : null;
        if (!access) return json({ errors: [{ message: "Sesión de monday no iniciada" }] }, 401);
        const body = await req.text();
        const ver = req.headers.get("API-Version") || "2024-01";
        let res = await callMonday(access, body, ver);
        if (res.status === 401) { // token inválido: renovar una vez y reintentar una vez
          access = await getAccess(env, sid, true);
          if (!access) return json({ errors: [{ message: "Sesión de monday expirada" }] }, 401);
          res = await callMonday(access, body, ver);
        }
        return new Response(res.text, { status: res.status || 502, headers: { ...cors, "Content-Type": "application/json; charset=utf-8" } });
      }

      if (url.pathname === "/monday/logout") {
        if (req.method !== "POST" || req.headers.get("Origin") !== env.ALLOWED_ORIGIN) return json({ errors: [{ message: "Origen no permitido" }] }, 403);
        const sid = sidOf(req);
        const t = sid && await env.SESSIONS.get("s:" + sid, "json");
        if (t && t.refresh) {
          try {
            await fetch(REVOKE_URL, { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
              body: new URLSearchParams({ token: t.refresh, token_type_hint: "refresh_token", client_id: env.CLIENT_ID, client_secret: env.CLIENT_SECRET }) });
          } catch (e) {}
        }
        if (sid) await env.SESSIONS.delete("s:" + sid);
        return json({ signedIn: false });
      }

      return new Response("Not found", { status: 404, headers: cors });
    } catch (e) {
      return json({ errors: [{ message: "Error interno: " + e.message }] }, 500);
    }
  }
};

function sidOf(req) {
  const m = /^Bearer\s+(\S+)$/.exec(req.headers.get("Authorization") || "");
  return m && SID_RE.test(m[1]) ? m[1] : null;
}

async function tokenRequest(env, params) {
  const r = await fetch(TOKEN_URL, {
    method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ client_id: env.CLIENT_ID, client_secret: env.CLIENT_SECRET, ...params })
  });
  const text = await r.text();
  let data = null; try { data = JSON.parse(text); } catch (e) {}
  return { ok: r.ok && !!data, status: r.status, text, data };
}

// Guarda el par de tokens ANTES de usar el access token nuevo (el refresh token rota y es de un solo uso).
async function saveTokens(env, sid, r, prev) {
  const refresh = r.refresh_token || (prev && prev.refresh) || "";
  const secs = r.expires_in ? Number(r.expires_in) : 3600;
  await env.SESSIONS.put("s:" + sid, JSON.stringify({ access: r.access_token, refresh, expiresAt: Date.now() + secs * 1000 }), { expirationTtl: SESSION_TTL });
}

// Devuelve un access token vigente (renueva 5 min antes de caducar) o null si hay que iniciar sesión de nuevo.
async function getAccess(env, sid, force) {
  const t = await env.SESSIONS.get("s:" + sid, "json");
  if (!t) return null;
  if (!force && Date.now() < t.expiresAt - 300000) return t.access;
  if (!t.refresh) { await env.SESSIONS.delete("s:" + sid); return null; }
  const r = await tokenRequest(env, { grant_type: "refresh_token", refresh_token: t.refresh });
  if (r.ok) { await saveTokens(env, sid, r.data, t); return r.data.access_token; }
  if (r.status >= 400 && r.status < 500) {
    // Puede que otra petición simultánea ya haya renovado (el refresh token es de un solo uso).
    const now = await env.SESSIONS.get("s:" + sid, "json");
    if (now && now.refresh !== t.refresh && Date.now() < now.expiresAt - 60000) return now.access;
    await env.SESSIONS.delete("s:" + sid);
    return null;
  }
  throw new Error("No se pudo renovar el token (HTTP " + r.status + ")");
}

async function callMonday(access, body, ver) {
  try {
    const r = await fetch(API_URL, { method: "POST", headers: { "Authorization": "Bearer " + access, "API-Version": ver, "Content-Type": "application/json" }, body });
    return { status: r.status, text: await r.text() };
  } catch (e) {
    return { status: 502, text: JSON.stringify({ errors: [{ message: e.message }] }) };
  }
}
