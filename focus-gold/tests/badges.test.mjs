import test from 'node:test';
import assert from 'node:assert/strict';
import {badgeGallery,badgeArt} from '../badges.js';
import {stat} from 'node:fs/promises';
test('badges escape names, preserve past monthly awards, and recommend next goal',()=>{
 const data={month:'2026-12',definitions:[{id:'first',title:'첫 집중',group:'시작',symbol:'✦',description:'1회 완주',target:1,value:1,period:'lifetime'},{id:'monthly8',title:'월간',group:'월간',symbol:'◈',description:'8일',target:8,value:2,period:'2026-12'}],awards:[{badge_id:'first',period_key:'lifetime',earned_at:'2026-12-01T00:00:00Z'},{badge_id:'monthly8',period_key:'2026-11',earned_at:'2026-11-10T00:00:00Z'}]};
 const html=badgeGallery(data,'<script>');assert.ok(!html.includes('<script>'));assert.ok(html.includes('&lt;script&gt;'));assert.ok(html.includes('2026-11 이달의 집중 여정'));assert.ok(html.includes('2 / 8'));assert.ok(html.includes('다음 목표'));assert.ok(html.includes('전체 2개 획득'));
});
test('badge request failure has a retry instruction',()=>assert.match(badgeGallery(null,'test'),/다시/));
test('all twelve achievements have distinct optimized artwork assets',async()=>{
 const ids=Object.keys(badgeArt);assert.equal(ids.length,12);assert.equal(new Set(ids.map(id=>badgeArt[id].concept)).size,12);
 for(const id of ids){const asset=await stat(new URL('../badges/v2/'+id+'.jpg',import.meta.url));assert.ok(asset.size>1000);assert.ok(asset.size<200000);}
 const data={month:'2026-12',definitions:[{id:'first',title:'첫 집중',group:'시작',description:'1회',target:1,value:0,period:'lifetime'}],awards:[]};
 const html=badgeGallery(data,'회원');assert.match(html,/첫 집중 배지 크게 보기/);assert.match(html,/\/badges\/v2\/first.jpg/);assert.match(html,/미획득/);
});
