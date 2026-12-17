// Auxiliar de laboratorio: o `bw` nao registra conta, nao cria organizacao nem convida.
// Este script faz esses tres passos pela API, com a mesma criptografia do cliente web
// (PBKDF2-SHA256, HKDF, AES-256-CBC + HMAC, RSA-OAEP). Todo o resto usa o `bw` oficial.
// Uso: node api.mjs <url> registrar|criar-org|convidar ...   (CA de teste via NODE_EXTRA_CA_CERTS)
import crypto from "node:crypto";
import { pathToFileURL } from "node:url";

const b64 = (b) => Buffer.from(b).toString("base64");
// Tambem e importado como modulo por ../sincronizador/sincronizar.mjs (usarServidor + funcoes exportadas).
const principal = import.meta.url === pathToFileURL(process.argv[1] || "").href;
let [url, cmd, ...a] = principal ? process.argv.slice(2) : [];
export const usarServidor = (u) => { url = u; };
const ITER = 600000;

export function chaveMestra(email, senha) {
  const mk = crypto.pbkdf2Sync(senha, email.trim().toLowerCase(), ITER, 32, "sha256");
  const hash = crypto.pbkdf2Sync(mk, senha, 1, 32, "sha256");
  // HKDF-Expand puro (sem Extract): T(1) = HMAC(PRK, info || 0x01); 32 bytes cabem em um bloco.
  const expand = (info) => crypto.createHmac("sha256", mk).update(Buffer.concat([Buffer.from(info), Buffer.from([1])])).digest();
  const enc = expand("enc");
  const mac = expand("mac");
  return { hash: b64(hash), enc, mac };
}
export function encAes(dados, k /* 64 bytes */) {
  const iv = crypto.randomBytes(16);
  const c = crypto.createCipheriv("aes-256-cbc", k.subarray(0, 32), iv);
  const ct = Buffer.concat([c.update(dados), c.final()]);
  const mac = crypto.createHmac("sha256", k.subarray(32)).update(iv).update(ct).digest();
  return `2.${b64(iv)}|${b64(ct)}|${b64(mac)}`;
}
export function decAes(s, k) {
  const [iv, ct, mac] = s.slice(2).split("|").map((x) => Buffer.from(x, "base64"));
  const m = crypto.createHmac("sha256", k.subarray(32)).update(iv).update(ct).digest();
  if (!crypto.timingSafeEqual(m, mac)) throw new Error("MAC invalido");
  const d = crypto.createDecipheriv("aes-256-cbc", k.subarray(0, 32), iv);
  return Buffer.concat([d.update(ct), d.final()]);
}
const rsa = () => crypto.generateKeyPairSync("rsa", { modulusLength: 2048 });
const pub = (p) => p.export({ type: "spki", format: "der" });
const priv = (p) => p.export({ type: "pkcs8", format: "der" });

export async function req(path, opts = {}) {
  const r = await fetch(url + path, opts);
  const t = await r.text();
  if (!r.ok) throw new Error(`${opts.method || "GET"} ${path} -> ${r.status} ${t.slice(0, 300)}`);
  if (!t) return {};
  try { return JSON.parse(t); } catch { return t; }
}
export const json = (token, body, method = "POST") => ({
  method,
  headers: { "content-type": "application/json", ...(token ? { authorization: `Bearer ${token}` } : {}) },
  body: JSON.stringify(body),
});

export async function login(email, senha) {
  const m = chaveMestra(email, senha);
  const f = new URLSearchParams({
    grant_type: "password", username: email, password: m.hash, scope: "api offline_access",
    client_id: "cli", deviceType: "8", deviceName: "beta-lab", deviceIdentifier: crypto.randomUUID(),
  });
  const t = await req("/identity/connect/token", {
    method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" }, body: f,
  });
  const userKey = decAes(t.Key, Buffer.concat([m.enc, m.mac]));
  const privKey = crypto.createPrivateKey({ key: decAes(t.PrivateKey, userKey), format: "der", type: "pkcs8" });
  return { token: t.access_token, userKey, privKey };
}

if (!principal) {
  // modulo: nada a executar
} else if (cmd === "registrar") {
  const [email, senha] = a;
  const m = chaveMestra(email, senha);
  const userKey = crypto.randomBytes(64);
  const par = rsa();
  const tok = await req("/identity/accounts/register/send-verification-email",
    json(null, { email, name: email.split("@")[0], receiveMarketingEmails: false }));
  await req("/identity/accounts/register/finish", json(null, {
    email, emailVerificationToken: typeof tok === "string" ? tok : tok.token, masterPasswordHash: m.hash, masterPasswordHint: null,
    key: encAes(userKey, Buffer.concat([m.enc, m.mac])),
    keys: { publicKey: b64(pub(par.publicKey)), encryptedPrivateKey: encAes(priv(par.privateKey), userKey) },
    kdf: 0, kdfIterations: ITER,
  }));
  console.log(JSON.stringify({ registrado: email }));
} else if (cmd === "criar-org") {
  const [email, senha, nome, colecao] = a;
  const u = await login(email, senha);
  const orgKey = crypto.randomBytes(64);
  const par = rsa();
  const upub = crypto.createPublicKey({ key: pub(crypto.createPublicKey(u.privKey)), format: "der", type: "spki" });
  const chaveOrg = "4." + b64(crypto.publicEncrypt(
    { key: upub, padding: crypto.constants.RSA_PKCS1_OAEP_PADDING, oaepHash: "sha1" }, orgKey));
  const o = await req("/api/organizations", json(u.token, {
    name: nome, billingEmail: email, planType: 0, key: chaveOrg, collectionName: encAes(Buffer.from(colecao), orgKey),
    keys: { publicKey: b64(pub(par.publicKey)), encryptedPrivateKey: encAes(priv(par.privateKey), orgKey) },
  }));
  console.log(JSON.stringify({ orgId: o.id || o.Id }));
} else if (cmd === "convidar") {
  const [email, senha, orgId, convidado, colecaoId] = a;
  const u = await login(email, senha);
  await req(`/api/organizations/${orgId}/users/invite`, json(u.token, {
    emails: [convidado], type: 2, accessAll: false, groups: [],
    collections: colecaoId ? [{ id: colecaoId, readOnly: false, hidePasswords: false, manage: false }] : [],
  }));
  console.log(JSON.stringify({ convidado }));
} else {
  console.error("comando desconhecido");
  process.exit(2);
}
