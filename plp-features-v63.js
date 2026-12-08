/* PLP V63: despesas parceladas, encerramento da temporada, amistosos e regras de blinds */
(() => {
'use strict';
const BUILD='64';
const state={expenses:[],installments:[],friendlies:[],seasons:[],busy:false};
const $=id=>document.getElementById(id);
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const money=v=>new Intl.NumberFormat('pt-BR',{style:'currency',currency:'BRL'}).format(Number(v)||0);
const localDay=()=>{let d=new Date();return new Date(d.getTime()-d.getTimezoneOffset()*60000).toISOString().slice(0,10)};
const fmtDate=v=>v?String(v).slice(0,10).split('-').reverse().join('/'):'—';
function admin(){try{return Boolean(backendReady&&isAdmin&&supa)}catch(_){return false}}
function client(){try{return backendReady?supa:null}catch(_){return null}}
function toast(v){try{showToast(v)}catch(_){console.log('[PLP V63]',v)}}
function err(e){console.error('[PLP V63]',e);toast(e?.message||'Falha na operação. Tente novamente.')}
function ensureStyles(){
 if($('plpV63Style'))return;
 const s=document.createElement('style');s.id='plpV63Style';
 s.textContent=`
 .v63-panel{margin:12px 0;padding:15px;border:1px solid rgba(244,201,20,.24);background:linear-gradient(140deg,#151109,#090807);border-radius:18px;color:#f8f1de}
 .v63-panel h3{font-size:16px;margin:0 0 7px;color:#ffe36a}
 .v63-panel p{font-size:11px;color:#d0c5af;line-height:1.5}
 .v63-grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:11px}
 .v63-field{display:grid;gap:5px;margin-bottom:9px}
 .v63-field label{font-size:10px;color:#f7d85a;font-weight:800}
 .v63-field input,.v63-field textarea,.v63-field select{min-width:0;width:100%;padding:11px;border-radius:11px;border:1px solid #71602c;background:#100f0a;color:#fff;font-size:13px}
 .v63-field textarea{resize:vertical;min-height:95px}
 .v63-row{display:flex;gap:8px;flex-wrap:wrap;align-items:center}
 .v63-btn{padding:11px 15px;border:1px solid #d0a916;border-radius:12px;background:#f4c914;color:#181309;font-weight:900;font-size:12px}
 .v63-btn.secondary{background:#18150c;color:#ffe36a}
 .v63-btn.danger{background:#5a221b;color:#fff;border-color:#ce604a}
 .v63-btn:disabled{opacity:.5;cursor:wait}
 .v63-entry{display:flex;align-items:center;justify-content:space-between;gap:9px;padding:11px 2px;border-top:1px solid rgba(255,255,255,.1)}
 .v63-entry b{font-size:12px}.v63-entry small{display:block;color:#aaa18e;font-size:10px;margin-top:4px}
 .v63-entry .v63-side{text-align:right;display:grid;justify-items:end;gap:5px}
 .v63-entry .v63-side input{max-width:155px}
 .v63-meta{color:#c2b69c;font-size:10px}
 .v63-kpis{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:8px}
 .v63-kpis div{background:#0c0b09;padding:10px;border-radius:10px}
 .v63-kpis span{display:block;color:#b3a88d;font-size:9px}
 .v63-kpis b{display:block;color:#ffe36a;font-size:14px;margin-top:5px}
 .v63-notice{padding:10px;margin:11px 0;border-radius:10px;background:#251d0c;color:#e3d1a4;font-size:11px;line-height:1.45}
 .v63-stage-banner{margin:11px 0;padding:12px;border:1px solid #a17c1a;border-radius:13px;background:#1b160a;font-weight:800;color:#ffe36a}
 @media(max-width:520px){.v63-grid{grid-template-columns:1fr}.v63-kpis{grid-template-columns:1fr 1fr}.v63-entry{align-items:flex-start}}
 `;
 document.head.appendChild(s);
}
function screen(id,title,subtitle){
 const main=document.querySelector('main');if(!main||$(id))return;
 const sec=document.createElement('section');sec.className='screen';sec.id=id;
 sec.innerHTML=`<div class="screen-top"><div class="screen-top-inner"><img class="mini-logo" src="assets/plp-logo-v47.png" alt="PLP"><div><h2>${esc(title)}</h2><p>${esc(subtitle)}</p></div><button type="button" class="back-home" data-go="${id==='plpFriendsScreenV63'?'tournament':'admin'}">‹</button></div></div><div id="${id}Body"></div>`;
 main.appendChild(sec);
}
function ensureUI(){
 ensureStyles();
 const grid=document.querySelector('#admin .admin-grid');
 if(grid && !$('plpFeaturesAdminActionsV63')){
  const wrap=document.createElement('div');wrap.id='plpFeaturesAdminActionsV63';wrap.style.display='contents';
  wrap.innerHTML=`<button class="admin-action" data-go="plpExpensesAdminV63"><span class="ico">▤</span><span><b>Outras despesas</b><span>Lançar contas e parcelas</span></span></button>
  <button class="admin-action" data-go="plpSeasonAdminV63"><span class="ico">♛</span><span><b>Encerrar campeonato</b><span>Arquivar a temporada de 2026</span></span></button>
  <button class="admin-action" data-go="plpFriendsScreenV63"><span class="ico">♠</span><span><b>Amistosos</b><span>Criar partidas sem pontos no ranking</span></span></button>`;
  grid.appendChild(wrap);
 }
 screen('plpExpensesAdminV63','Outras despesas','Contas, vencimentos e parcelas');
 screen('plpSeasonAdminV63','Encerrar campeonato','Arquivo da temporada');
 screen('plpFriendsScreenV63','Amistosos','Partidas independentes do ranking oficial');
 const tournament=$('tournament');
 if(tournament && !$('plpFriendsShortcutV63')){
  const b=document.createElement('button');b.className='v63-btn secondary';b.id='plpFriendsShortcutV63';
  b.dataset.go='plpFriendsScreenV63';b.textContent='♠ Ver amistosos';b.style.marginBottom='12px';
  tournament.insertBefore(b,tournament.children[1]||null);
 }
 const finance=$('finance'),ledger=$('financeLedgerV33');
 if(finance && !$('plpExpensesPublicV63')){
  const div=document.createElement('div');div.id='plpExpensesPublicV63';div.className='v63-panel';
  if(ledger)ledger.insertAdjacentElement('afterend',div);
  else finance.appendChild(div);
 }
 const clock=$('clockToolsV24');
 if(clock && !$('plpClockSpeedV63')){
  const x=document.createElement('p');x.id='plpClockSpeedV63';x.className='v63-meta';
  x.textContent='Blinds: 20 min • com 3 jogadores ativos: 10 min';
  clock.appendChild(x);
 }
}
function renderExpenses(){
 const t=$('plpExpensesPublicV63');if(!t)return;
 const rows=state.installments,paid=rows.filter(x=>!!x.paid_on),open=rows.filter(x=>!x.paid_on);
 const paidValue=paid.reduce((a,x)=>a+Number(x.amount),0),dueValue=open.reduce((a,x)=>a+Number(x.amount),0);
 const byId=new Map(state.expenses.map(x=>[x.id,x]));
 const details=rows.slice().sort((a,b)=>a.due_date.localeCompare(b.due_date)||a.installment_number-b.installment_number).map(item=>{
  const exp=byId.get(item.expense_id);
  const overdue=!item.paid_on&&item.due_date<localDay();
  return `<div class="v63-entry"><div><b>${esc(exp?.description||'Despesa')}</b><small>${fmtDate(item.due_date)} • Parcela ${item.installment_number}/${exp?.installment_count||'?'} • ${item.paid_on?'Pago em '+fmtDate(item.paid_on):overdue?'VENCIDA':'A pagar'}</small></div><div class="v63-side"><b>${money(item.amount)}</b>${admin()?`<input type="date" class="v63-paid-date" aria-label="Data do pagamento" value="${item.paid_on||localDay()}" data-installment="${item.id}"><button type="button" class="v63-btn secondary" data-v63-payment="${item.id}">${item.paid_on?'Desfazer pagamento':'Marcar pago'}</button>`:''}</div></div>`;
 }).join('');
 t.innerHTML=`<h3>Outras despesas cadastradas</h3><p>Lançamentos adicionais feitos pela administração, com parcelas e vencimentos individuais.</p>
 <div class="v63-kpis"><div><span>Total lançado</span><b>${money(paidValue+dueValue)}</b></div><div><span>Já pago</span><b>${money(paidValue)}</b></div><div><span>A pagar</span><b>${money(dueValue)}</b></div></div>
 ${admin()?'<div class="v63-row" style="margin-top:12px"><button data-go="plpExpensesAdminV63" class="v63-btn">+ Lançar outra despesa</button></div>':''}
 <div class="v63-notice">Este controle é adicional ao extrato histórico, cuja base apresentada no aplicativo é de 18/09/2026. O saldo global somente será definitivo após conciliar as receitas e despesas antigas.</div>
 ${rows.length?details:'<p>Nenhuma despesa adicional cadastrada.</p>'}`;
}
async function loadExpenses(){
 const c=client();if(!c)return;
 const [a,b]=await Promise.all([
 c.from('plp_expenses').select('*').order('created_at',{ascending:false}),
 c.from('plp_expense_installments').select('*').order('due_date',{ascending:true})
 ]);
 if(a.error||b.error)throw a.error||b.error;
 state.expenses=a.data||[];state.installments=b.data||[];
 renderExpenses();
}
function renderExpenseAdmin(){
 const e=$('plpExpensesAdminV63Body');if(!e)return;
 if(!admin()){e.innerHTML='<div class="v63-panel">Acesso administrativo necessário.</div>';return}
 e.innerHTML=`<div class="v63-panel"><h3>Lançar outras despesas</h3>
 <div class="v63-grid"><div class="v63-field"><label>O que será pago?</label><input id="v63ExpDescription" placeholder="Ex.: compra de baralho" maxlength="180"></div>
 <div class="v63-field"><label>Valor total (R$)</label><input id="v63ExpTotal" type="number" min="0.01" step="0.01" placeholder="150,00"></div>
 <div class="v63-field"><label>Data do primeiro pagamento</label><input id="v63ExpDue" type="date" value="${localDay()}"></div>
 <div class="v63-field"><label>Número de parcelas</label><input id="v63ExpCount" type="number" min="1" max="60" step="1" value="1"></div></div>
 <div class="v63-field"><label>Observações (opcional)</label><textarea id="v63ExpNotes" placeholder="Detalhes da compra ou do pagamento"></textarea></div>
 <p>Parcelas mensais serão distribuídas automaticamente; o último valor absorve eventuais centavos.</p>
 <button type="button" class="v63-btn" id="v63CreateExpense">Salvar despesa</button></div>
 <div class="v63-panel"><h3>Controle de pagamentos</h3><p>Marque cada parcela como paga no extrato financeiro.</p><button data-go="finance" class="v63-btn secondary">Abrir extrato</button></div>`;
 $('v63CreateExpense')?.addEventListener('click',saveExpense);
}
async function saveExpense(){
 if(!admin()||state.busy)return;
 const description=$('v63ExpDescription')?.value?.trim(),total=Number($('v63ExpTotal')?.value),count=Number($('v63ExpCount')?.value),due=$('v63ExpDue')?.value,notes=$('v63ExpNotes')?.value||'';
 if(!description||description.length<3||!Number.isFinite(total)||total<=0||!Number.isInteger(count)||count<1||count>60||!due){toast('Preencha a descrição, valor, data e parcelas.');return}
 const button=$('v63CreateExpense');state.busy=true;if(button)button.disabled=true;
 try{
  const {error}=await client().rpc('plp_admin_create_expense',{p_description:description,p_total:total,p_installments:count,p_first_due:due,p_notes:notes});
  if(error)throw error;
  await loadExpenses();renderExpenseAdmin();toast('Despesa e parcelas salvas.');
 }catch(e){err(e)}finally{state.busy=false;if(button)button.disabled=false}
}
async function markPaid(id){
 if(!admin()||state.busy)return;
 const item=state.installments.find(x=>x.id===id);if(!item)return;
 const chosen=document.querySelector(`[data-installment="${id}"]`)?.value||localDay();
 const paidOn=item.paid_on?null:chosen;
 if(!paidOn&&!confirm('Desfazer o pagamento desta parcela?'))return;
 if(!item.paid_on&&!chosen)return toast('Informe a data do pagamento.');
 try{
  state.busy=true;
  const {error}=await client().rpc('plp_admin_set_expense_paid',{p_installment_id:id,p_paid_on:paidOn});
  if(error)throw error;await loadExpenses();toast(item.paid_on?'Pagamento estornado.':'Parcela marcada como paga.');
 }catch(e){err(e)}finally{state.busy=false}
}
function renderSeason(){
 const root=$('plpSeasonAdminV63Body');if(!root)return;
 const season=state.seasons.find(x=>x.season===2026);
 const closed=season?.status==='closed';
 root.innerHTML=`<div class="v63-panel"><h3>Temporada 2026</h3>
 <div class="v63-stage-banner">${closed?'ENCERRADA E ARQUIVADA':'ABERTA • aguardando encerramento administrativo'}</div>
 <p>Encerrar o campeonato registra sua conclusão e bloqueia novas etapas oficiais de 2026. As etapas já finalizadas, as pontuações e as correções administrativas permanecem disponíveis.</p>
 <p>Histórico especial: ${esc(season?.special_final_label||'Copa do Brasil e Libertadores (identificar ao encerrar)')}</p>
 ${admin()?`<div class="v63-field"><label>Rodada / evento final especial</label><input id="v63FinalEvent" maxlength="140" value="${esc(season?.special_final_label||'Copa do Brasil e Libertadores')}"></div>
 <div class="v63-field"><label>Observação do encerramento</label><textarea id="v63SeasonNote" placeholder="Registro histórico (opcional)">${esc(season?.closure_note||'')}</textarea></div>
 <button class="v63-btn ${closed?'secondary':'danger'}" id="v63CloseSeason">${closed?'Reabrir temporada 2026':'Encerrar campeonato 2026'}</button>`:''}
 ${closed?`<p>Encerrado em ${esc(new Date(season.closed_at).toLocaleString('pt-BR'))}</p>`:''}</div>`;
 $('v63CloseSeason')?.addEventListener('click',async()=>{
 if(!admin()||state.busy)return;
 const close=!closed;
 if(close&&!confirm('Encerrar a temporada 2026? Os rankings permanecem salvos e nao sera possivel criar novas etapas oficiais em 2026.'))return;
 if(!close&&!confirm('Reabrir a temporada 2026 para novos lancamentos?'))return;
 const button=$('v63CloseSeason');state.busy=true;button.disabled=true;
 try{
  const {error}=await client().rpc('plp_admin_set_season_status',{p_season:2026,p_close:close,p_special_final:$('v63FinalEvent')?.value||'',p_note:$('v63SeasonNote')?.value||''});
  if(error)throw error;await loadSeasons();toast(close?'Temporada encerrada e arquivada.':'Temporada reaberta.');
 }catch(e){err(e)}finally{state.busy=false;button.disabled=false}
 });
}
async function loadSeasons(){
 const c=client();if(!c)return;
 const r=await c.from('plp_seasons').select('*').order('season',{ascending:false});
 if(r.error)throw r.error;state.seasons=r.data||[];renderSeason();
}
function renderFriendlies(){
 const root=$('plpFriendsScreenV63Body');if(!root)return;
 const entries=state.friendlies.map(f=>{
 const people=Array.isArray(f.participants)?f.participants:[];
 let actions='';
 if(admin()&&f.status==='scheduled')actions=`<button type="button" class="v63-btn" data-v63-start="${f.id}">Iniciar amistoso e blinds</button>`;
 if(admin()&&f.status==='playing')actions=`<select aria-label="Escolha o vencedor" id="v63Winner${f.id}" style="max-width:180px;background:#141109;color:#fff;border:1px solid #b48f28;padding:9px">${people.map(p=>`<option value="${esc(p)}">${esc(p)}</option>`).join('')}</select><button type="button" class="v63-btn" data-v63-finish="${f.id}">Encerrar e salvar vencedor</button>`;
 return `<div class="v63-panel"><div class="v63-row" style="justify-content:space-between"><h3>${esc(f.title)}</h3><b>${f.status==='finished'?'ENCERRADO':f.status==='playing'?'EM JOGO':'AGENDADO'}</b></div>
 <p>${fmtDate(f.played_on)} ${f.location?'• '+esc(f.location):''} • ${people.length} participantes</p>
 <div class="v63-meta">${people.map(esc).join(' · ')}</div>
 ${f.winner?`<div class="v63-stage-banner">Vencedor: ${esc(f.winner)}</div>`:''}
 ${actions?'<div class="v63-row" style="margin-top:14px">'+actions+'</div>':''}</div>`;
 }).join('');
 root.innerHTML=`${admin()?`<div class="v63-panel"><h3>Novo amistoso</h3><p>Um jogo amistoso não altera o BR, o ranking geral nem o Jackpot da Libertadores.</p>
 <div class="v63-grid"><div class="v63-field"><label>Nome do amistoso</label><input id="v63FriendlyName" value="Amistoso PLP" maxlength="100"></div>
 <div class="v63-field"><label>Data</label><input id="v63FriendlyDate" type="date" value="${localDay()}"></div>
 <div class="v63-field"><label>Local (opcional)</label><input id="v63FriendlyLocation" placeholder="Onde será o jogo?"></div></div>
 <div class="v63-field"><label>Jogadores (um por linha)</label><textarea id="v63FriendlyPlayers" placeholder="DU&#10;Mauricio&#10;Fabeta"></textarea></div>
 <button id="v63NewFriendly" type="button" class="v63-btn">Criar amistoso</button></div>`:''}
 ${entries||'<div class="v63-panel"><p>Nenhum amistoso cadastrado.</p></div>'}`;
 $('v63NewFriendly')?.addEventListener('click',createFriendly);
}
async function loadFriendlies(){
 const c=client();if(!c)return;
 const r=await c.from('plp_friendlies').select('*').order('played_on',{ascending:false});
 if(r.error)throw r.error;state.friendlies=r.data||[];renderFriendlies();
}
async function createFriendly(){
 if(!admin()||state.busy)return;
 const title=$('v63FriendlyName')?.value.trim(),date=$('v63FriendlyDate')?.value,location=$('v63FriendlyLocation')?.value;
 const players=($('v63FriendlyPlayers')?.value||'').split(/[\r\n;,]+/).map(x=>x.trim()).filter(Boolean);
 if(!title||!date||players.length<2)return toast('Informe nome, data e pelo menos dois jogadores.');
 const button=$('v63NewFriendly');state.busy=true;button.disabled=true;
 try{
  const {error}=await client().rpc('plp_admin_create_friendly',{p_title:title,p_played_on:date,p_location:location,p_participants:players});
  if(error)throw error;await loadFriendlies();toast('Amistoso registrado, sem pontos no ranking.');
 }catch(e){err(e)}finally{state.busy=false;button.disabled=false}
}
async function startFriendly(id){
 if(!admin()||state.busy||!confirm('Iniciar este amistoso? O Blind Clock oficial sera usado durante a partida.'))return;
 state.busy=true;
 try{const {error}=await client().rpc('plp_admin_start_friendly',{p_id:id});if(error)throw error;
  await loadFriendlies();toast('Amistoso iniciado. Blind Clock sincronizado.');}
 catch(e){err(e)}finally{state.busy=false}
}
async function finishFriendly(id){
 if(!admin()||state.busy)return;
 const winner=$('v63Winner'+id)?.value;
 if(!winner||!confirm('Encerrar o amistoso e registrar '+winner+' como vencedor?'))return;
 state.busy=true;
 try{const {error}=await client().rpc('plp_admin_finish_friendly',{p_id:id,p_winner:winner});if(error)throw error;
 await loadFriendlies();toast('Amistoso encerrado e vencedor salvo.');}
 catch(e){err(e)}finally{state.busy=false}
}
function paintClockSpeed(){
 const x=$('plpClockSpeedV63');if(!x)return;
 try{
  const mode=Number(remoteClock?.level_seconds)||1200;
  x.textContent=`Duração de cada nível: ${Math.round(mode/60)} min. Quando restam 3 jogadores, o relógio passa automaticamente a 10 min por nível.`;
 }catch(_){}
}
function bind(){
 document.addEventListener('click',event=>{
  const g=event.target.closest?.('[data-go]')?.dataset.go;
  if(g==='plpExpensesAdminV63'){renderExpenseAdmin();loadExpenses().catch(err)}
  if(g==='plpSeasonAdminV63'){loadSeasons().catch(err)}
  if(g==='plpFriendsScreenV63'){loadFriendlies().catch(err)}
  if(g==='finance')setTimeout(()=>loadExpenses().catch(err),120);
  const paid=event.target.closest?.('[data-v63-payment]')?.dataset.v63Payment;
  if(paid)void markPaid(paid);
  const start=event.target.closest?.('[data-v63-start]')?.dataset.v63Start;
  if(start)void startFriendly(start);
  const finish=event.target.closest?.('[data-v63-finish]')?.dataset.v63Finish;
  if(finish)void finishFriendly(finish);
 });
}
function init(){
 ensureUI();bind();
 let attempts=0;
 const check=setInterval(()=>{ensureUI();paintClockSpeed();if(++attempts>=150)clearInterval(check)},200);
 setInterval(paintClockSpeed,3000);
 setTimeout(()=>{loadExpenses().catch(err);loadSeasons().catch(err);loadFriendlies().catch(err)},1500);
 window.PLP_FEATURES_V63={build:BUILD,refresh:async()=>{await Promise.all([loadExpenses(),loadSeasons(),loadFriendlies()]);paintClockSpeed()}};
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',init,{once:true});else init();
})();