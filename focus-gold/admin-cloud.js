const base='https://yokxfuuporzjctrgxvlp.supabase.co',key='sb_publishable_zLtxxdMS5ykF4XnKW6EzZQ_oqZ-y0f0';
let session;try{session=JSON.parse(sessionStorage.getItem('fg-admin-session'));}catch{}
function remember(s){session={...s,expires_at:s.expires_at||Math.floor(Date.now()/1000)+(s.expires_in||3600)};sessionStorage.setItem('fg-admin-session',JSON.stringify(session));}
async function request(path,body,bearer){const r=await fetch(base+path,{method:'POST',headers:{apikey:key,'Content-Type':'application/json',...(bearer?{Authorization:'Bearer '+bearer}:{})},body:JSON.stringify(body)});const data=await r.json();if(!r.ok){const e=Error(data.message||data.error_description||'관리자 서버에 연결하지 못했습니다.');e.status=r.status;throw e;}return data;}
export const signedIn=()=>!!session?.access_token;
export async function login(id,password){const s=await request('/functions/v1/focus-gold-admin',{action:'login',id,password});await request('/functions/v1/focus-gold-admin',{action:'access'},s.access_token);remember(s);}
export async function query(body){if(!session)throw Error('관리자 로그인이 필요합니다.');if(session.expires_at*1000<Date.now()+60000){try{remember(await request('/auth/v1/token?grant_type=refresh_token',{refresh_token:session.refresh_token}));}catch{clear();throw Error('로그인이 만료되었습니다. 다시 로그인해주세요.');}}try{return await request('/functions/v1/focus-gold-admin',body,session.access_token);}catch(e){if([401,403].includes(e.status))clear();throw e;}}
function clear(){session=null;sessionStorage.removeItem('fg-admin-session');}
export function logout(){const t=session?.access_token;clear();if(t)request('/auth/v1/logout?scope=local',{},t).catch(()=>{});}
