import {test, expect} from "@playwright/test";
const base = "http://127.0.0.1:18884";
test("real socket bind, events, stale version and snapshot", async ({page}) => {
  await page.goto(base);
  const result = await page.evaluate(async () => {
    const session = JSON.parse(document.body.innerText);
    const ws = new WebSocket("ws://127.0.0.1:18885/live");
    try {
      await new Promise((resolve,reject) => {
        ws.onopen = resolve; ws.onerror = reject;
      });
      const send = message => new Promise((resolve,reject) => {
        const timer = setTimeout(() => reject(new Error("message timeout")),5000);
        ws.onmessage = e => {clearTimeout(timer); resolve(JSON.parse(e.data));};
        ws.onclose = () => {clearTimeout(timer); reject(new Error("unexpected close"));};
        ws.send(JSON.stringify(message));
      });
      const bind = await send({type:"bind",...session});
      const event = {type:"event",version:0,event:"inc",payload:null};
      return [bind,await send(event),await send(event),await send({type:"snapshot"})];
    } finally { ws.close(); }
  });
  expect(result.map(x=>[x.status,x.version])).toEqual([["ok",0],["ok",1],["stale",1],["ok",1]]);
});
test("rejects cross-session binding", async ({browser}) => {
  const a = await browser.newContext(), b = await browser.newContext();
  try {
    const pa = await a.newPage(), pb = await b.newPage();
    await pa.goto(base); await pb.goto(base);
    const id = JSON.parse(await pa.locator("body").innerText()).id;
    const error = await pb.evaluate(async id => {
      const own = JSON.parse(document.body.innerText);
      const ws = new WebSocket("ws://127.0.0.1:18885/live");
      return await new Promise((resolve,reject) => {
        const timer = setTimeout(()=>{ws.close();reject(new Error("timeout"));},5000);
        ws.onopen = ()=>ws.send(JSON.stringify({type:"bind",id,csrf:own.csrf}));
        ws.onmessage = e => {clearTimeout(timer);resolve(JSON.parse(e.data).error);ws.close();};
        ws.onerror = () => {clearTimeout(timer);reject(new Error("socket error"));};
      });
    },id);
    expect(error).toBe("instance-not-found");
  } finally {await a.close();await b.close();}
});

test("rejects unexpected Origin even with a valid session cookie", async ({page}) => {
  await page.goto(base);
  // Cookies are scoped to the host, not the port. The alternate HTTP
  // listener therefore presents the same cookie but a different Origin.
  const foreign = "http://127.0.0.1:18881/origin-probe";
  // Isolate the server Origin policy from the other application's CSP.
  // Only the document is synthetic; the WebSocket handshake is real.
  const before = await page.context().cookies(base);
  expect(before.some(c => c.name === "loom-dev-session")).toBe(true);
  await page.route(foreign, route => route.fulfill({
    contentType: "text/html", body: "<!doctype html><title>Origin probe</title>"
  }));
  await page.goto(foreign);
  expect(await page.evaluate(() => location.origin)).toBe("http://127.0.0.1:18881");
  expect(await page.context().cookies(base)).toEqual(before);
  const code = await page.evaluate(() => new Promise((resolve,reject) => {
    const ws = new WebSocket("ws://127.0.0.1:18885/live");
    const timer = setTimeout(()=>{ws.close();reject(new Error("origin rejection timeout"));},5000);
    ws.onclose = e => {clearTimeout(timer);resolve(e.code);};
  }));
  expect(code).toBe(1008);
});
test("rejects a socket without an HTTP session", async ({page}) => {
  await page.goto(base);
  await page.context().clearCookies();
  const code = await page.evaluate(() => new Promise((resolve,reject) => {
    const ws = new WebSocket("ws://127.0.0.1:18885/live");
    const timer = setTimeout(()=>{ws.close();reject(new Error("session rejection timeout"));},5000);
    ws.onclose = e => {clearTimeout(timer);resolve(e.code);};
  }));
  expect(code).toBe(1008);
});

test("DOM runtime binds, renders events, recovers and preserves state", async ({page}) => {
  await page.goto(base);
  await page.evaluate(async () => {
    const session=JSON.parse(document.body.innerText);
    const root=document.createElement("div");
    root.id="socket-root";
    document.body.replaceChildren(root);
    // The fixture exposes a separate loopback socket port. A test-only
    // constructor maps the logical same-origin endpoint to that listener.
    const Native=window.WebSocket;
    class FixtureSocket extends Native {
      constructor(url){super("ws://127.0.0.1:18885"+new URL(url).pathname);window.lastSocket=this;}
    }
    window.WebSocket=FixtureSocket;
    const {attachLiveSocket}=await import("/assets/live-socket-dom.mjs");
    window.recoveries=0;
    window.heartbeatRequests=0;
    const send=Native.prototype.send;
    FixtureSocket.prototype.send=function(raw){
      if(JSON.parse(raw).type==="snapshot")window.heartbeatRequests++;
      return send.call(this,raw);
    };
    window.socketClient=attachLiveSocket(root,{endpoint:"/live",...session,
      heartbeat:1000,onRecovered:()=>window.recoveries++,onError:()=>{}});
    if(!await window.socketClient.connected)throw new Error("initial bind failed");
  });
  await expect(page.locator("#socket-root p")).toHaveText("0");
  expect(await page.evaluate(()=>window.socketClient.dispatch("inc"))).toBe(true);
  await expect(page.locator("#socket-root p")).toHaveText("1");
  await expect.poll(()=>page.evaluate(()=>window.heartbeatRequests)).toBeGreaterThan(0);
  await expect(page.locator("#socket-root")).not.toHaveAttribute("aria-busy","true");
  await page.evaluate(()=>window.lastSocket.close());
  await expect.poll(()=>page.evaluate(()=>window.recoveries)).toBe(2);
  await expect(page.locator("#socket-root p")).toHaveText("1");
  expect(await page.evaluate(()=>window.socketClient.dispatch("inc"))).toBe(true);
  await expect(page.locator("#socket-root p")).toHaveText("2");
  await page.evaluate(()=>window.socketClient.dispose());
  expect(await page.evaluate(()=>window.socketClient.dispatch("inc"))).toBe(false);
});

test("server invalidation refreshes another browser without heartbeat", async ({browser}) => {
  const a=await browser.newContext(), b=await browser.newContext();
  try {
    const pa=await a.newPage(), pb=await b.newPage();
    for(const p of [pa,pb]){
      await p.goto(base+"/shared");
      await p.evaluate(async()=>{
        const session=JSON.parse(document.body.innerText);
        const root=document.createElement("div");root.id="shared";document.body.replaceChildren(root);
        const Native=window.WebSocket;
        window.WebSocket=class extends Native {
          constructor(url){super("ws://127.0.0.1:18885"+new URL(url).pathname);}
        };
        const {attachLiveSocket}=await import("/assets/live-socket-dom.mjs");
        window.client=attachLiveSocket(root,{endpoint:"/live",...session,heartbeat:0});
        if(!await window.client.connected)throw new Error("bind failed");
      });
    }
    const before=Number(await pa.locator("#shared p").innerText());
    await expect(pb.locator("#shared p")).toHaveText(String(before));
    expect(await pa.evaluate(()=>window.client.dispatch("publish"))).toBe(true);
    await expect(pa.locator("#shared p")).toHaveText(String(before+1));
    await expect(pb.locator("#shared p")).toHaveText(String(before+1));
    await pb.evaluate(()=>window.client.dispose());
    await expect(pa.locator("#shared")).not.toHaveAttribute("aria-busy","true");
    expect(await pa.evaluate(()=>window.client.dispatch("publish"))).toBe(true);
    await expect(pa.locator("#shared p")).toHaveText(String(before+2));
    await expect(pb.locator("#shared p")).toHaveText(String(before+1));
  } finally {await a.close();await b.close();}
});

// Exercise repeated reconnect and message handling before
// the irreversible shutdown test. A longer soak can opt in via environment.
test("repeated real socket traffic and reconnect preserve component state", async ({page}) => {
  const rounds = Number(process.env.LOOM_WS_SOAK_ROUNDS || "6");
  if (!Number.isSafeInteger(rounds) || rounds < 1 || rounds > 10000)
    throw new Error("LOOM_WS_SOAK_ROUNDS must be 1..10000");
  test.setTimeout(Math.max(30000, rounds * 10000));
  await page.goto(base);
  const stats = await page.evaluate(async rounds => {
    const clients = 4, events = 8;
    const session = JSON.parse(document.body.innerText);
    let version = 0, connections = 0, messages = 0;
    async function connect() {
      const ws = new WebSocket("ws://127.0.0.1:18885/live");
      await new Promise((resolve,reject) => {
        const timer = setTimeout(()=>{ws.close();reject(new Error("open timeout"));},5000);
        ws.onopen=()=>{clearTimeout(timer);resolve();};
        ws.onerror=()=>{clearTimeout(timer);reject(new Error("open failed"));};
        ws.onclose=()=>{clearTimeout(timer);reject(new Error("closed before open"));};
      });
      connections++;
      return ws;
    }
    function send(ws,message) {
      return new Promise((resolve,reject)=>{
        const timer=setTimeout(()=>reject(new Error("message timeout")),5000);
        ws.onmessage=e=>{clearTimeout(timer);messages++;resolve(JSON.parse(e.data));};
        ws.onclose=()=>{clearTimeout(timer);reject(new Error("unexpected close"));};
        ws.onerror=()=>{clearTimeout(timer);reject(new Error("socket error"));};
        ws.send(JSON.stringify(message));
      });
    }
    function verify(result, expected) {
      if(result.status!=="ok" || result.version!==expected)
        throw new Error("unexpected version: "+JSON.stringify(result));
    }
    async function close(ws) {
      if(ws.readyState===WebSocket.CLOSED)return;
      await new Promise((resolve,reject)=>{
        const timer=setTimeout(()=>reject(new Error("close timeout")),5000);
        ws.onclose=()=>{clearTimeout(timer);resolve();};
        ws.close(1000);
      });
    }
    for(let round=0;round<rounds;round++){
      const sockets=[];
      try {
        for(let i=0;i<clients;i++)sockets.push(await connect());
        for(const ws of sockets)verify(await send(ws,{type:"bind",...session}),version);
        // Serial writes, concurrent live connections. Each peer observes the
        // latest version; no speculative retry or duplicate event replay.
        for(let i=0;i<events;i++){
          const ws=sockets[i%clients];
          verify(await send(ws,{type:"event",version,event:"inc",payload:null}),++version);
        }
        for(const ws of sockets)verify(await send(ws,{type:"snapshot"}),version);
      } finally {await Promise.all(sockets.map(close));}
    }
    return {version,connections,messages};
  },rounds);
  expect(stats).toEqual({version:rounds*8,connections:rounds*4,messages:rounds*16});
});

// Irreversible fixture shutdown must be the final test in this file.
test("drain closes idle authorized sockets and rejects new connections", async ({page}) => {
  await page.goto(base);
  const result = await page.evaluate(async () => {
    const session = JSON.parse(document.body.innerText);
    const ws = new WebSocket("ws://127.0.0.1:18885/live");
    const closed = new Promise(resolve => { ws.onclose = e => resolve(e.code); });
    await new Promise((resolve,reject) => {
      ws.onopen = () => ws.send(JSON.stringify({type:"bind",...session}));
      ws.onmessage = e => JSON.parse(e.data).status === "ok" ? resolve() : reject(new Error("bind failed"));
      ws.onerror = reject;
    });
    const drained = await (await fetch("/test-drain",{method:"POST"})).json();
    const code = await closed;
    const late = await new Promise(resolve => {
      const next = new WebSocket("ws://127.0.0.1:18885/live");
      next.onclose = e => resolve(e.code);
    });
    return {drained:drained.drained,code,late};
  });
  expect(result).toEqual({drained:true,code:1012,late:1012});
});
