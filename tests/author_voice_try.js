// Put before the page: a false server and a false voice. The result goes into <pre id="result">.
const sent = []; let voiced = null, starts = 0; const st = { interview: true, trouble: "", waiting: [{ id: "a", question: "なぜ?", seconds: 3, draft: "案" }] };
window.fetch = async (p, o) => { if (o) { sent.push(JSON.parse(o.body)); st.waiting = []; } return { ok: true, status: 200, json: async () => JSON.parse(JSON.stringify(st)) }; };
window.SpeechRecognition = window.webkitSpeechRecognition = class { start() { voiced = this; starts++; } abort() {} };
const res = (...a) => ({ results: a.map(([t, f]) => Object.assign([{ transcript: t }], { isFinal: f })) }), nap = (n) => new Promise((r) => setTimeout(r, n));
addEventListener("load", async () => { const out = [], is = (n, a, b) => out.push((a === b ? "ok   " : "NG   ") + n + (a === b ? "" : `: ${a}, expected ${b}`)), g = (i) => document.getElementById(i);
  try { await nap(100); is("nothing listens before the touch", starts, 0); g("own").onclick(); is("one touch: it listens", starts + g("talk").textContent, "1聞き取りを止める");
    voiced.onresult(res(["欲しかった", false])); is("half a sentence is seen, apart", g("half").textContent + "|" + g("text").value, "欲しかった|"); voiced.onresult(res(["欲しかったから。", true])); g("text").value += "（笑）"; voiced.onresult(res(["欲しかったから。", true], ["まず私が", false]));
    is("what the hand wrote stays", g("text").value, "欲しかったから。（笑）"); voiced.onend(); await nap(1200); is("a silence: it goes on, nothing is lost", starts + g("text").value, "2欲しかったから。（笑）まず私が");
    voiced.onresult(res(["使う。", false])); g("send").onclick(); await nap(50); is("sent with the last words", sent[0] && sent[0].text, "欲しかったから。（笑）まず私が使う。"); await nap(400); is("sent: it does not listen any more", starts, 2);
    st.waiting = [{ id: "b", question: "次", seconds: 1, draft: "" }]; await nap(1200); is("the next question begins empty", g("text").value + g("half").textContent + g("write").hidden, "true"); g("own").onclick(); voiced.onerror({ error: "not-allowed" }); is("no permission: it says what to do", g("mic").textContent.startsWith("マイクの許可がありません") && g("talk").textContent, "声で書く");
  } catch (e) { out.push("NG   " + e.stack); } const p = document.createElement("pre"); p.id = "result"; p.textContent = out.join("\n"); document.body.append(p); });
