const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
export const badgeArt={
 first:{tier:'amber',edition:'01 · ORIGIN',concept:'빛의 궤도'},pass:{tier:'jade',edition:'02 · DISCOVERY',concept:'정확한 발견'},
 days3:{tier:'amber',edition:'03 · MOMENTUM',concept:'세 개의 결정'},days7:{tier:'jade',edition:'04 · BLOOM',concept:'일곱 빛의 개화'},days30:{tier:'celestial',edition:'05 · LEGACY',concept:'시간의 천문 장치'},
 explore3:{tier:'jade',edition:'06 · EXPLORER',concept:'집중의 나침반'},explore10:{tier:'celestial',edition:'07 · HORIZON',concept:'넓어지는 우주'},explore20:{tier:'celestial',edition:'08 · MASTERY',concept:'스무 면의 세계'},
 hard1:{tier:'violet',edition:'09 · FORTITUDE',concept:'깊은 집중의 방패'},hard3:{tier:'violet',edition:'10 · SOVEREIGN',concept:'도전자의 왕관'},comeback:{tier:'ember',edition:'11 · RESURGENCE',concept:'다시 날아오르는 불사조'},monthly8:{tier:'celestial',edition:'12 · LUNAR',concept:'여덟 별의 여정'}
};
const asset=id=>'/badges/v2/'+(Object.hasOwn(badgeArt,id)?id:'first')+'.jpg';
function medallion(b){return `<button class="collectible-art" type="button" data-badge-preview="${esc(b.id)}" aria-label="${esc(b.title)} 배지 크게 보기"><span class="collectible-halo"></span><img src="${asset(b.id)}" alt="" width="512" height="512" loading="lazy" decoding="async"><span class="collectible-zoom" aria-hidden="true">확대 보기 ↗</span></button>`;}
export function attachBadgePreviews(container,data){
 if(!data)return;
 container.querySelectorAll('[data-badge-preview]').forEach(button=>button.onclick=()=>{
 const b=data.definitions.find(x=>x.id===button.dataset.badgePreview);if(!b)return;
 const award=data.awards.find(a=>a.badge_id===b.id&&a.period_key===b.period),art=badgeArt[b.id];
 const dialog=document.createElement('dialog');dialog.className='collectible-dialog';dialog.dataset.tier=art?.tier||'amber';
 dialog.innerHTML=`<button type="button" class="collectible-close" aria-label="배지 미리보기 닫기">×</button><p class="eyebrow">FOCUS GOLD · ${art?.edition||'COLLECTION'}</p><div class="collectible-stage"><span></span><img src="${asset(b.id)}" width="512" height="512" alt="${esc(art?.concept||b.title)} 입체 트로피"></div><p class="collectible-concept">${esc(art?.concept||'집중의 성취')}</p><h2>${esc(b.title)}</h2><p>${esc(b.description)}</p><div class="collectible-achievement">${award?'✓ '+new Date(award.earned_at).toLocaleDateString('ko-KR',{timeZone:'Asia/Seoul'})+' 획득':`미획득 · ${b.value} / ${b.target}`}</div>${award?'':'<small>디자인 미리보기입니다. 조건을 달성하면 내 배지가 됩니다.</small>'}`;
 document.body.append(dialog);dialog.showModal();dialog.querySelector('.collectible-close').onclick=()=>dialog.close();dialog.onclose=()=>dialog.remove();
 });
}
export function badgeGallery(data,name){
 if(!data)return '<p class="muted">배지 기록을 불러오지 못했습니다. 포인트 조회를 다시 눌러주세요.</p>';
 const {definitions:defs,awards,month}=data;
 const owned=b=>awards.find(a=>a.badge_id===b.id&&a.period_key===b.period);
 const next=defs.filter(b=>!owned(b)).sort((a,b)=>b.value/b.target-a.value/a.target)[0];
 return `<section class="badge-journey" aria-label="집중 여정 배지"><div class="badge-heading"><div><p class="eyebrow">MY FOCUS JOURNEY</p><h3>${esc(name||'나')}의 집중 배지</h3><p>작은 도전으로 완성하는 나만의 트로피 컬렉션.</p></div><strong>${defs.filter(owned).length}<small> / ${defs.length} 현재 목표</small></strong></div>${next?`<div class="badge-next"><span>다음 목표 · <strong>${esc(next.title)}</strong></span><span>${esc(next.description)} · ${next.value}/${next.target}</span></div>`:'<p class="badge-next">모든 목표 달성! 다음 달에도 새로운 월간 여정을 시작해보세요.</p>'}<details class="badge-collection" open><summary>배지 보관함 · 전체 ${awards.length}개 획득</summary><div class="badge-grid">${defs.map(b=>{const a=owned(b);return `<article class="journey-badge collectible-card ${a?'earned':'locked'}" data-tier="${badgeArt[b.id]?.tier||'gold'}"><div class="collectible-top"><span>${badgeArt[b.id]?.edition||'FOCUS'}</span><span>${a?'획득 완료':'미획득'}</span></div>${medallion(b)}<small>${esc(b.group)}${b.period!=='lifetime'?' · '+esc(month):''}</small><h4>${esc(b.title)}</h4><p>${esc(b.description)}</p><progress max="${b.target}" value="${a?b.target:b.value}" aria-label="${esc(b.title)} 진행률"></progress><span>${a?'✓ '+new Date(a.earned_at).toLocaleDateString('ko-KR',{timeZone:'Asia/Seoul'})+' 획득':b.value+' / '+b.target+' · 도전 중'}</span></article>`;}).join('')}</div>${awards.some(a=>a.period_key!=='lifetime'&&a.period_key!==month)?`<div class="badge-archive"><h4>지난 월간 배지</h4>${awards.filter(a=>a.period_key!=='lifetime'&&a.period_key!==month).map(a=>`<span>◈ ${esc(a.period_key)} 이달의 집중 여정</span>`).join('')}</div>`:''}</details><details class="badge-guide"><summary>배지는 어떻게 얻나요?</summary><p>검사를 끝까지 진행하고 답을 제출해야 참여로 인정합니다. 참여일은 한국시간 기준 하루 한 번, 탐험·어려움 배지는 서로 다른 프로그램의 통과만 셉니다. 같은 경기를 반복해도 참여일과 프로그램 수는 늘어나지 않습니다.</p><p>참여일은 연속일 필요가 없습니다. 쉬는 날에도 획득한 배지는 사라지지 않습니다. 월간 배지는 매달 새롭게 도전하며 지난달 배지는 보관됩니다. 월간 목표는 8일 완주이며 정답 여부와 관계없습니다.</p><p>포인트 제도 도입 후 서버에서 확인된 경기 기록부터 반영합니다. 배지는 추가 포인트를 지급하지 않습니다. 로그인 회원은 계정별로 기록을 보관합니다. 이전 비회원 기록은 기존 이름 기준으로 남습니다.</p></details></section>`;
}

