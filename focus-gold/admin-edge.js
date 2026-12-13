const base=Deno.env.get('SUPABASE_URL'),key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'content-type,apikey,authorization','Access-Control-Allow-Methods':'POST,OPTIONS','Content-Type':'application/json','Cache-Control':'no-store'};
const reply=(data,status=200)=>new Response(JSON.stringify(data),{status,headers:cors});
async function db(path,body){const r=await fetch(base+'/rest/v1/'+path,{method:body?'POST':'GET',headers:{apikey:key,Authorization:'Bearer '+key,'Content-Type':'application/json'},...(body?{body:JSON.stringify(body)}:{})});if(!r.ok)throw Error('storage');return r.json();}
Deno.serve(async req=>{
 if(req.method==='OPTIONS')return new Response(null,{headers:cors});if(req.method!=='POST')return reply({message:'POST 요청만 지원합니다.'},405);
 try{
 const text=await req.text();if(text.length>4096)return reply({message:'요청이 너무 큽니다.'},413);const b=JSON.parse(text);
 if(b.action==='login'){
 const id=typeof b.id==='string'?b.id.trim().toLowerCase():'';if(!/^[a-z0-9_]{3,30}$/.test(id)||typeof b.password!=='string'||b.password.length<8||b.password.length>100)return reply({message:'관리자 아이디와 비밀번호를 확인해주세요.'},400);
 const hash=async s=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s))),x=>x.toString(16).padStart(2,'0')).join('');
 const allowed=await db('rpc/focus_gold_auth_limit',{p_ip:await hash((req.headers.get('x-forwarded-for')?.split(',')[0]||'unknown')+key),p_phone:await hash('admin:'+id+key)});if(!allowed)return reply({message:'시도 횟수가 많습니다. 15분 후 다시 시도해주세요.'},429);
 const logins=await db('focus_gold_admin_logins?login_id=eq.'+encodeURIComponent(id)+'&select=user_id,auth_email&limit=1');const member=logins[0]&&await db('focus_gold_admins?user_id=eq.'+logins[0].user_id+'&select=user_id&limit=1');if(!member?.length)return reply({message:'관리자 아이디 또는 비밀번호를 확인해주세요.'},400);
 const r=await fetch(base+'/auth/v1/token?grant_type=password',{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({email:logins[0].auth_email,password:b.password})});if(!r.ok)return reply({message:'관리자 아이디 또는 비밀번호를 확인해주세요.'},400);return reply(await r.json());
 }
 const bearer=req.headers.get('authorization');if(!bearer?.startsWith('Bearer '))return reply({message:'관리자 로그인이 필요합니다.'},401);
 const auth=await fetch(base+'/auth/v1/user',{headers:{apikey:key,Authorization:bearer}});if(!auth.ok)return reply({message:'로그인이 만료되었습니다. 다시 로그인해주세요.'},401);
 const u=await auth.json();const admins=await db('focus_gold_admins?user_id=eq.'+encodeURIComponent(u.id)+'&select=user_id&limit=1');
 if(!admins.length)return reply({message:'관리자 권한이 없는 계정입니다.'},403);
 if(b.action==='access')return reply({name:u.user_metadata?.display_name||'관리자'});
 const offset=Number.isInteger(b.offset)&&b.offset>=0&&b.offset<=1000000?b.offset:0;
 if(b.action==='snapshot'){
  if(typeof b.search!=='string'||b.search.length>40||![0,7,30].includes(b.days)||!['points','badges','plays','recent'].includes(b.sort)||b.gameId&&!/^[a-z0-9-]{1,40}$/.test(b.gameId))return reply({message:'조회 조건을 확인해주세요.'},400);
  return reply(await db('rpc/focus_gold_admin_snapshot',{p_search:b.search.trim(),p_days:b.days,p_offset:offset,p_sort:b.sort,p_game:b.gameId||null}));
 }
 if(b.action==='detail'&&typeof b.player==='string'&&b.player.length<=100){const data=await db('rpc/focus_gold_admin_detail',{p_player:b.player,p_offset:offset});return data?reply(data):reply({message:'참여자를 찾을 수 없습니다.'},404);}
 return reply({message:'지원하지 않는 요청입니다.'},400);
 }catch{return reply({message:'관리자 정보를 불러오지 못했습니다. 잠시 후 다시 시도해주세요.'},503);}
});
