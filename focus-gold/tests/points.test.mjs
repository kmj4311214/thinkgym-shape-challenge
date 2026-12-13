import test from 'node:test';import assert from 'node:assert/strict';import {readFile} from 'node:fs/promises';
import {progress} from '../points.js';
test('visible badge thresholds use earned cumulative points',()=>{assert.equal(progress(0).name,'첫걸음');assert.equal(progress(9).next.at,10);assert.equal(progress(10).name,'집중 새싹');assert.equal(progress(30).name,'꾸준한 도전자');assert.equal(progress(100).name,'집중 마스터');assert.equal(progress(140).next,null)});
test('game interface has no original reels link',async()=>{const source=await readFile(new URL('../app.js',import.meta.url),'utf8');assert.doesNotMatch(source,/원본 릴스 보기|instagram\.com|href="\$\{g\.source\}"/)});
