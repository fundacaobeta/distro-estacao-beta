// Painel web do build sem ee/: abre /login e entra pelo SSO SAML (Keycloak) num Chrome real, sem interface.
// Uso: NODE_PATH=<pasta com puppeteer-core> node testar-painel.mjs <arquivo-da-senha-do-auditor> [saida-png]
// Requer o Google Chrome do macOS (ajuste CHROME). A PoC instala puppeteer-core fora do repositório (npm i puppeteer-core em /tmp).
import { createRequire } from "node:module";
import fs from "node:fs";
const require = createRequire(process.cwd() + "/");
const puppeteer = require("puppeteer-core");
const senha = fs.readFileSync(process.argv[2], "utf8").trim();
const png = process.argv[3] || "painel";
const CHROME = process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const navegador = await puppeteer.launch({ executablePath: CHROME, headless: true, ignoreHTTPSErrors: true, args: ["--no-sandbox", "--ignore-certificate-errors"] });
const pagina = await navegador.newPage();
await pagina.setViewport({ width: 1366, height: 800 });
await pagina.setRequestInterception(true);
// o Fleet manda o navegador para o nome interno do Keycloak; no Mac ele responde em localhost:8413
pagina.on("request", (r) => {
  const u = r.url();
  if (u.startsWith("http://beta-control-keycloak:8080")) r.continue({ url: u.replace("http://beta-control-keycloak:8080", "http://localhost:8413") });
  else r.continue();
});
const erros = [];
if (process.env.DEPURAR) { pagina.on("requestfailed", (r) => console.log("  xx", r.url(), r.failure()?.errorText)); pagina.on("console", (m) => console.log("  js:", m.text().slice(0, 200))); }
if (process.env.DEPURAR) pagina.on("response", (r) => { if (r.url().includes("localhost:8412") && !r.url().includes("/assets/")) console.log("  <-", r.status(), r.request().method(), r.url(), r.headers()["location"] || "", (r.headers()["set-cookie"] || "").split("\n").join(" | ").replace(/=[^;]{8,}/g, "=…")); });
pagina.on("pageerror", (e) => erros.push(String(e)));
await pagina.goto((process.env.BASE || "http://localhost:8412") + "/login", { waitUntil: "networkidle0" });
await pagina.screenshot({ path: `${png}-1-login.png` });
const botao = await pagina.waitForSelector("xpath/.//button[contains(., 'SSO')]", { timeout: 20000 });
console.log("1 /login abriu; botão SSO:", (await botao.evaluate((e) => e.innerText)).trim());
await Promise.all([pagina.waitForNavigation({ waitUntil: "networkidle0" }), botao.click()]);
console.log("2 redirecionado ao IdP:", new URL(pagina.url()).origin);
await pagina.type("#username", "auditor");
await pagina.type("#password", senha);
await Promise.all([pagina.waitForNavigation({ waitUntil: "networkidle0" }), pagina.click("#kc-login")]);
await pagina.waitForSelector("xpath/.//*[contains(., 'Hosts')]", { timeout: 20000 }).catch(async (e) => { console.log("cookies:", (await pagina.cookies()).map((c) => c.name + (c.secure ? "[S]" : "")).join(","), "localStorage:", await pagina.evaluate(() => Object.keys(localStorage).join(","))); console.log("URL:", pagina.url(), (await pagina.evaluate(() => document.body.innerText)).slice(0, 400)); await pagina.screenshot({ path: `${png}-erro.png` }); throw e; });
await new Promise((r) => setTimeout(r, 3000));
console.log("3 de volta ao Fleet:", pagina.url());
const texto = await pagina.evaluate(() => document.body.innerText);
console.log("4 menu e conteúdo:", /Hosts/.test(texto) ? "Hosts" : "?", /Reports/.test(texto) ? "Reports" : "", /Policies/.test(texto) ? "Policies" : "");
await pagina.screenshot({ path: `${png}-2-dashboard.png` });
await pagina.goto((process.env.BASE || "http://localhost:8412") + "/hosts/manage", { waitUntil: "networkidle0" });
await new Promise((r) => setTimeout(r, 2000));
const hosts = await pagina.evaluate(() => document.body.innerText);
console.log("5 lista de hosts mostra as estações:", ["beta-control-est-debian-1", "beta-control-est-fedora-1", "beta-control-est-semee-1"].filter((h) => hosts.includes(h)).join(", "));
await pagina.screenshot({ path: `${png}-3-hosts.png` });
console.log("erros de JavaScript na página:", erros.length);
await navegador.close();
