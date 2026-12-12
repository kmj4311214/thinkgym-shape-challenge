// Original, quiet instrumental loop generated locally with Web Audio.
let context, output, timer, wanted=false, step=0, next=0;
let enabled=true;
try{enabled=localStorage.getItem('fg-music')!=='off'}catch{}
const voices=new Set();
const chords=[[60,64,67,71],[57,60,64,67],[53,57,60,64],[55,59,62,67]];
const pattern=[0,2,1,3,2,1,3,2];
export function status(){return {enabled,playing:!!timer};}
function notify(){document.dispatchEvent(new CustomEvent('focus-music-change'));}
function silence(){clearInterval(timer);timer=undefined;for(const voice of voices){try{voice.stop()}catch{}}voices.clear();notify();}
function note(midi,time,length,volume){const oscillator=context.createOscillator(),gain=context.createGain();oscillator.type='sine';oscillator.frequency.value=440*2**((midi-69)/12);gain.gain.setValueAtTime(0,time);gain.gain.linearRampToValueAtTime(volume,time+.045);gain.gain.exponentialRampToValueAtTime(.0001,time+length);oscillator.connect(gain);gain.connect(output);voices.add(oscillator);oscillator.onended=()=>{voices.delete(oscillator);oscillator.disconnect();gain.disconnect()};oscillator.start(time);oscillator.stop(time+length+.02);}
function schedule(){while(next<context.currentTime+.25){const chord=chords[Math.floor(step/16)%chords.length];note(chord[pattern[step%8]]+12,next,.7,.075);if(step%8===0)note(chord[0]-12,next,2.2,.065);next+=.375;step++;}}
async function resume(){if(!wanted||!enabled||document.hidden)return false;try{const Audio=window.AudioContext||window.webkitAudioContext;if(!Audio)return false;if(!context){context=new Audio();output=context.createGain();output.gain.value=.45;output.connect(context.destination);}await context.resume();if(!wanted||!enabled||document.hidden||context.state!=='running')return false;if(!timer){next=context.currentTime+.04;schedule();timer=setInterval(schedule,100);}notify();return true;}catch{silence();return false;}}
export async function start(){wanted=true;step=0;return resume();}
export function stop(){wanted=false;silence();}
export async function toggle(){enabled=!enabled;try{localStorage.setItem('fg-music',enabled?'on':'off')}catch{}if(enabled)await resume();else silence();notify();}
document.addEventListener('visibilitychange',()=>{if(document.hidden)silence();else resume();});
window.addEventListener('pagehide',stop);
