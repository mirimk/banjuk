extends RefCounted
## 게임 데이터: 밸런스 상수, 빵, 시간표, 손님, 보상.
## 숫자는 모두 임시값 (밸런스 미조정).

# ---------------------------------------------------------------- 시간 / 밸런스
const SEC_PER_MIN := 0.5      # 게임 1분 = 실제 0.5초 (3시간 ≈ 90초)
const PROOF_TIME := 9.0       # 발효 게이지 1.0 까지 걸리는 시간(초)
const BAKE_TIME := 11.0
const COOL_TIME := 7.0
const PROOF_MAX := 1.4
const BAKE_MAX := 1.45
const PROOF_BAND := Vector2(0.75, 0.95)   # 발효 최적 구간
const BAKE_BAND := Vector2(0.85, 1.05)    # 굽기 최적 구간
const PROOF_SLOTS := 4
const SHAPE_SLOTS := 2
const OVEN_SLOTS := 3
const RACK_SLOTS := 4
const START_MONEY := 5000
const LAST_DAY := 7
const SKIP_Q := 20            # 공정을 건너뛰면 품질 상한 (= F 등급)

## 공정 이름
const STEP_NAMES := {"knead": "반죽", "proof": "발효", "shape": "성형", "proof2": "2차 발효", "bake": "굽기", "cool": "식히기"}

## 빵 단계: 해금 날짜, 공정, 소모 체력/반죽 손상, batch = 반죽 1판에서 나오는 빵 수
const TIERS := {
	1: {"name": "1단계", "unlock": 1, "steps": ["knead", "proof", "bake", "cool"],
		"st_knead": 6, "dmg_knead": 1, "st_shape": 0, "dmg_shape": 0, "dmg_oven": 1, "batch": 10},
	2: {"name": "2단계", "unlock": 3, "steps": ["knead", "proof", "shape", "bake", "cool"],
		"st_knead": 8, "dmg_knead": 1, "st_shape": 3, "dmg_shape": 1, "dmg_oven": 1, "batch": 9},
	3: {"name": "3단계", "unlock": 5, "steps": ["knead", "proof", "shape", "proof2", "bake", "cool"],
		"st_knead": 10, "dmg_knead": 1, "st_shape": 4, "dmg_shape": 1, "dmg_oven": 2, "batch": 8, "levain": true},
}

## knead: 반죽 미니게임 방식 (timing = 타이밍 누르기 / rub = 문질러 치대기)
## shape: 성형 미니게임에서 따라 그릴 모양
const BREADS := {
	"cream": {"name": "크림빵", "tier": 1, "price": 2500, "knead": "timing"},
	"redbean": {"name": "단팥빵", "tier": 1, "price": 2500, "knead": "rub"},
	"choco": {"name": "초코소라빵", "tier": 1, "price": 2800, "knead": "timing"},
	"soboro": {"name": "소보루빵", "tier": 1, "price": 2300, "knead": "rub"},
	"sausage": {"name": "소시지빵", "tier": 2, "price": 3800, "knead": "timing", "shape": "zigzag"},
	"croquette": {"name": "고로케", "tier": 2, "price": 3500, "knead": "rub", "shape": "oval"},
	"sandwich": {"name": "샌드위치", "tier": 2, "price": 4500, "knead": "timing", "shape": "square"},
	"ciabatta": {"name": "치아바타", "tier": 3, "price": 5000, "knead": "rub", "shape": "fold"},
	"baguette": {"name": "바게트", "tier": 3, "price": 5500, "knead": "timing", "shape": "slash"},
	"wholewheat": {"name": "통밀빵", "tier": 3, "price": 6000, "knead": "rub", "shape": "circle"},
}
const BREAD_ORDER := ["cream", "redbean", "choco", "soboro", "sausage", "croquette", "sandwich", "ciabatta", "baguette", "wholewheat"]

## 진열대에서 먹을 빵이 없을 때 사 먹는 가게 재고 빵
const STAFF_BREAD := {"name": "사장님 빵 (가게 재고)", "price": 3000}
const EAT_WON_PER_ST := 125.0   # 빵값 125원당 체력 +1 (비싼 빵일수록 많이 회복)
const EAT_ST_RANGE := Vector2i(10, 60)

# ---------------------------------------------------------------- 기분 · 체력 연동
const MOOD_PER_ST_LOSS := 0.3   # 일해서 체력이 1 줄면 기분 -0.3
const MOOD_PER_ST_GAIN := 0.2   # 쉬거나 회복해서 체력이 1 오르면 기분 +0.2
const MOOD_PER_EAT_ST := 0.4    # 빵을 먹어 오른 체력 1 당 기분 +0.4 (먹는 즐거움)

# ---------------------------------------------------------------- 주문 · 요청사항
## 하루 차수별 한 번에 주문하는 빵 개수의 가중치 [1개, 2개, 3개, 4개]
const ORDER_SIZE := {1: [6, 4, 0, 0], 2: [5, 4, 1, 0], 3: [4, 4, 2, 0], 4: [3, 4, 2, 1], 5: [3, 3, 3, 1], 6: [2, 3, 3, 2], 7: [2, 3, 3, 2]}
const EXTRA_PAT_PER_ITEM := 5.0   # 빵이 하나 늘 때마다 손님이 더 기다려 주는 시간(초)
## 요청사항: 데우기(초), 자르기(조각 수). 포장은 모든 주문에 들어간다.
const REQUESTS := [
	{"id": "heat", "secs": 3, "text": "3초만 데워 주세요"},
	{"id": "heat", "secs": 5, "text": "5초 데워 주세요"},
	{"id": "heat", "secs": 6, "text": "6초 따뜻하게 데워 주세요"},
	{"id": "cut", "pieces": 2, "text": "반으로 잘라 주세요"},
	{"id": "cut", "pieces": 3, "text": "세 조각으로 잘라 주세요"},
	{"id": "cut", "pieces": 4, "text": "네 조각으로 잘라 주세요"},
]

## 요청사항 점수(0~100) 기준: GOOD↑ 별 +0.5 / OK↑ 0 / BAD↑ 별 -1 / 그 아래 별 -2. OK 미만이면 팁(기본·빨리 건넴) 없음.
## 예) 5초 요청에 3초만 데우면 약 30점 → 별 -2, 팁 없음. 4초면 약 77점 → 0.
const REQ_GOOD := 90.0
const REQ_OK := 70.0
const REQ_BAD := 40.0

## 요청이 붙을 확률 (날짜별)
static func request_chance(day: int) -> float:
	return clampf(0.3 + (day - 1) * 0.07, 0.3, 0.7)


# ---------------------------------------------------------------- 별점
## 손님 별점(1~5)의 하루 평균에 따라 정산 때 매출에 곱하는 배율
const STAR_MULT := [
	{"min": 4.5, "m": 1.2}, {"min": 4.0, "m": 1.1}, {"min": 3.0, "m": 1.0}, {"min": 2.0, "m": 0.9}, {"min": 0.0, "m": 0.8},
]
const GRADE_STARS := {"S": 5.0, "A": 4.5, "B": 4.0, "C": 3.0, "F": 1.5}

static func star_mult(avg: float) -> float:
	for t in STAR_MULT:
		if avg >= float(t.min):
			return float(t.m)
	return 0.8


static func star_text(v: float) -> String:
	var full := int(round(v))
	return "★".repeat(full) + "☆".repeat(maxi(0, 5 - full))


# ---------------------------------------------------------------- 르방 (발효종)
## 검은 외투의 손님이 2일차에 주는 르방. 건넨 빵 종류로 르방 종류가, 빵 등급으로 처음 상태가 정해진다.
const LEVAINS := {
	"applemint": {"name": "애플민트 르방", "color": Color(0.62, 0.86, 0.62), "perk": "3단계 빵 반죽 손상 -1",
		"desc": "상큼한 풀 내음. 손끝이 덜 끈적해진다."},
	"makgeolli": {"name": "막걸리 르방", "color": Color(0.93, 0.90, 0.80), "perk": "3단계 빵 값 +15%",
		"desc": "시큼달큰한 술 향. 깊은 맛이 난다."},
	"yogurt": {"name": "요구르트 르방", "color": Color(0.98, 0.96, 0.92), "perk": "2차 발효 속도 +30%",
		"desc": "새하얗고 부드럽다. 반죽이 빨리 부푼다."},
	"cactus": {"name": "백년초 르방", "color": Color(0.88, 0.45, 0.68), "perk": "3단계 빵 별점 +0.5",
		"desc": "분홍빛으로 물든 반죽. 손님들이 신기해한다."},
}
const LEVAIN_BY_BREAD := {"redbean": "applemint", "soboro": "makgeolli", "cream": "yogurt", "choco": "cactus"}
const LEVAIN_BY_GRADE := {"S": 85, "A": 70, "B": 55, "C": 35, "F": 20}
const LEVAIN_NO_BREAD := 15        # 빵을 받지 못하고 두고 간 르방의 상태
## 르방은 쉬는 시간에 돌볼 때 말고는 조금씩 지친다
const LEVAIN_DECAY := 3            # 하룻밤 사이 줄어드는 상태
const LEVAIN_DECAY_PER_HOUR := 0.4 # 일하는 시간(쉬는 시간 제외) 게임 1시간마다 줄어드는 상태
const LEVAIN_USE := 1.5            # 내 르방으로 3단계 빵 반죽 1판을 만들 때마다 줄어드는 상태 (일하는 4시간치)
const LEVAIN_PER_ST_LOSS := 0.05   # 체력이 1 줄 때마다 르방 -0.05 (주인이 지치면 같이 지친다. 체력이 오를 때는 영향 없음)
const BOSS_STARTER_DMG := 1.0      # 사장님 발효종으로 3단계 빵을 만들면 르방 대신 반죽 손상이 더 붙는다
const LEVAIN_ENDING := 70          # '나만의 빵' 에 필요한 르방 상태
const LEVAIN_GRADES := [{"g": "S", "min": 90}, {"g": "A", "min": 70}, {"g": "B", "min": 50}, {"g": "C", "min": 30}, {"g": "D", "min": 0}]

static func levain_grade(v: float) -> String:
	for g in LEVAIN_GRADES:
		if v >= float(g.min):
			return g.g
	return "D"


# ---------------------------------------------------------------- 엔딩 조건
## 밸런스 목표: 나만의 빵은 10판 중 1판 정도 (tests/balance_sim.gd 로 실력·습관이 다른 플레이어를 시뮬레이션해 맞춤)
const ENDING_STARS := 4.1
const ENDING_MONEY := 700000

# ---------------------------------------------------------------- 손님 / 배달
## 빨리 건네면 팁: 손님 대기 게이지가 이만큼 이상 남아 있으면 빵값의 일정 비율을 팁으로
const FAST_TIPS := [
	{"pat": 0.8, "rate": 0.3, "msg": "와, 엄청 빠르네요! 팁이에요."},
	{"pat": 0.6, "rate": 0.15, "msg": "빨리 주셔서 고마워요. 팁이에요."},
]
const SOLD_OUT_PENALTY := 5000   # 손님이 찾는 빵이 진열대에 없어서 그냥 돌아가면 일당에서 차감
const LATE_PENALTY := 3000       # 빵은 있었는데 늦게 줘서 손님이 기다리다 떠나면 일당에서 차감
const MOOD_GOOD := 50.0          # 기분이 이보다 낮으면 미니게임 판정이 좁아지고 손님이 덜 온다
const MOOD_BAD := 30.0           # 이보다 낮으면 더 심하게
const MOOD_ENDING := 40.0        # '나만의 빵' 엔딩에 필요한 7일 평균 기분
const WRONG_PAT := 0.3        # 빵을 잘못 주면 손님 인내심 -30%
const WRONG_MOOD := 3         # 기분 -3
const WRONG_LIMIT := 3        # 같은 손님에게 3번 틀리면 화내고 나감
const DELIVERY_START := 3     # 배달 주문이 시작되는 날
const DELIVERY_FEE := 0.3     # 배달 수수료 30%
const DELIVERY_PAT := 45.0    # 배달 주문 대기 시간(초)

const GRADES := [
	{"g": "S", "min": 90, "m": 1.6, "color": Color(0.83, 0.63, 0.09)},
	{"g": "A", "min": 75, "m": 1.3, "color": Color(0.31, 0.60, 0.36)},
	{"g": "B", "min": 55, "m": 1.0, "color": Color(0.29, 0.50, 0.69)},
	{"g": "C", "min": 30, "m": 0.7, "color": Color(0.54, 0.49, 0.42)},
	{"g": "F", "min": 0, "m": 0.4, "color": Color(0.23, 0.23, 0.23)},
]

const PHASES := [
	{"id": "bake1", "start": 300, "end": 480, "name": "새벽 빵 만들기", "loc": "kitchen"},
	{"id": "sale1", "start": 480, "end": 660, "name": "오전 영업", "loc": "bakery"},
	{"id": "break", "start": 660, "end": 780, "name": "쉬는 시간", "loc": "kitchen"},
	{"id": "bake2", "start": 780, "end": 900, "name": "오후 빵 만들기", "loc": "kitchen"},
	{"id": "sale2", "start": 900, "end": 1080, "name": "오후 영업", "loc": "bakery"},
]
const SECRET_MINUTE := 960    # 오후 영업 16:00 에 비밀스러운 손님 등장

# ---------------------------------------------------------------- 손님
const SKIN_1 := Color(0.98, 0.86, 0.74)
const SKIN_2 := Color(0.90, 0.72, 0.56)
const SKIN_3 := Color(0.72, 0.52, 0.36)
const SKIN_4 := Color(0.45, 0.30, 0.20)

## 외형: h(키 비율) skin hair style(short/long/bob/bun/curly/bald/pigtails) cloth acc(hijab/turban/cap/hat/wheelchair/cane/tie)
const PROFILES := [
	{"name": "김순자 할머니", "desc": "70대 · 단골", "skin": SKIN_1, "hair": Color(0.78, 0.78, 0.80), "style": "bun", "h": 0.9, "cloth": Color(0.55, 0.40, 0.65), "acc": "cane"},
	{"name": "다니엘", "desc": "30대 · 회사원", "skin": SKIN_4, "hair": Color(0.10, 0.08, 0.08), "style": "short", "h": 1.05, "cloth": Color(0.20, 0.25, 0.40), "acc": "tie"},
	{"name": "아이샤", "desc": "20대 · 대학원생", "skin": SKIN_3, "hair": Color(0.15, 0.10, 0.08), "style": "short", "h": 0.95, "cloth": Color(0.85, 0.75, 0.55), "acc": "hijab"},
	{"name": "지호", "desc": "9살 · 초등학생", "skin": SKIN_1, "hair": Color(0.12, 0.10, 0.10), "style": "short", "h": 0.62, "cloth": Color(0.95, 0.80, 0.25), "acc": "cap"},
	{"name": "마리아", "desc": "40대 · 간호사", "skin": SKIN_2, "hair": Color(0.65, 0.25, 0.12), "style": "long", "h": 0.95, "cloth": Color(0.55, 0.78, 0.85), "acc": ""},
	{"name": "라지", "desc": "50대 · 식당 사장", "skin": SKIN_3, "hair": Color(0.20, 0.15, 0.12), "style": "short", "h": 1.0, "cloth": Color(0.92, 0.92, 0.88), "acc": "turban", "beard": true},
	{"name": "박 할아버지", "desc": "80대 · 산책 중", "skin": SKIN_1, "hair": Color(0.92, 0.92, 0.92), "style": "bald", "h": 0.88, "cloth": Color(0.45, 0.42, 0.35), "acc": "", "glasses": true},
	{"name": "유키", "desc": "20대 · 유학생", "skin": SKIN_1, "hair": Color(0.08, 0.06, 0.06), "style": "bob", "h": 0.92, "cloth": Color(0.95, 0.65, 0.72), "acc": ""},
	{"name": "오마르", "desc": "30대 · 택배 기사", "skin": SKIN_2, "hair": Color(0.15, 0.10, 0.08), "style": "short", "h": 1.05, "cloth": Color(0.55, 0.38, 0.22), "acc": "cap", "beard": true},
	{"name": "소피", "desc": "6살 · 엄마랑 왔어요", "skin": SKIN_1, "hair": Color(0.95, 0.80, 0.40), "style": "pigtails", "h": 0.55, "cloth": Color(0.60, 0.80, 0.50), "acc": ""},
	{"name": "민준", "desc": "30대 · 프리랜서", "skin": SKIN_2, "hair": Color(0.30, 0.20, 0.12), "style": "short", "h": 1.0, "cloth": Color(0.35, 0.55, 0.45), "acc": "wheelchair"},
	{"name": "그레이스", "desc": "60대 · 여행자", "skin": SKIN_4, "hair": Color(0.92, 0.92, 0.92), "style": "curly", "h": 0.95, "cloth": Color(0.35, 0.60, 0.35), "acc": "hat", "glasses": true},
]
const SECRET := {"name": "검은 외투의 손님", "desc": "???"}

## 손님·직원 대사는 data/dialogues/customers.json (손님마다 다른 말, 한 게임 안에서 반복 없음)
const SECRET_LINES := {
	1: {"line": "……", "req": "아무 빵이나 하나. 당신이 만든 걸로."},
	2: {"line": "또 보는군. 손이 벌써 말랑해지기 시작했어.", "req": "오늘도 아무 빵이나. 당신이 만든 걸로."},
	3: {"line": "그 병, 잘 먹이고 있나? 하루 한 번, 밀가루와 물.", "req": "빵 하나. 오늘은 당신 걸로."},
	4: {"line": "명부를 봤다면 알겠지. 여기선 다들 '조금만 더'를 듣는다.", "req": "아무 빵이나."},
	5: {"line": "당신의 발효종으로 구운 빵 냄새가 나는군. 그건 당신 거야.", "req": "르방으로 구운 걸 보고 싶군."},
	6: {"line": "이틀 남았어. 그 사람은 마지막 날에 부탁을 하지.", "req": "아무 빵이나 하나."},
	7: {"line": "오늘이 마지막이야. 무엇을 남길지는 당신이 정해.", "req": "마지막 빵을 주시오."},
}
## 대사 파일을 못 읽었을 때의 예비 대사
const THANKS := ["감사합니다!", "잘 먹을게요~", "내일 또 올게요.", "고마워요, 수고해요.", "냄새 좋다~"]
const SAD := ["…그냥 갈게요.", "너무 오래 걸리네요.", "다음에 올게요."]

# ---------------------------------------------------------------- 퇴근 후 보상
## unlock: 이 날 퇴근 후부터 고를 수 있음. art: 보상 그림 (reward_art.gd)
## 무료 보상은 약하고 대가가 있다. 돈을 많이 쓸수록 1원당 효과가 커진다 (대신 엔딩에 필요한 돈이 줄어든다).
## late: 다음 날 늦게 출근 (분) → 새벽 빵 만들기 시간이 그만큼 짧아진다
const REWARDS := [
	{"id": "sleep", "name": "푹 자기", "unlock": 1, "cost": 0, "st": 30, "dmg": -12, "mood": -8, "late": 30, "art": "sleep",
		"desc": "체력 +30 · 기분 -8 · 손상 -12\n늦잠: 내일 05:30 출근",
		"msg": "이불 속에서 손끝의 반죽이 조금 떨어져 나갔다. 알람은 듣지 못했다. 꿈에서 누군가 항아리 속에서 이름을 불렀다."},
	{"id": "youtube", "name": "유튜브 보기", "unlock": 1, "cost": 0, "st": 20, "dmg": 0, "mood": 15, "art": "youtube",
		"desc": "체력 +20 · 기분 +15\n(반죽 손상은 그대로)",
		"msg": "\"빵 굽는 영상 몰아보기\"… 왠지 남 일 같지 않다. 새벽 2시에야 잠들었다."},
	{"id": "ramen", "name": "편의점 라면", "unlock": 2, "cost": 5000, "st": 35, "dmg": -10, "mood": 10, "art": "ramen",
		"desc": "체력 +35 · 기분 +10\n반죽 손상 -10",
		"msg": "후루룩. 밀가루 면도 결국 반죽이었지. 그래도 국물은 따뜻했다."},
	{"id": "walk", "name": "한강 산책", "unlock": 3, "cost": 0, "st": 10, "dmg": -8, "mood": 20, "art": "walk",
		"desc": "체력 +10 · 기분 +20\n반죽 손상 -8",
		"msg": "밤바람에 손끝이 조금 단단해지는 기분. 강물 위로 달이 동그랗게 부풀어 있었다."},
	{"id": "chicken", "name": "치킨 시켜먹기", "unlock": 3, "cost": 30000, "st": 50, "dmg": -22, "mood": 25, "art": "chicken",
		"desc": "체력 +50 · 기분 +25\n반죽 손상 -22",
		"msg": "바삭한 튀김옷… 문득 이것도 원래는 반죽이었다는 생각이 든다."},
	{"id": "karaoke", "name": "코인 노래방", "unlock": 4, "cost": 10000, "st": 20, "dmg": -5, "mood": 40, "art": "karaoke",
		"desc": "체력 +20 · 기분 +40\n반죽 손상 -5",
		"msg": "목이 쉬도록 불렀다. 마지막 곡은 왠지 \"빵 굽는 소녀\"였다."},
	{"id": "sauna", "name": "찜질방", "unlock": 5, "cost": 50000, "st": 60, "dmg": -35, "mood": 25, "art": "sauna",
		"desc": "체력 +60 · 기분 +25\n반죽 손상 -35",
		"msg": "양머리를 하고 맥반석 달걀을 깠다. 뜨끈한 방바닥 위에서 몸이 노릇하게 풀렸다."},
	{"id": "spa", "name": "반죽 보습 스파", "unlock": 5, "cost": 100000, "st": 80, "dmg": -70, "mood": 35, "art": "spa",
		"desc": "체력 +80 · 기분 +35\n반죽 손상 -70",
		"msg": "촉촉한 스팀 속에서 들러붙은 반죽이 꽤 녹아내렸다. 하지만 손끝 한 마디는 끝내 말랑한 채였다."},
	{"id": "massage", "name": "손 마사지", "unlock": 6, "cost": 70000, "st": 60, "dmg": -50, "mood": 30, "art": "massage",
		"desc": "체력 +60 · 기분 +30\n반죽 손상 -50",
		"msg": "마사지사가 손가락 마디마디를 꾹꾹 눌러 주었다. \"반죽을 많이 만지시나 봐요.\""},
]


static func reward_by_id(id: String) -> Dictionary:
	for r in REWARDS:
		if r.id == id:
			return r
	return {}


static func rewards_for(day: int) -> Array:
	return REWARDS.filter(func(r: Dictionary) -> bool: return day >= int(r.unlock))


static func tier_of(type: String) -> int:
	return int(BREADS[type].tier)


static func tier_unlocked(tier: int, day: int) -> bool:
	return day >= int(TIERS[tier].unlock)


## 오늘 만들 수 있는(해금된) 빵 종류. 3단계는 발효종이 있어야 만들 수 있지만 목록에는 들어간다.
static func unlocked_breads(day: int) -> Array:
	return BREAD_ORDER.filter(func(t: String) -> bool: return tier_unlocked(tier_of(t), day))


static func max_tier(day: int) -> int:
	var m := 1
	for t in TIERS:
		if tier_unlocked(t, day):
			m = maxi(m, t)
	return m


## 손님 인내심 게이지 길이(초, 빵 1개 주문 기준). 날이 갈수록 짧아진다. 빵이 늘면 EXTRA_PAT_PER_ITEM 씩 더.
static func patience(day: int) -> float:
	return maxf(10.0, 14.0 - (day - 1) * 0.6)


## 손님 등장 간격(초). 한 손님이 여러 개를 사고 요청·포장까지 하므로 v0.3 보다 넉넉하다.
static func spawn_interval(day: int) -> Vector2:
	return Vector2(maxf(4.0, 6.5 - day * 0.35), maxf(6.0, 9.5 - day * 0.45))


static func batch_of(type: String) -> int:
	return int(TIERS[tier_of(type)].batch)


## 영업 시간대 하나당 배달 주문 수
static func deliveries_per_phase(day: int) -> int:
	if day < DELIVERY_START:
		return 0
	return 1 if day <= 4 else (2 if day <= 6 else 3)


## 빵을 먹었을 때 오르는 체력: 빵값에 비례 (등급이 높고 비싼 빵일수록 많이)
static func eat_stamina(cost: int) -> int:
	return clampi(int(round(cost / EAT_WON_PER_ST)), EAT_ST_RANGE.x, EAT_ST_RANGE.y)


## 빨리 건넸을 때의 팁 (게이지 남은 비율 pat 기준). 없으면 {}.
static func fast_tip(pat: float) -> Dictionary:
	for t in FAST_TIPS:
		if pat >= float(t.pat):
			return t
	return {}


## "S ×1.6 · A ×1.3 · …" 등급별 가격 배율 안내
static func grade_price_text() -> String:
	var parts := []
	for g in GRADES:
		parts.append("%s×%s" % [g.g, str(g.m)])
	return " ".join(parts)


## 기분에 따른 미니게임 판정 배율 (1.0 = 보통, 작을수록 판정 구간이 좁다)
static func mood_skill(mood: float) -> float:
	if mood >= MOOD_GOOD:
		return 1.0
	return 0.85 if mood >= MOOD_BAD else 0.7


## 기분에 따른 손님 등장 간격 배율 (클수록 손님이 덜 온다)
static func mood_spawn(mood: float) -> float:
	if mood >= MOOD_GOOD:
		return 1.0
	return 1.25 if mood >= MOOD_BAD else 1.6


static func sale_price(type: String, grade: String) -> int:
	return int(round(BREADS[type].price * float(grade_info(grade).m) / 100.0)) * 100


static func grade_of(q: float) -> Dictionary:
	for g in GRADES:
		if q >= float(g["min"]):
			return g
	return GRADES[GRADES.size() - 1]


static func grade_info(letter: String) -> Dictionary:
	for g in GRADES:
		if g["g"] == letter:
			return g
	return GRADES[GRADES.size() - 1]


static func fmt_money(n: float) -> String:
	var v := int(round(n))
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out + "원"


static func fmt_time(m: float) -> String:
	var mi := int(floor(m))
	return "%02d:%02d" % [mi / 60, mi % 60]
