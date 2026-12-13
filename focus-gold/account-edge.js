const base=Deno.env.get('SUPABASE_URL'),key=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'content-type,apikey,authorization','Access-Control-Allow-Methods':'POST,OPTIONS','Content-Type':'application/json','Cache-Control':'no-store'};
const reply=(data,status=200)=>new Response(JSON.stringify(data),{status,headers:cors});
const hash=async s=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s))),x=>x.toString(16).padStart(2,'0')).join('');
async function request(path,method='GET',body){const r=await fetch(base+path,{method,headers:{apikey:key,Authorization:'Bearer '+key,'Content-Type':'application/json',Prefer:'return=representation'},...(body?{body:JSON.stringify(body)}:{})});const data=await r.json().catch(()=>null);if(!r.ok)throw Error('request');return data;}
Deno.serve(async req=>{
 if(req.method==='OPTIONS')return new Response(null,{headers:cors});if(req.method!=='POST')return reply({message:'POST 요청만 지원합니다.'},405);
 let reserved,created;
 try{
 const text=await req.text();if(text.length>4096)return reply({message:'요청이 너무 큽니다.'},413);
 const b=JSON.parse(text),phone=String(b.phone||'').replace(/[\s-]/g,'').replace(/^\+82/,'0'),password=b.password;
 const name=typeof b.name==='string'?b.name.normalize('NFC').trim().replace(/\s+/g,' '):'';
 if(!['signup','login'].includes(b.action)||!/^010\d{8}$/.test(phone)||typeof password!=='string'||password.length<8||new TextEncoder().encode(password).length>72)return reply({message:'010으로 시작하는 휴대폰 번호와 8자 이상, 72바이트 이하 비밀번호를 입력해주세요.'},400);
 if(b.action==='signup'&&(!name||name.length>20||/[<>\u0000-\u001f\u007f]/.test(name)))return reply({message:'이름을 1~20자로 입력해주세요.'},400);
 const ip=req.headers.get('x-forwarded-for')?.split(',')[0]||'unknown';
 const allowed=await request('/rest/v1/rpc/focus_gold_auth_limit','POST',{p_ip:await hash(ip+key),p_phone:await hash(phone+key)});
 if(!allowed)return reply({message:'시도 횟수가 많습니다. 15분 후 다시 시도해주세요.'},429);
 let profile;
 if(b.action==='signup'){
  reserved=(await request('/rest/v1/focus_gold_accounts','POST',{phone,display_name:name}))[0];
  // A random internal identifier lets this app use password Auth without changing shared project providers.
  // No email is collected or sent. The supplied phone is deliberately NOT marked as verified.
  const u=await request('/auth/v1/admin/users','POST',{email:reserved.id+'@accounts.focus-gold.invalid',password,email_confirm:true,app_metadata:{focus_gold:true},user_metadata:{display_name:name}});
  created=u.id;profile=(await request('/rest/v1/focus_gold_accounts?id=eq.'+reserved.id,'PATCH',{user_id:u.id}))[0];
 }else profile=(await request('/rest/v1/focus_gold_accounts?phone=eq.'+phone+'&select=id,user_id,display_name'))[0];
 if(!profile?.user_id)return reply({message:'휴대폰 번호 또는 비밀번호를 확인해주세요.'},400);
 const s=await request('/auth/v1/token?grant_type=password','POST',{email:profile.id+'@accounts.focus-gold.invalid',password});
 return reply({...s,profile:{name:profile.display_name}});
 }catch{
 if(reserved){try{if(created)await request('/auth/v1/admin/users/'+created,'DELETE');await request('/rest/v1/focus_gold_accounts?id=eq.'+reserved.id,'DELETE');}catch{}}
 return reply({message:'가입 또는 로그인에 실패했습니다. 번호·비밀번호를 확인해주세요. 이미 가입한 번호는 로그인해주세요.'},400);
 }
});
