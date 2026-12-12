const reel=id=>`https://www.instagram.com/spotquestt/reel/${id}/`;
const easy=[
['rookie-1','루키 라운드','Rookie Round','DgfJ-NdIMC5','ball',3,6,'기본 추적 · 첫 번째 도전'],
['rookie-2','루키 라운드 II','Rookie Round','DgfJ-NdIMC5','ball',3,8,'기본 추적 · 조금 더 길게'],
['rookie-3','루키 라운드 III','Rookie Round','DgfJ-NdIMC5','ball',3,10,'기본 추적 · 끝까지 집중'],
['count-1','교환 횟수 세기','Count ’Em','DgaGvZLIbTx','count',3,7,'계수 집중 · 모든 교환을 세세요'],
['count-2','교환 횟수 세기 II','Count ’Em','DgaGvZLIbTx','count',3,10,'계수 집중 · 긴 흐름 기억하기'],
['gold-1','금색 컵을 따라가요','Golden Cup','DgZW6fWxrZ1','gold',3,7,'색상 추적 · 공 대신 금색 컵'],
['gold-2','금색 컵 추적 II','Golden Cup','DgZW6fWxrZ1','gold',3,9,'색상 추적 · 이어지는 교환'],
['gold-3','금색 컵 추적 III','Golden Cup','DgZW6fWxrZ1','gold',3,11,'색상 추적 · 마지막 위치 기억'],
['empty-1','빈 컵 찾기','Empty Handed','DgXz24ux7EV','empty',3,7,'역추적 · 공이 없는 컵 찾기'],
['empty-2','빈 컵 찾기 II','Empty Handed','DgXz24ux7EV','empty',3,10,'역추적 · 두 공 사이의 빈자리']
].map(([id,title,original,ref,mode,cups,steps,desc],i)=>({id,title,original,source:reel(ref),mode,cups,steps,desc,level:'easy',speed:780-i*15,targets:1,theme:['teal','bronze','blue','rose'][i%4],layout:'grid',evidence:original==='Rookie Round'?'Warm-up round. Easy... or is it?':'Easy start.'}));
const hard=[
['blackout','블랙아웃','Blackout','Dg0ADsthKn3',9,'blackout',1,'두 번의 소등 속에서도 공을 추적하세요','blue'],
['candy','캔디 케인','Candy Cane Craze','DgzvL7kKn0-',12,'ball',1,'열두 컵 사이에 숨은 금색 공','rose'],
['berry','베리 배틀','Berry Battle','DgzfEmgT4aS',12,'rows',1,'행 전체가 이동하는 열두 컵 추적','rose'],
['melon','멜론 메이헴','Melon Mayhem','DgzRJ1Th_KE',12,'rows',1,'행 이동과 개별 교환을 함께 추적','teal'],
['stealth','스텔스 골드','Stealth Gold','DgxkqN0il-E',7,'stealth',1,'금색 표적을 기억하고 위장된 컵 추적','bronze'],
['both','아이즈 온 보스','Eyes on Both','Dgxa5FaBwB9',9,'dual',2,'두 개의 공을 동시에 기억하세요','blue'],
['double','더블 비전','Double Vision','DgxJoS_yjTQ',9,'dual',2,'서로 다른 두 표적의 마지막 위치','rose'],
['two','투 앳 원스','Two at Once','Dgw7X_yheT7',6,'dual',2,'두 표적을 놓치지 않는 분산 집중','teal'],
['duo','다이내믹 듀오','Dynamic Duo','DgwxVtLPQRz',8,'dual',2,'여덟 컵 속 두 공의 위치 찾기','blue'],
['tape','테이프 데크','Tape Deck','DgmlAWKqUlh',8,'rewind',1,'정방향, 되감기, 다시 정방향','blue']
].map(([id,title,original,ref,cups,mode,targets,desc,theme])=>({id,title,original,source:reel(ref),cups,mode,targets,desc,theme,level:'hard',steps:16,speed:360,layout:mode==='rewind'||mode==='stealth'?'ring':'grid',evidence:'원본 릴스의 어려운 추적 과제',}));
export const games=[...easy,...hard];
export const instructions=g=>g.mode==='count'?'컵이 서로 자리를 바꾼 횟수를 세세요. 마지막에 횟수를 입력합니다.':g.mode==='empty'?'두 개의 공을 먼저 확인하세요. 컵이 섞인 뒤 공이 없는 컵 하나를 선택합니다.':g.mode==='gold'?'금색 컵을 따라가세요. 섞는 동안 모두 같은 색이 되고, 마지막 위치를 선택합니다.':g.targets===2?'두 공의 시작 위치를 기억하세요. 컵이 섞인 뒤 두 위치를 모두 선택합니다.':'금색 공의 시작 위치를 기억하세요. 컵이 섞인 뒤 공이 있는 컵을 선택합니다.';
