// Content script. NAO le valores de campos, URL, titulo nem conteudo da pagina.
// 1) Ao enviar um formulario com input[type=password], avisa o service worker (so o fato: `senha`).
//    Sem campo de senha, mas com sinal estrutural de login (autocomplete username, current-password
//    ou one-time-code), avisa `desconhecido`. So atributos sao lidos, nunca valores.
// 2) Mostra, quando o service worker pede (politica), um aviso nao bloqueante de dominio nao aprovado.
(() => {
  const SINAL_LOGIN = 'input[autocomplete~="username" i], input[autocomplete~="current-password" i], input[autocomplete~="one-time-code" i]';

  document.addEventListener('submit', (ev) => {
    const form = ev.target;
    if (!form || typeof form.querySelector !== 'function') return;
    if (form.querySelector('input[type="password" i]')) {
      try { chrome.runtime.sendMessage({ t: 'senha' }); } catch { /* extensao recarregada */ }
    } else if (form.querySelector(SINAL_LOGIN)) {
      try { chrome.runtime.sendMessage({ t: 'login-desconhecido' }); } catch { /* extensao recarregada */ }
    }
  }, true);

  chrome.runtime.onMessage.addListener((msg, sender) => {
    if (sender.id !== chrome.runtime.id || !msg || msg.t !== 'aviso') return;
    if (document.getElementById('beta-aviso-saas')) return;
    const dominio = typeof msg.dominio === 'string' ? msg.dominio.slice(0, 80) : '';
    const host = document.createElement('div');
    host.id = 'beta-aviso-saas';
    const raiz = host.attachShadow({ mode: 'closed' });
    const caixa = document.createElement('div');
    caixa.setAttribute('style', 'position:fixed;z-index:2147483647;left:0;right:0;bottom:0;background:#fff4ce;color:#323130;border-top:2px solid #c19c00;font:14px system-ui,sans-serif;padding:8px 12px;display:flex;gap:12px;align-items:center');
    const texto = document.createElement('span');
    texto.textContent = `Aviso da TI: o serviço "${dominio}" não está na lista de serviços aprovados. Você pode continuar usando; o uso será informado à TI.`;
    const botao = document.createElement('button');
    botao.textContent = 'Entendi';
    botao.addEventListener('click', () => host.remove());
    caixa.append(texto, botao);
    raiz.append(caixa);
    document.documentElement.append(host);
  });
})();
