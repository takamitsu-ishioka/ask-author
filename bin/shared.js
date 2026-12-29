// The signs and the voice of both pages.
const SIGN={teach:'<path d="M12 5 2.500 9.500 12 14l9.500-4.500zM6.500 11.500V16c1.500 1.500 3.500 2.200 5.500 2.200s4-.7 5.500-2.200v-4.500"/>',pen:'<path d="M4 20l1-4.500L16 4.500l3.500 3.500L8.500 19zM14 6.500l3.500 3.500"/>',cup:'<path d="M5 9h11v6a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4zM16 10.500h1.500a2.250 2.250 0 0 1 0 4.500H16M8.500 3.500v2M12.500 3.500v2"/>',free:'<path d="M4 16a8 8 0 1 1 16 0M12 16l4.500-5"/>',ghost:'<path d="M5 20V11a7 7 0 0 1 14 0v9l-2.300-2-2.400 2-2.300-2-2.300 2-2.400-2z"/><path d="M9.700 11v.5M14.300 11v.5"/>',mic:'<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5.5 11.5a6.5 6.5 0 0 0 13 0M12 18v3"/>',send:'<path d="M4 12 20 4l-5 16-3.5-6.500z"/>',check:'<path d="m5 12.500 4.500 4.500L19 7.500"/>',no:'<circle cx="12" cy="12" r="8.500"/><path d="m6.500 6.500 11 11"/>',back:'<path d="M10 6l-6 6 6 6M4 12h16"/>'};
const sign=(n)=>`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${SIGN[n]}</svg>`;
const label=(b,n,t)=>{if(b.dataset.now===n+t)return;b.dataset.now=n+t;b.innerHTML=n==="wave"?'<span class="wave"><i></i><i></i><i></i><i></i></span>':sign(n);b.append(t);};
// The Ghost writes **bold** and [links](https://...). Everything else stays plain text.
function rich(to,text){to.replaceChildren();let at=0;for(const m of text.matchAll(/\*\*([^*\n]+)\*\*|\[([^\]\n]+)\]\((https:\/\/[^\s)]+)\)/g)){to.append(text.slice(at,m.index));const e=document.createElement(m[1]?"strong":"a");e.textContent=m[1]||m[2];if(m[3]){e.href=m[3];e.target="_blank";e.rel="noopener";}to.append(e);at=m.index+m[0].length;}to.append(text.slice(at));}
// By voice, from one touch to the next. Chrome sends the voice to Google, which makes the words.
function voice(text,half,talk,note,rest){
  const Ear=window.SpeechRecognition||window.webkitSpeechRecognition;let ear=null,want=false;
  const join=(t)=>{t=t.trim();if(t){text.value+=t;text.scrollTop=text.scrollHeight;}},keep=()=>{join(half.textContent);half.textContent="";};
  function set(on,why){want=on&&!!Ear;talk.hidden=!Ear;label(talk,want?"wave":"mic",want?"聞き取りを止める":"声で書く");talk.classList.toggle("on",want);note.textContent=why||(want?"聞いています。黙っても切れません":Ear?rest:"このブラウザーでは声を使えません。手で書いてください");
    if(!want){if(ear){const e=ear;ear=null;e.onresult=e.onend=e.onerror=null;e.abort();}keep();}else if(!ear)hear();}
  function hear(){const e=ear=new Ear(),began=Date.now();e.lang="ja-JP";e.continuous=e.interimResults=true;let done=0;
    e.onresult=(v)=>{let h="";for(let i=done;i<v.results.length;i++){const x=v.results[i];if(x.isFinal){join(x[0].transcript);done=i+1;}else h+=x[0].transcript;}half.textContent=h;};
    e.onerror=(v)=>{const why={"not-allowed":"マイクの許可がありません。アドレス欄の横の印から許可して、もう一度押してください","audio-capture":"マイクが見つかりません","network":"声を文字にするサービスにつながりません。手で書くか、もう一度押してください","aborted":"ほかの窓が聞き取りを始めたので、止まりました"};why["service-not-allowed"]=why["not-allowed"];if(why[v.error])set(false,why[v.error]);};
    e.onend=()=>{if(ear!==e)return;keep();ear=null;if(want)setTimeout(()=>{if(want&&!ear)hear();},Date.now()-began<1000?1000:200);}; // Chrome ends after a silence: go on
    try{e.start();}catch(x){set(false,"聞き取りを始められません。もう一度押してください");}}
  talk.onclick=()=>set(!want);set(false);
  return {start:()=>set(true),stop:()=>set(false),clear:()=>{set(false);text.value="";},able:!!Ear};
}
