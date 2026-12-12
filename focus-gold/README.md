# FOCUS GOLD · 집중의 순간

Spot Quest 컵 추적 게임을 웹에서 직접 플레이할 수 있도록 재구성한 한국어 프로그램입니다. 검정·금색 디자인, 모바일·PC, 쉬움 10개와 어려움 10개를 제공합니다.

## 실행 및 검증

Node.js 22 이상. 외부 패키지가 필요 없습니다.

```sh
node scripts/serve.mjs
node --test tests/*.test.mjs
node scripts/build.mjs
```

로컬 주소는 http://127.0.0.1:5173 입니다. Vercel 프로젝트의 Root Directory를 `focus-gold`, Build Command를 `node scripts/build.mjs`, Output Directory를 `dist`로 지정합니다. 기존 저장소 루트의 프로그램과 독립되어 있습니다.

## 원본과 구성

원본 목록: https://www.instagram.com/spotquestt/reels/

사용자 요청에 따라 원본에서 Easy 문구를 확인한 네 종류의 문제를 달리해 열 개로 구성했습니다.

| 원본 | 확인 문구 | 문제 수 |
|---|---|---|
| Rookie Round · DgfJ-NdIMC5 | Warm-up round. Easy... or is it? | 3 |
| Count ’Em · DgaGvZLIbTx | Easy start. Forget the ball. Count every swap. | 2 |
| Golden Cup · DgZW6fWxrZ1 | Easy start. No ball. Just follow the gold cup. | 3 |
| Empty Handed · DgXz24ux7EV | Easy start. Two balls. Three cups. Find the empty one. | 2 |

어려움: Blackout, Candy Cane Craze, Berry Battle, Melon Mayhem, Stealth Gold, Eyes on Both, Double Vision, Two at Once, Dynamic Duo, Tape Deck. 각 프로그램의 원본 주소는 `catalog.js` 및 게임 화면에 있습니다. 원본 영상을 복사한 것이 아니라 웹용 컵 그림과 무작위 이동으로 구현했습니다. 원본과 프레임별 경로·속도·장식은 다릅니다. 복수 표적, 소등, 행 이동, 되감기 등의 규칙을 반영했습니다. 훈련 기록은 게임 내 결과이며 임상적인 집중력 검사 점수는 아닙니다.

## 데이터 저장

사용자가 선택한 기존 Supabase 프로젝트 `taekwondo-promotion-result` (`yokxfuuporzjctrgxvlp`)의 전용 테이블만 사용합니다.

- `focus_gold_programs`: 프로그램 20개 및 설정. 공개 읽기 전용.
- `focus_gold_results`: 게임 ID, 정오답, 응답 시간, 날짜. Supabase Auth 로그인 사용자의 본인 기록만 읽기·삽입할 수 있습니다.
- 비회원 기록은 브라우저에 보관합니다. 회원가입 시 확인 메일을 인증한 후 로그인하면 동기화할 수 있습니다. 계정마다 브라우저 기록 저장소를 분리합니다.
- 클라우드 장애 시 기록을 로컬에 유지하고 재시도할 수 있습니다. UUID를 이용한 중복 삽입 방지가 적용됩니다.
- 브라우저에는 공개용 publishable key만 포함합니다. 서비스 키는 사용하지 않습니다.

`schema.sql`은 적용된 스키마 기록이며 `scripts/seed.mjs`는 관리자가 SQL로 실행할 시드 SQL을 생성합니다. 기존 테이블 및 기존 프로젝트의 인증 설정은 변경하지 않았습니다.

검증: 엔진 테스트(무작위 교환 후 정답, 빈 컵, 복수 표적, 되감기, 배치), 브라우저의 게임 시작·정답 공개·로컬 기록 저장, Supabase 카탈로그 API와 익명 결과 접근 차단. 사용자 이메일 인증이 필요한 실제 로그인 후 기록 저장은 사용자 계정으로 추가 확인할 수 있습니다.

## 검사 배경 음악

검사 시작 버튼을 누르면 Web Audio로 생성한 잔잔한 자체 제작 연주 루프가 재생됩니다. 각 검사에 음악 켜기·끄기 버튼이 있고 설정은 브라우저에 저장됩니다. 결과 확인·검사 이탈 시 음악을 멈추며, 탭이 숨겨지면 일시 정지합니다. 외부 음악 파일이나 네트워크 요청은 사용하지 않습니다.

## 참여자 이름 및 프로그램별 통과 명단

모든 프로그램은 입장 전에 이름(1~20자)을 확인합니다. 별명도 가능하며, 이름과 통과 시간이 공개 명단에 표시된다는 안내를 입장 화면에 제공합니다. 미션 정답을 제출하여 통과하면 해당 프로그램의 명단에 자동 저장됩니다. 오답은 통과 명단에 기록하지 않습니다. 재도전은 별도 참여 기록이며, 같은 제출 재시도는 중복 저장하지 않습니다.

`focus_gold_attempts`는 서버가 발급한 검사와 토큰 해시·정답·진행 시각을 저장하며 브라우저 직접 접근을 차단합니다. `focus_gold_passes`는 이름과 통과 시간의 공개 읽기만 허용하고 서버만 작성합니다. `focus-gold-passes` Edge Function은 입장 이름을 검증하고 무작위 이동 계획을 생성하며, 해시로 확인한 참여 토큰과 진행 시간·답안으로 통과 여부를 판정합니다. 서비스 키는 Supabase Edge Function의 기본 환경변수에서만 사용됩니다. 원본 IP는 저장하지 않고 요청 제한용 해시를 사용합니다. 검사 제출은 24시간 이내에 가능합니다.

오프라인·저장 실패 시 이름과 답안 제출을 브라우저에 보관하고 결과 화면 또는 나의 기록에서 재시도할 수 있습니다. 기존 로그인 기반 개인 기록도 유지됩니다. 명단은 각 프로그램 입장 화면과 검사 시작·결과 화면에서 확인하며 최신 20건씩 더 불러올 수 있습니다.

추가 검증: 20개 프로그램의 서버 발급 이동 계획 재생(각 20회), 실제 이름 입장 → 검사 → 정답 제출 → 명단 표시, 다른 프로그램 명단 분리, 중복 제출, 잘못된 토큰, 빈 이름, 조기 제출, 비회원 직접 쓰기·비공개 검사 조회 차단. 테스트 명단은 검증 후 제거했습니다.

## 입장 자동 음악 및 수상식 축하 음악

각 프로그램은 이름 확인 후 검사 화면으로 입장하는 사용자 동작에서 배경 음악을 자동으로 켭니다. 준비·검사 중 음악 켜기/끄기로 조절할 수 있습니다. 정답 제출 시 배경 음악을 멈추고 약 5초의 자체 제작 수상식 팡파르를 한 번 재생합니다. 오답과 기록 재저장은 축하 음악을 재생하지 않습니다. 목록·다른 프로그램으로 이동하면 모든 음악을 멈추며 숨겨진 탭에서는 재생하지 않습니다.
