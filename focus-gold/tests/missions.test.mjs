import test from 'node:test';import assert from 'node:assert/strict';
import {games} from '../catalog.js';import {createChallenge,swap,correct} from '../engine.js';
test('server-issued plans replay to the same answer for every program',()=>{for(const g of games)for(let i=0;i<20;i++){const c=createChallenge(g);let state=c.initial;for(const pairs of c.plan)for(const [a,b] of pairs)state=swap(state,a,b);assert.equal(c.plan.length,g.steps);assert.equal(correct(g,state,c.answers),true,g.id);}});
