// Fluxo OIDC (codigo + PKCE) do cliente web do Bitwarden contra Vaultwarden + Keycloak, sem navegador.
// Uso: node sso.mjs <vw-url> <usuario-keycloak> <senha-keycloak>. Imprime so fatos (sem tokens).
import crypto from "node:crypto";
const [vw, usuario, senha] = process.argv.slice(2);
const jar = {};
const guarda = (u, r) => { const h = new URL(u).host; jar[h] ??= {};
  for (const c of r.headers.getSetCookie()) { const [kv] = c.split(";"); const i = kv.indexOf("="); jar[h][kv.slice(0, i)] = kv.slice(i + 1); } };
const cookie = (u) => Object.entries(jar[new URL(u).host] || {}).map(([k, v]) => `${k}=${v}`).join("; ");
async function get(u, o = {}) { const r = await fetch(u, { redirect: "manual", ...o, headers: { cookie: cookie(u), ...(o.headers || {}) } }); guarda(u, r); return r; }
const b64u = (b) => Buffer.from(b).toString("base64url");
const verifier = b64u(crypto.randomBytes(32));
const challenge = b64u(crypto.createHash("sha256").update(verifier).digest());
const redirect = `${vw}/sso-connector.html`;
const state = b64u(crypto.randomBytes(8)) + "_beta";

let r = await get(`${vw}/identity/connect/authorize?` + new URLSearchParams({ client_id: "web", redirect_uri: redirect,
  response_type: "code", scope: "api offline_access", state, code_challenge: challenge, code_challenge_method: "S256", response_mode: "query" }));
console.log("1. /authorize ->", r.status, "redirect para o IdP:", new URL(r.headers.get("location")).origin);
r = await get(r.headers.get("location"));
const html = await r.text();
const acao = html.match(/action="([^"]+)"/)?.[1]?.replaceAll("&amp;", "&");
if (!acao) { console.log("sem formulario de login do Keycloak:", r.status); process.exit(1); }
console.log("2. pagina de login do Keycloak:", r.status);
r = await get(acao, { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" },
  body: new URLSearchParams({ username: usuario, password: senha, credentialId: "" }) });
const volta = r.headers.get("location");
console.log("3. login no Keycloak ->", r.status, "volta para:", volta && new URL(volta).pathname);
if (!volta) { console.log("falha no login"); process.exit(1); }
r = await get(volta);
const fim = r.headers.get("location");
console.log("4. /oidc-signin ->", r.status, fim && fim.startsWith(redirect) ? "redireciona ao cliente com code" : `inesperado: ${fim} ${(await r.text()).slice(0, 200)}`);
const code = new URL(fim).searchParams.get("code");
const t = await fetch(`${vw}/identity/connect/token`, { method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" },
  body: new URLSearchParams({ grant_type: "authorization_code", scope: "api offline_access", code, code_verifier: verifier, redirect_uri: redirect, client_id: "web",
    deviceType: "9", deviceName: "beta-lab", deviceIdentifier: crypto.randomUUID() }) });
const corpo = await t.text(); let j = {}; try { j = JSON.parse(corpo); } catch { console.log("   resposta:", corpo.slice(0, 200)); }
console.log("5. /connect/token ->", t.status, "campos:", Object.keys(j).filter((k) => /token|Key|Kdf|Master/i.test(k)).join(","));
console.log("   access_token presente:", !!j.access_token, "| Key (chave do cofre) presente:", !!j.Key, "| erro:", j.error_description || j.ErrorModel?.Message || j.message || "-");
if (j.access_token) {
  const p = JSON.parse(Buffer.from(j.access_token.split(".")[1], "base64url"));
  console.log("   claims do token do Vaultwarden: email=" + p.email + " amr=" + JSON.stringify(p.amr));
}
