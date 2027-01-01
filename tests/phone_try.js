// The phone without a screen, for phone_try.py: commands on stdin, one JSON per line; replies on stdout.
const key = process.argv[2]; globalThis.BOX_BASE = process.argv[3] + "/box/"; const P = require("../bin/phone/phone.js");
(async () => {
  const q = await P.open(key, "q"), a = await P.open(key, "a");
  for await (const line of require("readline").createInterface({ input: process.stdin })) {
    const c = JSON.parse(line); let r;
    try { r = c.put ? (await P.put(a, c.put), "ok") : await P.get(q); } catch (e) { r = { error: e.name + " " + e.message }; }
    console.log(JSON.stringify(r));
  }
})();
