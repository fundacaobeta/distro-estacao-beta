// Executa regras polkit (.rules) com um polkit simulado.
// Uso: node avalia_polkit.js ARQUIVO.rules... < '["acao.id", ...]'
// Saida (JSON): {acao: {aluno: RESULTADO, ti: RESULTADO}}; o resultado e o nome em polkit.Result.
const fs = require("fs");
const nomes = ["NO", "YES", "AUTH_SELF", "AUTH_SELF_KEEP", "AUTH_ADMIN", "AUTH_ADMIN_KEEP", "NOT_HANDLED"];
const Result = {};
nomes.forEach((n) => { Result[n] = n; });
const regras = [];
const polkit = { Result, log() {}, addRule(f) { regras.push(f); } };
for (const arq of process.argv.slice(2)) {
  new Function("polkit", fs.readFileSync(arq, "utf8"))(polkit);
}
function avalia(acao, grupos) {
  const subject = { user: "u", isInGroup: (g) => grupos.includes(g) };
  for (const r of regras) {
    const v = r({ id: acao }, subject);
    if (v !== undefined && v !== null && v !== "NOT_HANDLED") return v;
  }
  return "NOT_HANDLED";
}
const entrada = JSON.parse(fs.readFileSync(0, "utf8"));
const saida = {};
for (const a of entrada) saida[a] = { aluno: avalia(a, []), ti: avalia(a, ["beta-ti"]) };
process.stdout.write(JSON.stringify(saida));
