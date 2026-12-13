import {mkdir,copyFile} from 'node:fs/promises';
await mkdir('dist',{recursive:true});
for(const f of ['index.html','style.css','app.js','engine.js','catalog.js','cloud.js','music.js','roster.js','points.js','badges.js']) await copyFile(f,`dist/${f}`);
console.log('Built FOCUS GOLD');
