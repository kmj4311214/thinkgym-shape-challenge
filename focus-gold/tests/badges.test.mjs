import test from 'node:test';
import assert from 'node:assert/strict';
import {badgeGallery} from '../badges.js';
test('badges escape names, preserve past monthly awards, and recommend next goal',()=>{
 const data={month:'2026-12',definitions:[{id:'first',title:'첫 집중',group:'시작',symbol:'✦',description:'1회 완주',target:1,value:1,period:'lifetime'},{id:'monthly8',title:'월간',group:'월간',symbol:'◈',description:'8일',target:8,value:2,period:'2026-12'}],awards:[{badge_id:'first',period_key:'lifetime',earned_at:'2026-12-01T00:00:00Z'},{badge_id:'monthly8',period_key:'2026-11',earned_at:'2026-11-10T00:00:00Z'}]};
 const html=badgeGallery(data,'<script>');assert.ok(!html.includes('<script>'));assert.ok(html.includes('&lt;script&gt;'));assert.ok(html.includes('2026-11 이달의 집중 여정'));assert.ok(html.includes('2 / 8'));assert.ok(html.includes('다음 목표'));assert.ok(html.includes('전체 2개 획득'));
});
test('badge request failure has a retry instruction',()=>assert.match(badgeGallery(null,'test'),/다시/));
