import {games} from '../catalog.js';
const q=s=>"'"+s.replaceAll("'","''")+"'";
console.log('insert into public.focus_gold_programs (id,title,difficulty,config) values '+games.map(g=>'('+[g.id,g.title,g.level,JSON.stringify(g)].map(q).join(',')+')').join(',')+' on conflict(id) do update set title=excluded.title,difficulty=excluded.difficulty,config=excluded.config;');
