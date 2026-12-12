import test from 'node:test';import assert from 'node:assert/strict';
test('entry starts music, a correct-answer fanfare replaces it, and navigation cancels pending audio',async()=>{
 const notes=[];const param=()=>({value:0,setValueAtTime(){},linearRampToValueAtTime(){},exponentialRampToValueAtTime(){}});
 class AudioContext{state='running';currentTime=0;destination={};async resume(){}createGain(){return {gain:param(),connect(){},disconnect(){}}}createOscillator(){const voice={frequency:param(),connect(){},disconnect(){},start(){notes.push(voice.frequency.value)},stop(){}};return voice;}}
 globalThis.window={AudioContext,addEventListener(){}};globalThis.document=new EventTarget();document.hidden=false;const prefs=new Map([['fg-music','off']]);globalThis.localStorage={getItem:k=>prefs.get(k),setItem:(k,v)=>prefs.set(k,v)};
 const music=await import('../music.js');try{
 assert.equal(music.status().enabled,false);assert.equal(await music.start({force:true}),true);assert.equal(music.status().kind,'background');const backgroundNotes=notes.length;
 assert.equal(await music.celebrate(),true);assert.equal(music.status().kind,'award');assert.ok(notes.length>backgroundNotes+20);music.stop();assert.equal(music.status().playing,false);
 const pending=music.start();music.stop();assert.equal(await pending,false);assert.equal(music.status().playing,false);
 await music.toggle();assert.equal(await music.celebrate(),false);assert.equal(music.status().playing,false);
 }finally{music.stop();}
});
