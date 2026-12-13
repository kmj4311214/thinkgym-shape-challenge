const URL='https://yokxfuuporzjctrgxvlp.supabase.co';
const KEY='sb_publishable_zLtxxdMS5ykF4XnKW6EzZQ_oqZ-y0f0';
let session;try{session=JSON.parse(localStorage.getItem('fg-session'))}catch{}
export const user=()=>session?.user;
async function request(path,{body,method='GET',token}={}){const r=await fetch(URL+path,{method,headers:{apikey:KEY,'Content-Type':'application/json',...(method==='POST'&&path.startsWith('/rest/')?{Prefer:'resolution=ignore-duplicates,return=minimal'}:{}),...(token?{Authorization:'Bearer '+token}:{})},...(body?{body:JSON.stringify(body)}:{})});let data;try{data=await r.json()}catch{}if(!r.ok)throw Error(data?.msg||data?.error_description||data?.message||'클라우드 요청에 실패했습니다.');return data;}
function remember(s){s.expires_at=s.expires_at||Math.floor(Date.now()/1000)+(s.expires_in||3600);session=s;localStorage.setItem('fg-session',JSON.stringify(s))}
export const playerName=()=>session?.profile?.name||session?.user?.user_metadata?.display_name||'';
export async function login(phone,password,signup=false,name=''){const s=await request('/functions/v1/focus-gold-account',{method:'POST',body:{action:signup?'signup':'login',phone,password,name}});remember(s);return true;}
async function token(){if(!session?.access_token)throw Error('로그인이 필요합니다.');if((session.expires_at||0)*1000<Date.now()+60000){try{remember({...await request('/auth/v1/token?grant_type=refresh_token',{method:'POST',body:{refresh_token:session.refresh_token}}),profile:session.profile})}catch(e){logout();throw e}}return session.access_token;}
export function logout(){const t=session?.access_token;session=null;localStorage.removeItem('fg-session');if(t)request('/auth/v1/logout',{method:'POST',token:t}).catch(()=>{})}
export async function saveResult(result){const t=await token();await request('/rest/v1/focus_gold_results?on_conflict=id',{method:'POST',token:t,body:{id:result.id,user_id:session.user.id,game_id:result.gameId,correct:result.correct,response_ms:result.responseMs,created_at:result.date}});}
export async function loadResults(){const t=await token();return (await request('/rest/v1/focus_gold_results?select=id,game_id,correct,response_ms,created_at&order=created_at.desc&limit=500',{token:t})).map(r=>({id:r.id,gameId:r.game_id,correct:r.correct,responseMs:r.response_ms,date:r.created_at,synced:true}));}
export async function cloudCatalog(){return request('/rest/v1/focus_gold_programs?select=id&limit=30');}
async function mission(body){return request('/functions/v1/focus-gold-passes',{method:'POST',body,...(user()?{token:await token()}:{})});}
export const startMission=(gameId,name)=>mission({action:'start',gameId,name});
export const completeMission=(attempt,selected)=>mission({action:'answer',id:attempt.id,token:attempt.token,selected});
export const pointsSnapshot=(name,gameId)=>mission({action:'points',name,gameId});
export const passList=(gameId,offset=0)=>request('/rest/v1/focus_gold_passes?select=player_name,passed_at&game_id=eq.'+encodeURIComponent(gameId)+'&order=passed_at.desc,attempt_id.desc&limit=20&offset='+offset);
