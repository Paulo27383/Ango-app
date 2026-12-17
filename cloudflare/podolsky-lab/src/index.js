const TTL_SECONDS = 60 * 60 * 24 * 14;
const MAX_BODY = 2048;

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store", "access-control-allow-origin": "*" },
  });
}

function page(platform, session) {
  const safePlatform = platform === "instagram" ? "Instagram" : "Facebook";
  const escapedSession = session.replace(/[^a-f0-9-]/gi, "");
  return new Response(`<!doctype html>
<html lang="pt"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>PODOLSKY — Laboratório de sensibilização</title>
<style>
*{box-sizing:border-box}body{margin:0;min-height:100vh;background:#eef2f7;color:#172033;font:16px system-ui;display:grid;place-items:center;padding:20px}
main{width:min(420px,100%);background:white;border:1px solid #dce3ec;border-radius:18px;padding:28px;box-shadow:0 12px 40px #1b2b4418}
.notice{background:#fff4d6;border:1px solid #f0d58c;color:#624b12;border-radius:10px;padding:12px;font-size:13px;line-height:1.45}
h1{font-size:22px;margin:22px 0 6px}p{color:#536176;line-height:1.5}.brand{font-weight:800;letter-spacing:.08em;color:#40556e;font-size:12px}
button{width:100%;padding:13px;border:0;border-radius:9px;background:#243b55;color:white;font-weight:700;font-size:15px;margin-top:12px;cursor:pointer}
a{color:#355c88}footer{font-size:12px;color:#69788b;margin-top:22px}
</style></head><body><main>
<div class="brand">PODOLSKY · SOCIAL PHISHING LAB</div>
<div class="notice"><strong>Ambiente educativo de simulação.</strong> Esta página não pertence ao ${safePlatform} e não autentica contas. Nunca introduzas palavras-passe reais.</div>
<h1>Exercício de reconhecimento</h1>
<p>Esta experiência demonstra sinais de páginas de autenticação suspeitas. Podes interagir com o exercício e observar os eventos no painel do laboratório.</p>
<button id="interact" type="button">Interagir com o exercício</button>
<button id="submit" type="button">Simular tentativa de entrada</button>
<p id="result" role="status"></p>
<footer>Plataforma de treino · Nenhuma credencial ou texto digitado é recolhido.</footer>
</main><script>
const session = "${escapedSession}";
const platform = "${platform}";
async function send(type){try{await fetch("/api/events",{method:"POST",headers:{"content-type":"application/json"},body:JSON.stringify({session,platform,type})})}catch(e){}}
document.getElementById("interact").addEventListener("click",()=>{send("interaction");document.getElementById("result").textContent="Interação registada no laboratório."});
document.getElementById("submit").addEventListener("click",()=>{send("submit_attempt");document.getElementById("result").textContent="Tentativa de treino registada. Nenhuma conta foi autenticada."});
send("page_open");
</script></body></html>`, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store", "x-content-type-options": "nosniff", "referrer-policy": "no-referrer", "content-security-policy": "default-src 'self'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'" } });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (request.method === "OPTIONS") return new Response(null, { headers: { "access-control-allow-origin": "*", "access-control-allow-methods": "GET,POST,OPTIONS", "access-control-allow-headers": "content-type,authorization" } });

    if (request.method === "GET" && url.pathname === "/health") return json({ ok: true, service: "PODOLSKY Social Phishing Lab", mode: "training" });

    if (request.method === "GET" && /^\/lab\/(facebook|instagram)$/.test(url.pathname)) {
      const platform = url.pathname.split("/")[2];
      const session = crypto.randomUUID();
      return page(platform, session);
    }

    if (request.method === "POST" && url.pathname === "/api/events") {
      const length = Number(request.headers.get("content-length") || 0);
      if (length > MAX_BODY) return json({ error: "payload_too_large" }, 413);
      let body;
      try { body = await request.json(); } catch { return json({ error: "invalid_json" }, 400); }
      const platform = ["facebook", "instagram"].includes(body.platform) ? body.platform : null;
      const type = ["page_open", "interaction", "submit_attempt"].includes(body.type) ? body.type : null;
      const session = typeof body.session === "string" && /^[a-f0-9-]{20,50}$/i.test(body.session) ? body.session : null;
      if (!platform || !type || !session) return json({ error: "invalid_event" }, 400);
      const event = { id: crypto.randomUUID(), session, platform, type, timestamp: new Date().toISOString() };
      await env.PODOLSKY_EVENTS.put(`event:${event.timestamp}:${event.id}`, JSON.stringify(event), { expirationTtl: TTL_SECONDS });
      return json({ ok: true });
    }

    if (request.method === "GET" && url.pathname === "/api/events") {
      const auth = request.headers.get("authorization") || "";
      if (!env.ADMIN_TOKEN || auth !== `Bearer ${env.ADMIN_TOKEN}`) return json({ error: "unauthorized" }, 401);
      const listed = await env.PODOLSKY_EVENTS.list({ prefix: "event:", limit: 100 });
      const events = [];
      for (const key of listed.keys) {
        const value = await env.PODOLSKY_EVENTS.get(key.name);
        if (value) events.push(JSON.parse(value));
      }
      events.sort((a,b) => b.timestamp.localeCompare(a.timestamp));
      return json({ events, has_more: listed.list_complete === false });
    }

    return new Response("Not found", { status: 404 });
  }
};
