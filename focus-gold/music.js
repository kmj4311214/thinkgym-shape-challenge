// Original, quiet instrumental loop generated locally with Web Audio.
let context, output, timer, awardTimer, wanted=false, step=0, next=0, generation=0;
let enabled=true;
try{enabled=localStorage.getItem('fg-music')!=='off'}catch{}
const voices=new Set();
const chords=[[60,64,67,71],[57,60,64,67],[53,57,60,64],[55,59,62,67]];
const pattern=[0,2,1,3,2,1,3,2];
export function status(){return {enabled,playing:!!timer||!!awardTimer,kind:awardTimer?'award':timer?'background':'silent'};}
function notify(){document.dispatchEvent(new CustomEvent('focus-music-change'));}
function silence(){clearInterval(timer);clearTimeout(awardTimer);timer=awardTimer=undefined;for(const voice of voices){try{voice.stop()}catch{}}voices.clear();notify();}
function note(midi,time,length,volume){const oscillator=context.createOscillator(),gain=context.createGain();oscillator.type='sine';oscillator.frequency.value=440*2**((midi-69)/12);gain.gain.setValueAtTime(0,time);gain.gain.linearRampToValueAtTime(volume,time+.045);gain.gain.exponentialRampToValueAtTime(.0001,time+length);oscillator.connect(gain);gain.connect(output);voices.add(oscillator);oscillator.onended=()=>{voices.delete(oscillator);oscillator.disconnect();gain.disconnect()};oscillator.start(time);oscillator.stop(time+length+.02);}
function schedule(){while(next<context.currentTime+.25){const chord=chords[Math.floor(step/16)%chords.length];note(chord[pattern[step%8]]+12,next,.7,.075);if(step%8===0)note(chord[0]-12,next,2.2,.065);next+=.375;step++;}}
async function prepare(){const Audio=window.AudioContext||window.webkitAudioContext;if(!Audio)return false;if(!context){context=new Audio();output=context.createGain();output.gain.value=.45;output.connect(context.destination);}await context.resume();return context.state==='running';}
async function resume(){if(!wanted||!enabled||document.hidden)return false;const version=generation;try{if(!await prepare()||version!==generation||!wanted||!enabled||document.hidden)return false;if(!timer){next=context.currentTime+.04;schedule();timer=setInterval(schedule,100);}notify();return true;}catch{if(version===generation)silence();return false;}}
export async function start({force=false}={}){generation++;silence();if(force){enabled=true;try{localStorage.setItem('fg-music','on')}catch{}}wanted=true;step=0;return resume();}
export async function celebrate(){const version=++generation;wanted=false;silence();if(!enabled||document.hidden)return false;try{if(!await prepare()||version!==generation||!enabled||document.hidden)return false;const t=context.currentTime+.05;
 // Original award-ceremony fanfare: rising calls followed by a major cadence.
 const melody=[[72,0,.22],[72,.28,.22],[72,.56,.22],[79,.9,.65],[76,1.65,.35],[77,2.05,.35],[79,2.45,.7],[84,3.25,1.7]];
 for(const [midi,offset,length] of melody){note(midi,t+offset,length,.14);note(midi-12,t+offset,length,.055);}
 for(const [chord,offset,length] of [[[48,60,64,67],0,.8],[[55,62,67,71],.9,1.4],[[53,60,65,69],2.4,.7],[[48,60,64,67,72],3.25,2.1]])for(const midi of chord)note(midi,t+offset,length,.045);
 awardTimer=setTimeout(()=>{awardTimer=undefined;notify();},5500);notify();return true;
 }catch{if(version===generation)silence();return false;}}
export function stop(){generation++;wanted=false;silence();}
export async function toggle(){enabled=!enabled;try{localStorage.setItem('fg-music',enabled?'on':'off')}catch{}if(enabled)await resume();else silence();notify();}
document.addEventListener('visibilitychange',()=>{if(document.hidden)silence();else resume();});
window.addEventListener('pagehide',stop);
