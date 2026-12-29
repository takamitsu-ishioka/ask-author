// Put before the page: a false server and a false voice. The result goes into <pre id="result">.
const sent = []; let voiced = null, starts = 0, state = { state: "asking", answer: "", seconds: 4 };
window.fetch = async (p, o) => { if (o) sent.push(JSON.parse(o.body)); return { ok: true, status: 200, json: async () => (o ? { id: "a" } : { ...state }) }; };
window.SpeechRecognition = window.webkitSpeechRecognition = class { start() { voiced = this; starts++; } abort() {} };
const res = (...a) => ({ results: a.map(([t, f]) => Object.assign([{ transcript: t }], { isFinal: f })) }), nap = (n) => new Promise((r) => setTimeout(r, n));
addEventListener("load", async () => { const out = [], is = (n, a, b) => out.push((a === b ? "ok   " : "NG   ") + n + (a === b ? "" : `: ${a}, expected ${b}`)), g = (i) => document.getElementById(i), all = () => document.querySelector(".a:last-child").textContent;
  try { is("nothing listens before the touch", starts, 0); g("talk").onclick(); voiced.onresult(res(["料金は", true], ["いくら", false])); is("the voice is seen, not sent", g("text").value + "|" + g("half").textContent + "|" + sent.length, "料金は|いくら|0");
    g("f").requestSubmit(); await nap(100); is("sent with the last words, once", sent.length + sent[0].question, "1料金はいくら"); is("the box is empty and nothing listens", g("text").value + g("half").textContent + g("talk").textContent, "声で書く"); is("the visitor sees who is asked and for how long", all(), "私の資料には書いてありません。作者に聞いています。Ghost作者4 秒");
    state = { state: "author", answer: "<b>無料</b>です", seconds: 9 }; await nap(1200); is("the author's words, as they are", all(), "作者に確かめました<b>無料</b>です");
    g("talk").onclick(); voiced.onerror({ error: "aborted" }); await nap(1300); is("another window took the voice: no fight", starts + g("talk").textContent, "2声で書く"); g("f").requestSubmit(); await nap(50); is("an empty question is not sent", sent.length, 1);
  } catch (e) { out.push("NG   " + e.stack); } const p = document.createElement("pre"); p.id = "result"; p.textContent = out.join("\n"); document.body.append(p); });
