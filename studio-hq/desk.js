(() => {
  if (location.protocol === 'file:') return;
  const root = document.querySelector('#desk'), $ = q => root.querySelector(q);
  const esc = x => String(x).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
  const labels = {health:'Health', steroids:'Steroid meter', combo:'Combo counter', aura:'Aura meter', medals:'Medal icons',
    medal_text:'Medal names', ammo:'Ammunition', crosshair:'Crosshair', reload:'Reload timing', hostiles:'Hostile count',
    controls:'Controls guide', downed:'Downed prompt', wave:'Wave tracker', announcements:'PA & announcements',
    style:'Style bonuses', headshot:'Headshot feedback', landing:'Landing cue', messages:'Combat messages', aura_tint:'Aura tint',
    augment_art:'Card artwork', augment_details:'Card details', story:'Opening briefing', aura_start:'Aura activation',
    aura_end:'Aura expiry', explosion:'Explosive kills', subtitles:'Bottom subtitles',activation:'Aura activation',
    expiration:'Aura expiry',explosive_kill:'Explosive kills',voice:'Briefing',weapons:'Weapons',screams:'Screams',effects:'Effects'};
  const tabs = ['Builds','HUD & augments','Voice lines','Sounds','Mix','Controller'];
  let state, cfg, dirty = false, tab = 0, busy = false;
  async function api(path,obj) {
    const r = await fetch('/'+path, obj === undefined ? {} : {method:'POST',headers:{'X-Studio':'1'},body:obj instanceof File ? obj : JSON.stringify(obj)});
    const data = await r.json();
    if (!r.ok) throw Error(data.error || 'Studio could not connect');
    return data;
  }
  function note(text) { $('#dnote').textContent=text; }
  function changed() {dirty=true;note('Unsaved changes · Apply to the next game launch');}
  window.addEventListener('beforeunload', e=>{if(dirty){e.preventDefault();e.returnValue=true;}});
  async function save(){
    if(!dirty)return;
    const snapshot=JSON.stringify(cfg);
    const data=await api('save',{config:cfg,rev:state.rev});
    state.rev=data.rev;
    if(snapshot!==JSON.stringify(cfg))throw Error('More edits pending. Save again.');
    dirty=false;
    note('Saved to godot/data/studio.json · Restart the game to apply');
  }
  const toggles=(group,keys)=>'<div class="checks">'+keys.map(k=>'<label><input type="checkbox" data-setting="'+group+'.'+k+'" '+(cfg[group][k]?'checked':'')+'>'+esc(group==='voice' && k==='reload'?'Reload prompts':group==='voice' && k==='medals'?'Medal callouts':labels[k])+'</label>').join('')+'</div>';
  const slider=(group,k,name,min,max,step,unit)=>'<label class="fader"><span>'+name+'</span><input type="range" min="'+min+'" max="'+max+'" step="'+step+'" value="'+cfg[group][k]+'" data-setting="'+group+'.'+k+'"><output data-unit="'+unit+'">'+cfg[group][k]+unit+'</output></label>';
  const options=(choices,value)=>Object.entries(choices).map(([v,n])=>'<option value="'+esc(v)+'" '+(v===value?'selected':'')+'>'+esc(n)+'</option>').join('');
  const details=items=>'<ul>'+items.map(x=>'<li>'+esc(x)+'</li>').join('')+'</ul>';
  async function versions(){
    const v=await api('versions');
    $('#did').textContent='LOCAL  /  '+v.build;
    if(tab!==0)return;
    $('#dpanel').innerHTML=`<article><div class="drow"><h3>Current game</h3><button data-action="refresh">Refresh versions</button></div>
    <p class="path">${esc(v.root)}\\godot</p>
    <p>Launch current uses these files, including uncommitted edits. Local HEAD <code>${esc(v.head)}</code> · Last fetched main <code>${esc(v.origin)}</code></p>
    <div class="drow"><h3>Component versions</h3><small>Open a row for changes against main</small></div>
    ${v.components.map(c=>`<details><summary><b>${esc(c.name)} v${esc(c.revision)}</b><code>${esc(c.version)}</code><span>${esc(c.summary)}<small style="display:block">Last · ${esc(c.last)}</small></span><small>${esc(c.date.slice(0,10))}</small></summary>${details(c.changes)}</details>`).join('')}
    <p>v1.0 marks the initial main snapshot. New content gets a local revision. Compare IDs across machines. Dates show when Studio observed a local change or the reference date. Refresh after editing outside Studio.</p></article>
    <article><div class="drow"><h3>Reference build · ${esc(state.baseline)}</h3><button data-action="baseline">Launch reference</button></div>
    <p>Previous GitHub build with the 67 recordings. First launch imports a separate copy. Current settings stay in the working game.</p></article>
    <article><h3>Change history</h3><p>Local snapshots and recent Git commits. Only the two builds above have launch targets.</p>
    ${v.history.map(h=>`<details><summary><code>${esc(h.build)}</code><small>${esc(h.date.slice(0,10))}</small><span>${esc(h.changes[0])}${h.changes.length>1?' + '+(h.changes.length-1):''}</span></summary>${details(h.changes)}</details>`).join('')}</article>`;
  }
  function hud(){
    const keys=Object.keys(cfg.hud).filter(k=>typeof cfg.hud[k]==='boolean'&&!k.startsWith('augment'));
    return `<article><div class="drow"><h3>Combat HUD</h3><button data-action="all">Show all</button></div>
      <p>Reference captures with sample values. Changes appear on the next launch. F1 controls the guide and F4 controls medal text in game.</p>
      <div class="split"><a target="_blank" href="/preview/hud.png"><img alt="Combat HUD sample" src="/preview/hud.png"></a>${toggles('hud',keys)}</div>
      <h3>Medal callouts</h3><label>Position <select data-setting="hud.medal_position">${options({left:'Left · beside medals',center:'Center'},cfg.hud.medal_position)}</select></label>
      ${slider('hud','medal_seconds','Visible for',.1,8,.1,' s')}</article>
      <article><h3>Augment draft</h3><div class="split"><a target="_blank" href="/preview/augments.png"><img alt="Augment card sample" src="/preview/augments.png"></a>${toggles('hud',['augment_art','augment_details'])}</div></article>`;
  }
  function library(voice){
    const groups=voice?['activation','expiration','explosive_kill','voice']:['weapons','effects','screams'];
    return (voice?`<article><div class="drow"><h3>Dialogue</h3><label>Gameplay voice <select data-setting="voice.source">${options({auto:'Recording, then TTS',recorded:'Recordings only',tts:'Text to speech'},cfg.voice.source)}</select></label></div>
      ${toggles('voice',['story','aura_start','aura_end','explosion','medals','reload','subtitles'])}
      <p>F3 toggles gameplay speech. Reload and medal prompts use system speech. The briefing has its own timed track. The browser TTS preview may sound different from Godot.</p></article>`:'')+
      `<article><div class="drow"><h3>${voice?'Line library':'Sound library'}</h3><span id="dcount"></span></div>
      <p>Preview any original or replacement. Swap accepts 16-bit PCM WAV up to 48 MB. Keep briefing timing and spoken words aligned with captions.</p>
      <div class="drow"><select id="dgroup" aria-label="Category">${options(Object.fromEntries([['','All categories'],...groups.map(g=>[g,labels[g]])]),'')}</select><input type="search" placeholder="Search lines or files" id="dsearch" aria-label="Search library"></div>
      <div class="player"><span id="dtitle">Choose a clip</span><audio controls id="daudio"></audio></div><div id="dlist"></div></article>`;
  }
  function list(){
    const q=$('#dsearch').value.toLowerCase(), group=$('#dgroup').value;
    let rows=[];
    state.clips.forEach((c,i)=>{
      if((tab===2)!==Boolean(c.text||c.group==='voice') || group&&group!==c.group || !(c.file+' '+c.text).toLowerCase().includes(q))return;
      const swapped=cfg.sounds[c.key];
      rows.push(`<div class="clip" data-idx="${i}">
        ${c.text?`<input type="checkbox" aria-label="Enable ${esc(c.text)}" data-line="${i}" ${cfg.voice.disabled_lines.includes(c.text)?'':'checked'}>`:''}
        <div><b>${esc(c.text||c.file)}</b><small>${esc(labels[c.group]||c.group)} ${c.text?' · '+esc(c.file):''}${swapped?' · Custom '+esc(swapped.split('/').pop().slice(0,8)):''}</small></div>
        <button data-action="play">▶ Play</button>${c.text?'<button data-action="tts">TTS</button>':''}
        <button data-action="swap">Swap</button>${swapped?'<button data-action="original">Original</button><button data-action="reset">Restore</button>':''}</div>`);
    });
    $('#dlist').innerHTML=rows.join('')||'<p>No matches</p>';$('#dcount').textContent=rows.length+' clips';
  }
  function controller(){
    return `<article><div class="drow"><h3>Controller defaults</h3>
    <label>Stick layout <select data-setting="controller.layout">${options({standard:'Standard',southpaw:'Southpaw'},cfg.controller.layout)}</select></label></div>
    <p>Standard uses left stick to move and right stick to look. Southpaw swaps the sticks. Mouse and keyboard stay available.</p>
    ${slider('controller','speed','Look speed',60,420,10,' deg/s')}
    ${slider('controller','deadzone','Stick deadzone',.05,.45,.01,'')}
    <label><input type="checkbox" data-setting="controller.invert" ${cfg.controller.invert?'checked':''}> Invert vertical look</label>
    <p>Local changes in Settings > Controller take priority. Use Restore Studio Defaults there to clear them.</p></article>
    <article><h3>Steam Deck / gamepad</h3>
    <p>Use a gamepad layout in Steam Input. The game reads standard Xbox-style buttons and sticks.</p>
    <div class="checks">${['RT fire','LT or L3 sprint','LB melee','RB Pure Aura','A grab / release','B slide / land','X timed reload','Y swap weapon','R3 camera','D-pad up guide','Left cigar','Right handshake','Menu pause / skip','A confirm / B back','D-pad choose card','X reroll card'].map(t=>'<label>'+t+'</label>').join('')}</div></article>`;
  }
  function mix(){
    return `<article><h3>Dialogue priority</h3><p>Effects drop while speech plays, then return to their normal level. Changes apply on the next launch.</p>
    ${slider('mix','voice_db','Voice level',-80,12,1,' dB')}${slider('mix','sfx_db','Effects level',-80,12,1,' dB')}${slider('mix','duck_db','Effects during speech',-80,0,1,' dB')}
    <p id="dresult"></p><button data-action="defaults">Reset mix</button></article>`;
  }
  function result(){ $('#dresult').textContent='Effects during speech = '+(cfg.mix.sfx_db+cfg.mix.duck_db)+' dB relative to the original effects level. Set ducking to 0 dB to turn it off.'; }
  async function render(){
    root.querySelectorAll('[data-tab]').forEach(b=>b.setAttribute('aria-pressed',Number(b.dataset.tab)===tab));
    $('#dpanel').innerHTML=tab===0?'<p>Comparing game files…</p>':tab===1?hud():tab===4?mix():tab===5?controller():library(tab===2);
    if(tab===0)await versions();
    if(tab===2||tab===3)list();
    if(tab===4)result();
  }
  root.addEventListener('input',e=>{
    const el=e.target;
    if(el.id==='dsearch'||el.id==='dgroup')return list();
    if(el.dataset.setting){
      const [g,k]=el.dataset.setting.split('.');
      cfg[g][k]=el.type==='checkbox'?el.checked:el.type==='range'?Number(el.value):el.value;
      if(el.type==='range')el.nextElementSibling.textContent=el.value+el.nextElementSibling.dataset.unit;
      if(tab===4)result();changed();
    }else if(el.dataset.line){
      const t=state.clips[el.dataset.line].text;
      cfg.voice.disabled_lines=cfg.voice.disabled_lines.filter(x=>x!==t);
      if(!el.checked)cfg.voice.disabled_lines.push(t);
      changed();
    }
  });
  root.addEventListener('click',async e=>{
    const b=e.target.closest('button');if(!b||busy)return;
    try{
      if(b.dataset.tab){tab=Number(b.dataset.tab);return await render();}
      const action=b.dataset.action, c=state.clips[b.closest('.clip')?.dataset.idx];
      if(action==='all'){for(const k in cfg.hud)if(typeof cfg.hud[k]==='boolean')cfg.hud[k]=true;changed();return await render();}
      if(action==='defaults'){cfg.mix={voice_db:0,sfx_db:0,duck_db:-12};changed();return await render();}
      if(action==='refresh')return await versions();
      if(action==='swap'){
        const f=document.createElement('input');f.type='file';f.accept='.wav';
        f.onchange=async()=>{try{
          if(!f.files.length)return;
          busy=true;note('Checking replacement…');
          cfg.sounds[c.key]=(await api('upload',f.files[0])).path;changed();list();
        }catch(err){note(err.message);}finally{busy=false;}};f.click();return;
      }
      if(action==='reset'){delete cfg.sounds[c.key];list();changed();return;}
      if(c){
        const audio=$('#daudio');audio.pause();window.speechSynthesis?.cancel();
        $('#dtitle').textContent=c.file;
        if(action==='tts'){speechSynthesis.speak(new SpeechSynthesisUtterance(c.text));return;}
        audio.src=action==='original'||!cfg.sounds[c.key]?c.url:'/swap/'+cfg.sounds[c.key].split('/').pop();
        return await audio.play();
      }
      busy=true;
      if(action!=='baseline')await save();
      if(action==='save'){note('Saved · Applies on next launch');await versions();return;}
      note(action==='baseline'?'Preparing reference build…':'Starting current game…');
      const launch=await api('launch',{target:action});note(launch.message);
      await versions();
    }catch(err){note(err.message);}finally{busy=false;}
  });
  async function start(){
    state=await api('state');cfg=state.config;
    root.innerHTML=`<div class="drow"><div><small id="did">LOCAL GAME</small><h2>Game studio</h2></div>
      <div class="drow"><button data-action="save">Save settings</button><button data-action="current">▶ Launch current</button></div></div>
      <div id="dnote" role="status">Launch current saves pending settings first.</div>
      <div class="dtabs">${tabs.map((t,i)=>'<button data-tab="'+i+'">'+t+'</button>').join('')}</div><div id="dpanel"></div>`;
    await render();
  }
  start().catch(e=>{if($('#dnote'))note(e.message);else root.append(' '+e.message);});
})();
