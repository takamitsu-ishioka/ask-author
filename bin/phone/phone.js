// The author's phone. What it shares with the home PC is one key of 32 bytes, which came in a QR code after "#": the server never sees that part of an address.
// Two boxes on the server: "q" (the PC writes the questions and drafts) and "a" (the phone writes the answers). The server sees sealed bytes only.
// The PC's side is ask_author_phone_bridge.py. A box: 1 | 12 random bytes | AES-256-GCM(gzip(JSON)), bound to the id of the box.
(function (root) {
  "use strict";
  const C = root.crypto && root.crypto.subtle ? root.crypto : require("crypto").webcrypto, enc = new TextEncoder(), KEY = /^[A-Za-z0-9_-]{43}$/;
  const hex = (b) => Array.from(new Uint8Array(b), (x) => x.toString(16).padStart(2, "0")).join("");
  const through = async (bytes, stream) => new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(stream)).arrayBuffer());
  async function open(key, what) {
    const raw = Uint8Array.from(atob(key.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
    const mac = await C.subtle.importKey("raw", raw, { name: "HMAC", hash: "SHA-256" }, false, ["sign"]), from = async (t) => new Uint8Array(await C.subtle.sign("HMAC", mac, enc.encode("ask-author phone v1 " + what + " " + t)));
    const token = (await from("token")).slice(0, 16);
    return { token: hex(token), id: hex(await C.subtle.digest("SHA-256", token)).slice(0, 32), lock: await C.subtle.importKey("raw", await from("key"), "AES-GCM", false, ["encrypt", "decrypt"]) };
  }
  async function seal(box, o) {
    const iv = C.getRandomValues(new Uint8Array(12)), body = await through(enc.encode(JSON.stringify(o)), new CompressionStream("gzip"));
    return new Uint8Array([1, ...iv, ...new Uint8Array(await C.subtle.encrypt({ name: "AES-GCM", iv, additionalData: enc.encode(box.id) }, box.lock, body))]);
  }
  async function unseal(box, b) {
    if (b[0] !== 1 || b.length < 30) throw new Error("箱の形が違います");
    return JSON.parse(new TextDecoder().decode(await through(new Uint8Array(await C.subtle.decrypt({ name: "AES-GCM", iv: b.slice(1, 13), additionalData: enc.encode(box.id) }, box.lock, b.slice(13))), new DecompressionStream("gzip"))));
  }
  const url = (box) => (root.BOX_BASE || "/box/") + box.id;
  async function get(box) { // null: nothing there yet
    const r = await fetch(url(box), { cache: "no-store", signal: AbortSignal.timeout(20000) });
    if (r.status === 404) return null; if (!r.ok) throw new Error("サーバー: " + r.status);
    return unseal(box, new Uint8Array(await r.arrayBuffer()));
  }
  async function put(box, o) {
    const r = await fetch(url(box), { method: "PUT", headers: { "X-Box-Token": box.token }, body: await seal(box, o), signal: AbortSignal.timeout(20000) });
    if (!r.ok) throw new Error("サーバー: " + r.status);
  }
  root.Phone = { KEY, open, get, put };
  if (typeof module !== "undefined") module.exports = root.Phone;
})(typeof globalThis !== "undefined" ? globalThis : this);
