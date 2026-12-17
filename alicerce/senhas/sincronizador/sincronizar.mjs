// Prototipo: sincroniza grupos sec-* do Keycloak com colecoes de uma organizacao do Vaultwarden.
// Regra: grupo "sec-x" <-> colecao com externalId "sec-x". Membros da colecao = membros do grupo
// que ja estao na organizacao. Quem esta no grupo e nao esta na organizacao e convidado.
// Nunca remove ninguem da organizacao, nunca confirma membro (a confirmacao confere a chave e fica com um
// administrador), nunca apaga colecao e nao mexe em quem tem acesso total (dono/admin).
// Padrao: simulacao (so imprime o plano). Com --aplicar, executa.
//
// Variaveis: VW_URL, VW_EMAIL, VW_SENHA (administrador da organizacao), VW_ORG (id da organizacao),
//   KC_URL, KC_REALM, KC_CLIENTE, KC_SEGREDO (cliente com conta de servico e papeis view-users e query-groups
//   do realm-management), PREFIXO (padrao "sec-").
// Uso: node sincronizar.mjs [--aplicar]
import crypto from "node:crypto";
import { usarServidor, login, req, json, encAes } from "../lab/api.mjs";

const env = (k, d) => process.env[k] ?? d ?? (() => { throw new Error(`falta ${k}`); })();
const APLICAR = process.argv.includes("--aplicar");
const PREFIXO = env("PREFIXO", "sec-");
const ORG = env("VW_ORG");
const KC = `${env("KC_URL")}/admin/realms/${env("KC_REALM")}`;

async function kc() {
  const r = await fetch(`${env("KC_URL")}/realms/${env("KC_REALM")}/protocol/openid-connect/token`, {
    method: "POST", headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "client_credentials", client_id: env("KC_CLIENTE"), client_secret: env("KC_SEGREDO") }) });
  if (!r.ok) throw new Error(`Keycloak token -> ${r.status}`);
  const h = { authorization: `Bearer ${(await r.json()).access_token}` };
  const get = async (p) => { const x = await fetch(KC + p, { headers: h }); if (!x.ok) throw new Error(`Keycloak ${p} -> ${x.status}`); return x.json(); };
  const grupos = (await get(`/groups?search=${encodeURIComponent(PREFIXO)}&briefRepresentation=true&max=1000`))
    .filter((g) => g.name.startsWith(PREFIXO));
  const mapa = new Map();
  for (const g of grupos) {
    const m = await get(`/groups/${g.id}/members?briefRepresentation=true&max=10000`);
    mapa.set(g.name, new Set(m.filter((u) => u.enabled !== false && u.email).map((u) => u.email.toLowerCase())));
  }
  return mapa;
}

async function main() {
  const desejado = await kc();
  usarServidor(env("VW_URL"));
  const u = await login(env("VW_EMAIL"), env("VW_SENHA"));
  const api = (p, corpo, metodo) => req(`/api/organizations/${ORG}${p}`, corpo === undefined
    ? { headers: { authorization: `Bearer ${u.token}` } } : json(u.token, corpo, metodo));
  const membros = (await api("/users")).data; // id, email, status (0 convidado, 1 aceito, 2 confirmado), type
  const porEmail = new Map(membros.map((m) => [m.email.toLowerCase(), m]));
  const acessoTotal = new Set(membros.filter((m) => m.type <= 1 || m.accessAll).map((m) => m.id)); // 0 dono, 1 admin
  const colecoes = (await api("/collections/details")).data;
  let chaveOrg;
  const plano = [];

  for (const [grupo, emails] of [...desejado].sort()) {
    let col = colecoes.find((c) => c.externalId === grupo);
    const quer = [...emails].filter((e) => porEmail.has(e)).map((e) => porEmail.get(e).id).sort();
    const convidar = [...emails].filter((e) => !porEmail.has(e)).sort();
    if (!col) {
      plano.push(`${grupo}: criar colecao (externalId=${grupo}) com ${quer.length} membro(s)`);
      if (APLICAR) {
        if (!chaveOrg) { // chave da organizacao: vem cifrada com a chave publica do administrador
          const org = (await req("/api/sync", { headers: { authorization: `Bearer ${u.token}` } })).profile.organizations.find((o) => o.id === ORG);
          chaveOrg = crypto.privateDecrypt({ key: u.privKey, padding: crypto.constants.RSA_PKCS1_OAEP_PADDING, oaepHash: "sha1" },
            Buffer.from(org.key.replace(/^4\./, ""), "base64"));
        }
        col = await api("/collections", { name: encAes(Buffer.from(grupo), chaveOrg), externalId: grupo, groups: [],
          users: quer.map((id) => ({ id, readOnly: false, hidePasswords: false, manage: false })) });
      }
    } else {
      const tem = col.users.filter((x) => !acessoTotal.has(x.id)).map((x) => x.id).sort();
      const entra = quer.filter((id) => !tem.includes(id));
      const sai = tem.filter((id) => !quer.includes(id));
      if (entra.length || sai.length) {
        const nome = (id) => membros.find((m) => m.id === id)?.email;
        plano.push(`${grupo}: entra [${entra.map(nome)}] sai [${sai.map(nome)}]`);
        // Mantem as permissoes de quem continua; quem entra recebe leitura e escrita sem gestao.
        const manter = col.users.filter((x) => !acessoTotal.has(x.id) && quer.includes(x.id))
          .map(({ id, readOnly, hidePasswords, manage }) => ({ id, readOnly, hidePasswords, manage }));
        const novos = entra.map((id) => ({ id, readOnly: false, hidePasswords: false, manage: false }));
        if (APLICAR) await api(`/collections/${col.id}`, { name: col.name, externalId: grupo, groups: col.groups || [], users: [...manter, ...novos] }, "PUT");
      }
    }
    for (const e of convidar) {
      plano.push(`${grupo}: convidar ${e} (confirmacao fica com um administrador)`);
      if (APLICAR) await api("/users/invite", { emails: [e], type: 2, accessAll: false, groups: [],
        collections: [{ id: col.id, readOnly: false, hidePasswords: false, manage: false }] });
    }
  }
  for (const c of colecoes.filter((c) => c.externalId?.startsWith(PREFIXO) && !desejado.has(c.externalId)))
    plano.push(`${c.externalId}: grupo sumiu do Keycloak; colecao mantida (revisao manual)`);
  if (process.argv.includes("--estado")) { // estado depois da execucao, para conferencia
    const agora = (await api("/users")).data;
    const nome = (id) => agora.find((m) => m.id === id)?.email;
    const depois = (await api("/collections/details")).data.filter((c) => c.externalId?.startsWith(PREFIXO));
    const estado = {};
    for (const c of depois) estado[c.externalId] = c.users.filter((x) => !acessoTotal.has(x.id)).map((x) => nome(x.id)).sort();
    console.log(JSON.stringify({ estado }));
  }
  console.log(JSON.stringify({ modo: APLICAR ? "aplicar" : "simulacao", grupos: desejado.size, acoes: plano }, null, 1));
}

main().catch((e) => { console.error("erro:", e.message); process.exit(1); });
