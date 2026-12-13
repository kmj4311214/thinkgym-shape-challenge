import {games} from './catalog.js';
import {createChallenge} from './engine.js';
const base=Deno.env.get('SUPABASE_URL'),key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'content-type,apikey,authorization','Access-Control-Allow-Methods':'POST,OPTIONS','Content-Type':'application/json','Cache-Control':'no-store'};
const reply=(data,status=200)=>new Response(JSON.stringify(data),{status,headers:cors});
const hash=async value=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(value))),x=>x.toString(16).padStart(2,'0')).join('');
async function db(path,method='GET',body,prefer='return=representation'){const r=await fetch(base+'/rest/v1/'+path,{method,headers:{apikey:key,Authorization:'Bearer '+key,'Content-Type':'application/json',Prefer:prefer},...(body?{body:JSON.stringify(body)}:{})});if(!r.ok)throw Error('storage');const text=await r.text();return text?JSON.parse(text):null;}
async function member(req){const bearer=req.headers.get('authorization');if(!bearer)return null;const r=await fetch(base+'/auth/v1/user',{headers:{apikey:key,Authorization:bearer}});if(!r.ok)throw Error('auth');const u=await r.json();return (await db('focus_gold_accounts?user_id=eq.'+u.id+'&select=user_id,display_name&limit=1'))[0]||null;}
const validId=s=>typeof s==='string'&&/^[0-9a-f-]{36}$/.test(s);
Deno.serve(async req=>{if(req.method==='OPTIONS')return new Response(null,{headers:cors});if(req.method!=='POST')return reply({error:'POST 요청만 지원합니다.'},405);try{if(Number(req.headers.get('content-length')||0)>4096)return reply({error:'요청이 너무 큽니다.'},413);const text=await req.text();if(text.length>4096)return reply({error:'요청이 너무 큽니다.'},413);const body=JSON.parse(text);const profile=await member(req);const playerKey=profile?'account:'+profile.user_id:null;
 if(body.action==='points'){
  const name=profile?.display_name||(typeof body.name==='string'?body.name.normalize('NFC').trim().replace(/\s+/g,' '):'');
  if(name.length>20||/[<>\u0000-\u001f\u007f]/.test(name)||body.gameId&&!games.some(g=>g.id===body.gameId))return reply({error:'이름과 프로그램을 확인해주세요.'},400);
  const data=await db('rpc/focus_gold_points_snapshot','POST',{p_name:playerKey||name,p_game:body.gameId||null});
  data.participant.name=name;try{data.badges=await db('rpc/focus_gold_badges','POST',{p_name:playerKey||name});}catch{data.badges=null;}return reply(data);
 }
 if(body.action==='start'){
  if(!profile)return reply({message:'이름과 휴대폰 번호로 가입하고 로그인해주세요.'},401);
  const g=games.find(g=>g.id===body.gameId);const name=profile.display_name;
  if(!g||!name||name.length>20||/[<>\u0000-\u001f\u007f]/.test(name))return reply({error:'이름을 1~20자로 입력해주세요.'},400);
  const ip=req.headers.get('x-forwarded-for')?.split(',')[0]||req.headers.get('cf-connecting-ip')||'unknown';const ipHash=await hash(ip+key);
  const recent=await db('focus_gold_attempts?select=id&ip_hash=eq.'+ipHash+'&started_at=gte.'+encodeURIComponent(new Date(Date.now()-3600000).toISOString())+'&limit=120');if(recent.length>=120)return reply({error:'잠시 후 다시 시작해주세요.'},429);
  const c=createChallenge(g),token=Array.from(crypto.getRandomValues(new Uint8Array(32)),x=>x.toString(16).padStart(2,'0')).join('');
  const rows=await db('focus_gold_attempts','POST',{game_id:g.id,player_name:name,player_key:playerKey,token_hash:await hash(token),ip_hash:ipHash,answers:c.answers,min_duration_ms:Math.floor((2700+g.steps*(g.speed+160))*.9)});
  return reply({id:rows[0].id,token,initial:c.initial,plan:c.plan});
 }
 if(body.action==='answer'){
  if(!validId(body.id)||typeof body.token!=='string'||!/^[0-9a-f]{64}$/.test(body.token)||!Array.isArray(body.selected)||body.selected.length>2||!body.selected.every(x=>Number.isInteger(x)&&x>=0&&x<=100))return reply({error:'답안을 확인해주세요.'},400);
  let attempt=(await db('focus_gold_attempts?id=eq.'+body.id+'&token_hash=eq.'+await hash(body.token)+'&limit=1'))[0];if(!attempt)return reply({error:'검사 정보를 확인할 수 없습니다. 다시 시작해주세요.'},403);
  const elapsed=Date.now()-Date.parse(attempt.started_at);if(!attempt.finalized_at){if(elapsed<attempt.min_duration_ms)return reply({error:'검사 진행이 완료된 뒤 답을 제출해주세요.'},409);if(elapsed>86400000)return reply({error:'검사가 만료되었습니다. 다시 시작해주세요.'},410);
  }
  const data=await db('rpc/focus_gold_finish','POST',{p_id:body.id,p_token_hash:await hash(body.token),p_selected:body.selected});
  try{const b=await db('rpc/focus_gold_badges','POST',{p_name:attempt.player_key||attempt.player_name});data.newBadges=b.newAwards.map(a=>b.definitions.find(d=>d.id===a.badge_id)?.title).filter(Boolean);}catch{data.badgesPending=true;}return reply(data);
 }
 return reply({error:'지원하지 않는 요청입니다.'},400);
}catch(e){console.error('focus-gold-passes request failed',e instanceof SyntaxError?'invalid-json':'request-error');return reply({error:'기록 서버에 연결하지 못했습니다. 잠시 후 다시 시도해주세요.'},e instanceof SyntaxError?400:503);}});
