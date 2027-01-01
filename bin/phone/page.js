// The page: one question at a time. An answer stays on the phone until the PC says what became of it, so a lost connection loses nothing.
"use strict";
const $ = (id) => document.getElementById(id), read = (k, or) => { try { return JSON.parse(localStorage.getItem(k)) ?? or; } catch (e) { return or; } }, keep = (k, v) => localStorage.setItem(k, JSON.stringify(v));
const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text !== undefined) e.textContent = text; return e; };
const QUIET = 180; // seconds without a word from the PC: it is probably off
let boxes = null, home = null, trouble = "", shown = "", busy = false, given = false, last = null;

async function start() {
  const k = location.hash.slice(1);
  if (k) history.replaceState(null, "", location.pathname); // the key does not stay in the address or the history
  if (Phone.KEY.test(k)) {
    const old = localStorage.getItem("desk_key");
    if (!old || old === k || confirm("新しい鍵に替えますか？\n自分の PC に出した QR コードを読み取ったときだけ、OK を押してください。")) {
      if (old !== k) { localStorage.clear(); localStorage.setItem("desk_key", k); }
    }
  }
  const key = localStorage.getItem("desk_key");
  if (key) boxes = { q: await Phone.open(key, "q"), a: await Phone.open(key, "a") };
  draw(); setInterval(clock, 1000); look();
}
async function look() { // asks again 4 seconds after the last reply
  if (boxes && !document.hidden) {
    try {
      home = await Phone.get(boxes.q); trouble = "";
      const mine = read("answers", []), done = (home && home.done) || {}, left = mine.filter((a) => !done[a.id]);
      for (const a of mine) if (done[a.id]) { last = { how: done[a.id], text: a.text }; localStorage.removeItem("draft " + a.id); }
      if (left.length !== mine.length) { keep("answers", left); given = false; }
      if (!given && (left.length || mine.length)) { await Phone.put(boxes.a, { answers: left }); given = true; }
    } catch (e) { trouble = e.name === "OperationError" ? "鍵が合いません。PC で QR コードを出し直して、読み取ってください。" : "つながりません。自動でつなぎ直しています。"; }
    draw();
  }
  setTimeout(look, 4000);
}
const age = () => (home ? Math.max(0, Math.round(Date.now() / 1000 - home.time)) : 0);
const span = (s) => (s < 120 ? s + " 秒" : s < 7200 ? Math.floor(s / 60) + " 分" : Math.floor(s / 3600) + " 時間");
function clock() {
  $("trouble").textContent = trouble;
  $("pc").textContent = !home ? "" : age() > QUIET ? "自宅の PC は止まっているようです（最後の知らせは " + span(age()) + "前）" : "自宅の PC とつながっています（" + span(age()) + "前）";
  const w = $("wait"); if (w) w.textContent = span(Math.round((Date.now() - Number(w.dataset.since)) / 1000));
}
function draw() {
  clock();
  const mine = read("answers", []), sent = new Set(mine.map((a) => a.id)), list = ((home && home.waiting) || []).filter((w) => !sent.has(w.id)), w = list[0];
  const sig = JSON.stringify([!!boxes, !!home, w, list.length, mine, last, age() > QUIET, home && home.trouble]);
  if (sig === shown || busy) return;
  const t = $("answer"); if (t && w && t.dataset.id === w.id && document.activeElement === t && t.value) return; // never while the author is writing
  shown = sig; const main = $("main"), card = el("div", "card"); main.replaceChildren();
  if (!boxes) { card.append(el("p", "big", "PC の画面に出した QR コードを、スマホのカメラで読み取ってください。"), el("p", "small", "QR コードは、PC の端末で ask_author_phone_pair.sh を実行すると出ます。")); main.append(card); return; }
  if (last) { main.append(el("div", "said", last.how === "sent" ? "✓ 訪問者の画面へ送りました。" : "この質問は、もう待っていませんでした。答えは送られていません。")); }
  for (const a of mine) {
    const b = el("div", "said"), s = el("span"); s.id = "wait"; s.dataset.since = a.time;
    b.append(el("b", "", "答えを預かりました。"), el("br"), age() > QUIET ? "PC が次に動いたときに、訪問者へ送ります。この画面は閉じてかまいません。" : "PC が受け取るのを待っています。あなたがすることはありません。", " ", s); main.append(b); break;
  }
  if (!home) { card.append(el("p", "big", trouble ? "読み込めませんでした。" : "読み込んでいます…")); main.append(card); return; }
  if (home.trouble) main.append(el("div", "note", "PC の机: " + home.trouble));
  if (!w) { if (!mine.length) { card.append(el("p", "big", "待っている質問はありません。"), el("p", "small", "今、することはありません。")); main.append(card); } return; }
  card.append(el("div", "small", (w.name || "名無し") + " さん" + (w.time ? "・" + w.time.slice(0, 16).replace("T", " ") : "")), el("p", "q", w.question));
  const d = w.draft, area = el("textarea"), go = el("button", "", "この答えを送る"), say = el("div", "err");
  if (!d) card.append(el("div", "small", "PC が下書きを作っています。待たずに、自分で書いて送ってもかまいません。"));
  else { if (d.note) card.append(el("div", "note", d.note)); if (d.sources && d.sources.length) { const s = el("details"); s.append(el("summary", "", "下書きの元になった文（あなただけに見えます）")); d.sources.forEach((x) => s.append(el("div", "src", x.quote || ""))); card.append(s); } }
  area.id = "answer"; area.dataset.id = w.id; area.value = read("draft " + w.id, null) ?? ((d && d.answer) || ""); area.setAttribute("aria-label", "あなたの答え");
  area.oninput = () => keep("draft " + w.id, area.value);
  go.id = "send"; go.onclick = async () => {
    const text = area.value.trim(); if (!text) { say.textContent = "答えが空です。書いてから押してください。"; return; }
    if (new TextEncoder().encode(text).length > 15000) { say.textContent = "長すぎます。5,000 字までにしてください。"; return; }
    busy = true; go.disabled = true; go.textContent = "預けています…"; last = null;
    const all = [...read("answers", []), { id: w.id, text, time: Date.now() }]; keep("answers", all); given = false; // kept first: look() sends it again if this fails
    try { await Phone.put(boxes.a, { answers: all }); given = true; } catch (e) { trouble = "つながりません。自動でつなぎ直しています。"; }
    busy = false; draw(); scrollTo(0, 0);
  };
  card.append(el("div", "small", "この答えは、訪問者に見えます。"), area, go, say); main.append(card);
  if (list.length > 1) main.append(el("div", "small", "このあと、ほかに " + (list.length - 1) + " 件あります。"));
}
start();
