import {mkdir,copyFile,readdir} from 'node:fs/promises';
await mkdir('dist',{recursive:true});
for(const f of ['index.html','style.css','app.js','engine.js','catalog.js','cloud.js','music.js','roster.js','points.js','badges.js','admin.html','admin.js','admin-cloud.js','admin.css']) await copyFile(f,`dist/${f}`);
console.log('Built FOCUS GOLD');

await mkdir('dist/badges/v2',{recursive:true});
for(const f of (await readdir('badges/v2')).filter(f=>f.endsWith('.jpg'))) await copyFile('badges/v2/'+f,'dist/badges/v2/'+f);
