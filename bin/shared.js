// The signs and the voice of both pages.
const SIGN={teach:'<path d="M12 5 2.500 9.500 12 14l9.500-4.500zM6.500 11.500V16c1.500 1.500 3.500 2.200 5.500 2.200s4-.7 5.500-2.200v-4.500"/>',pen:'<path d="M4 20l1-4.500L16 4.500l3.500 3.500L8.500 19zM14 6.500l3.500 3.500"/>',cup:'<path d="M5 9h11v6a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4zM16 10.500h1.500a2.250 2.250 0 0 1 0 4.500H16M8.500 3.500v2M12.500 3.500v2"/>',free:'<path d="M4 16a8 8 0 1 1 16 0M12 16l4.500-5"/>',ghost:'<path d="M5 20V11a7 7 0 0 1 14 0v9l-2.300-2-2.400 2-2.300-2-2.300 2-2.400-2z"/><path d="M9.700 11v.5M14.300 11v.5"/>',mic:'<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11.5a6.5 6.5 0 0 0 13 0M12 18v3"/>',send:'<path d="M4 12 20 4l-5 16-3.5-6.500z"/>',check:'<path d="m5 12.500 4.500 4.500L19 7.500"/>',no:'<circle cx="12" cy="12" r="8.500"/><path d="m6.500 6.500 11 11"/>',back:'<path d="M10 6l-6 6 6 6M4 12h16"/>'};
const sign=(n)=>`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${SIGN[n]}</svg>`;
const label=(b,n,t)=>{if(b.dataset.now===n+t)return;b.dataset.now=n+t;b.innerHTML=n==="wave"?'<span class="wave"><i></i><i></i><i></i><i></i></span>':sign(n);b.append(t);};
// What the Ghost writes: **bold**, links, tables, ``` boxes, and ```svg pictures. Everything else stays plain text; nothing is read as HTML.
const EN=new URLSearchParams(location.search).get("lang")==="en",L=(ja,en)=>EN?en:ja;
const OK=/^https:\/\/(jibundev\.starship\.jp\/|github\.com\/takamitsu-ishioka\/|note\.com\/kisaburo_y\/|zenn\.dev\/kisaburo_y\/)[^\s)<>"]*$/; // only the author's own places become links
const EMBED={"https://jibundev.starship.jp/explorer/constitution.html":L("憲法を眺める画面","The constitution")}; // pages shown inside an answer
const make=(tag,c,t)=>{const e=document.createElement(tag);if(c)e.className=c;if(t)e.textContent=t;return e;};
function line(to,text,seen){let at=0;for(const m of text.matchAll(/\*\*([^*\n]+)\*\*|\[([^\]\n]{1,80})\]\((https:\/\/[^\s)]+)\)|(https:\/\/[^\s)<>"、。]+)/g)){to.append(text.slice(at,m.index));at=m.index+m[0].length;
  if(m[1]){line(to.appendChild(make("strong")),m[1],seen);continue;}
  let u="";try{u=new URL(m[3]||m[4]).href;}catch(e){} // "/../" must not lead out of the author's places
  if(!OK.test(u)){to.append(m[0]);continue;}
  const a=make("a","",m[2]||m[4]);a.href=u;a.target="_blank";a.rel="noopener";to.append(a);if(EMBED[u])seen.add(u);}to.append(text.slice(at));}
const cells=(s)=>s.trim().replace(/^\|/,"").replace(/\|$/,"").split("|").map((c)=>c.trim());
function words(to,text,seen){const ls=text.split("\n");let buf=[];const flush=()=>{if(buf.length)line(to,buf.join("\n"),seen);buf=[];};
  for(let i=0;i<ls.length;i++){if(!(/^\s*\|/.test(ls[i])&&/^\s*\|?\s*:?-{2,}/.test(ls[i+1]||""))){buf.push(ls[i]);continue;}
    flush();const t=make("table"),row=(s,tag)=>{const r=make("tr");for(const c of cells(s))line(r.appendChild(make(tag)),c,seen);t.append(r);};row(ls[i],"th");i+=2;while(i<ls.length&&/^\s*\|/.test(ls[i]))row(ls[i++],"td");if(ls[i]!=="")i--;to.appendChild(make("div","tbl")).append(t);}
  flush();}
function save(blob,name){const a=make("a");a.href=URL.createObjectURL(blob);a.download=name;document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(a.href),1000);}
function figure(to,svg){const b=to.appendChild(make("div","fig")),img=make("img");img.alt=L("Ghost が描いた図","Figure drawn by the Ghost");img.src="data:image/svg+xml;charset=utf-8,"+encodeURIComponent(svg); // as a picture: a script in it does not run
  const name="ghost_"+new Date().toISOString().slice(0,19).replace(/[-:T]/g,""),bs=make("button","",L("SVG で保存","Save as SVG")),bp=make("button","",L("PNG で保存","Save as PNG"));bs.type=bp.type="button";bs.onclick=()=>save(new Blob([svg],{type:"image/svg+xml"}),name+".svg");
  bp.onclick=()=>{const c=make("canvas"),r=img.getBoundingClientRect();c.width=Math.round((img.naturalWidth||r.width)*2);c.height=Math.round((img.naturalHeight||r.height)*2);const g=c.getContext("2d");g.fillStyle="#fff";g.fillRect(0,0,c.width,c.height);g.drawImage(img,0,0,c.width,c.height);c.toBlob((x)=>{if(x)save(x,name+".png");},"image/png");};b.append(img,make("br"),bs,bp);}
function rich(to,text,embed){to.replaceChildren();const seen=new Set();let at=0;for(const m of text.matchAll(/^```([\w-]*)[^\n]*\n([\s\S]*?)^```[ \t]*$/gm)){words(to,text.slice(at,m.index),seen);at=m.index+m[0].length;const s=m[2].replace(/\n$/,"");if(m[1].toLowerCase()==="svg"&&/^\s*<svg[\s>]/i.test(s))figure(to,s);else to.append(make("pre","",s));}words(to,text.slice(at),seen);
  if(embed)for(const u of seen){const f=make("iframe","embed");f.src=EN?u.replace(/constitution\.html$/,"constitution.en.html"):u;f.title=EMBED[u];f.setAttribute("sandbox","allow-scripts");stay(f,to);to.append(f);}}
// The page inside shows its own row when it opens, and that moves our page too: put it back, unless the visitor has moved it himself
function stay(f,to){let y=null,box=null,his=false;const hand=()=>{his=true;},back=()=>{if(box&&!his)box.scrollTop=y;},on=["wheel","touchmove","pointerdown","keydown"];setTimeout(()=>{box=to.closest("#log");if(box)y=box.scrollTop;});for(const e of on)addEventListener(e,hand,{passive:true});
  f.onload=()=>{back();setTimeout(()=>{back();for(const e of on)removeEventListener(e,hand);},400);};}
// By voice, from one touch to the next. Chrome sends the voice to Google, which makes the words.
function voice(text,half,talk,note,rest){
  const Ear=window.SpeechRecognition||window.webkitSpeechRecognition;let ear=null,want=false;
  const grow=()=>{text.style.height="auto";const extra=text.offsetHeight-text.clientHeight,max=Math.round(innerHeight*0.4),need=text.scrollHeight+extra;text.style.height=Math.min(need,max)+"px";text.style.overflowY=need>max?"auto":"hidden";};
  text.addEventListener("input",grow);
  const join=(t)=>{t=t.trim();if(t){text.value+=t;grow();text.scrollTop=text.scrollHeight;}},keep=()=>{join(half.textContent);half.textContent="";};
  function set(on,why){want=on&&!!Ear;talk.hidden=!Ear;label(talk,want?"wave":"mic",want?L("聞き取りを止める","Stop listening"):L("声で書く","Speak"));talk.classList.toggle("on",want);note.textContent=why||(want?L("聞いています。黙っても切れません","Listening. A silence does not end it"):Ear?rest:L("このブラウザーでは声を使えません。手で書いてください","This browser has no voice input. Please type"));
    if(!want){if(ear){const e=ear;ear=null;e.onresult=e.onend=e.onerror=null;e.abort();}keep();}else if(!ear)hear();}
  function hear(){const e=ear=new Ear(),began=Date.now();e.lang=L("ja-JP","en-US");e.continuous=e.interimResults=true;let done=0;
    e.onresult=(v)=>{let h="";for(let i=done;i<v.results.length;i++){const x=v.results[i];if(x.isFinal){join(x[0].transcript);done=i+1;}else h+=x[0].transcript;}half.textContent=h;};
    e.onerror=(v)=>{const why={"not-allowed":"マイクの許可がありません。アドレス欄の横の印から許可して、もう一度押してください","audio-capture":"マイクが見つかりません","network":"声を文字にするサービスにつながりません。手で書くか、もう一度押してください","aborted":"ほかの窓が聞き取りを始めたので、止まりました"};why["service-not-allowed"]=why["not-allowed"];if(why[v.error])set(false,why[v.error]);};
    e.onend=()=>{if(ear!==e)return;keep();ear=null;if(want)setTimeout(()=>{if(want&&!ear)hear();},Date.now()-began<1000?1000:200);}; // Chrome ends after a silence: go on
    try{e.start();}catch(x){set(false,"聞き取りを始められません。もう一度押してください");}}
  talk.onclick=()=>set(!want);set(false);
  return {start:()=>set(true),stop:()=>set(false),clear:()=>{set(false);text.value="";grow();},grow,able:!!Ear};
}
