class_name Balance
extends RefCounted
## ============================================================
##  ゲームの強さ・速さの数値は、すべてこのファイルにあります。
##  数字だけを書きかえて保存し、ゲームを起動し直すと反映されます。
##
##  単位の目安
##   ・距離：戦場の横幅が 1600
##   ・時間：秒（1倍速のとき）
## ============================================================

# ---------- 拠点 ----------
const FACTORY_HP := 3000.0       ## 自軍工場の耐久
const FORT_HP := 9000.0          ## 魔王軍の砦の耐久

# ---------- 戦場の人数 ----------
const MAX_ROBOTS := 120          ## 戦場に同時に出せるロボの上限（超えると組立機が待機する）
const MAX_ENEMIES := 110         ## 戦場に同時に出る敵の上限

# ---------- 並び順（画面に出す順番）----------
const ROBOT_IDS: Array[String] = ["infantry", "shield", "artillery"]
const ENEMY_IDS: Array[String] = ["goblin", "ogre", "mage"]

# ---------- ロボと敵の性能 ----------
## name         画面に出る名前
## note         画面に出る短い説明
## hp           体力
## damage       1回の攻撃力
## interval     攻撃の間隔（秒）。小さいほど速く攻撃する
## range        射程（相手の体の端までの距離）
## min_range    これより近い相手は撃てない距離（書いていなければ0）
## speed        1秒に進む距離
## radius       体の大きさ（半径）
## splash       攻撃が周りにも当たる広さ（0なら1体だけに当たる）
## shot_speed   弾の速さ（0なら弾を撃たない近接攻撃）
const UNITS := {
	# ----- 自軍ロボ -----
	"infantry": {
		"name": "歩兵ロボ", "note": "早く作れる近接型。数で押す",
		"hp": 40.0, "damage": 6.0, "interval": 0.8, "range": 6.0,
		"speed": 48.0, "radius": 10.0, "splash": 0.0, "shot_speed": 0.0,
	},
	"shield": {
		"name": "盾ロボ", "note": "遅いが頑丈。前で攻撃を受け止める",
		"hp": 260.0, "damage": 5.0, "interval": 1.2, "range": 6.0,
		"speed": 36.0, "radius": 14.0, "splash": 0.0, "shot_speed": 0.0,
	},
	"artillery": {
		"name": "砲撃ロボ", "note": "もろいが射程が長い。近づかれると弱い",
		"hp": 30.0, "damage": 15.0, "interval": 2.6, "range": 240.0, "min_range": 80.0,
		"speed": 38.0, "radius": 12.0, "splash": 30.0, "shot_speed": 240.0,
	},
	# ----- 魔王軍 -----
	"goblin": {
		"name": "ゴブリン", "note": "数が多い",
		"hp": 35.0, "damage": 5.0, "interval": 0.8, "range": 6.0,
		"speed": 58.0, "radius": 9.0, "splash": 0.0, "shot_speed": 0.0,
	},
	"ogre": {
		"name": "オーガ", "note": "硬く、まとめてなぎ払う",
		"hp": 600.0, "damage": 22.0, "interval": 1.6, "range": 12.0,
		"speed": 30.0, "radius": 20.0, "splash": 32.0, "shot_speed": 0.0,
	},
	"mage": {
		"name": "魔術師", "note": "遠くから魔法を撃つ",
		"hp": 45.0, "damage": 14.0, "interval": 2.0, "range": 190.0,
		"speed": 38.0, "radius": 11.0, "splash": 24.0, "shot_speed": 300.0,
	},
}

# ---------- 敵の出てくる勢い ----------
const FIRST_WAVE_TIME := 3.0     ## 最初の敵が出るまでの時間（秒）
const WAVE_INTERVAL := 10.0      ## 敵の集団が出てくる間隔（秒）
const GATE_INTERVAL := 0.2       ## 集団の中で、1体ずつ門から出てくる間隔（秒）
## 経過時間ごとの、1回に出てくる敵の数。from は「この秒数から」の意味。
const WAVES: Array[Dictionary] = [
	{"from": 0.0, "goblin": 14, "ogre": 0, "mage": 0},
	{"from": 30.0, "goblin": 16, "ogre": 1, "mage": 2},
	{"from": 80.0, "goblin": 18, "ogre": 2, "mage": 3},
	{"from": 130.0, "goblin": 20, "ogre": 2, "mage": 3},
]
## 長引くほど敵が増える割合。0.05 なら、開始から1分ごとに敵の数が5%ずつ増える。
const WAVE_GROWTH_PER_MINUTE := 0.05

## 土地を奪うほど魔王軍が本気を出す割合。0.8 なら、砦の目前まで奪うと敵の数が80%増える。
const WAVE_GROWTH_BY_LAND := 0.8

# ---------- 戦場の広さと動き ----------
const FACTORY_X := 90.0         ## 工場の壁の位置（横）
const FORT_X := 1510.0           ## 砦の壁の位置（横）
const FIELD_TOP := 290.0         ## ロボや敵が動ける範囲の上端
const FIELD_BOTTOM := 494.0      ## ロボや敵が動ける範囲の下端
const SIGHT := 170.0             ## 相手に気づいて向かっていく距離（射程が長い者は射程まで見える）
const RETARGET_TIME := 0.35      ## ねらう相手を選び直す間隔（秒）

# ============================================================
#  工場
# ============================================================

# ---------- 素材 ----------
## 地面から掘れる資源は「鉄」と「魔石」の2種類。加工機にかけると部品になる。
const ITEMS := {
	"iron": {"name": "鉄"},
	"magic": {"name": "魔石"},
	"plate": {"name": "鉄板"},
	"core": {"name": "魔力核"},
}

# ---------- 設備の速さ ----------
const MINER_TIME := 3.2          ## 採掘機が資源を1個掘る時間（秒）
const CONVEYOR_SPEED := 2.5      ## コンベアが1秒に進むマス数
const CONVEYOR_SPACING := 0.34   ## コンベアの上の物と物の間隔（1マス = 1）
const PROCESS_TIME := 0.8        ## 加工機が部品を1個作る時間（秒）
## 加工機の作り方。「材料」を「必要な数」入れると「できる物」が1個できる
const PROCESS := {
	"iron": {"need": 2, "makes": "plate"},
	"magic": {"need": 2, "makes": "core"},
}
const WAIT_WARNING := 5.0        ## 材料がこの秒数届かないと「材料待ち」の印を出す
const JAM_WARNING := 1.5         ## 物がこの秒数動けないと「詰まり」の印を出す

# ---------- ロボの材料と組立時間 ----------
## needs は必要な素材と数、time は組み立てにかかる時間（秒）
const RECIPES := {
	"infantry": {"needs": {"iron": 3}, "time": 0.6},
	"shield": {"needs": {"plate": 3}, "time": 1.2},
	"artillery": {"needs": {"plate": 1, "core": 2}, "time": 1.2},
}

# ---------- 地図 ----------
## 地図は1枚で、まんなかの道でロボと敵が戦い、道の上下が工場の土地になる。
const CELL := 40.0                   ## 1マスの大きさ
const MAP_TOP := 72.0                ## 地図の上端（画面の縦位置）
const GRID_SIZE := Vector2i(40, 16)  ## 地図の広さ（横のマス数, 縦のマス数）
const ROAD_TOP := 5                  ## 道が始まる段（この段から設備を置けない）
const ROAD_BOTTOM := 11              ## 道が終わる段（この段からまた置ける）

# ---------- 土地の取り合い ----------
const HOME_COLUMNS := 14             ## はじめから自分の土地で、攻めこまれても止まらない列の数
const CAPTURE_SPEED := 45.0          ## 占領した土地が広がる速さ（1秒に進む距離）
const LOSE_SPEED := 45.0             ## 押し返されたとき土地を失う速さ（1秒に進む距離）

## 資源が埋まっている場所。Rect2i(左のマス, 上のマス, 横の数, 縦の数)
const ORES: Array[Dictionary] = [
	# はじめの土地
	{"item": "iron", "area": Rect2i(2, 1, 3, 3)},
	{"item": "magic", "area": Rect2i(9, 1, 3, 3)},
	{"item": "iron", "area": Rect2i(2, 12, 3, 3)},
	# 中央の土地
	{"item": "iron", "area": Rect2i(17, 1, 4, 3)},
	{"item": "iron", "area": Rect2i(15, 12, 3, 3)},
	{"item": "magic", "area": Rect2i(22, 12, 3, 3)},
	# 砦の手前の土地
	{"item": "iron", "area": Rect2i(26, 1, 3, 3)},
	{"item": "magic", "area": Rect2i(33, 1, 3, 3)},
	{"item": "iron", "area": Rect2i(29, 12, 4, 3)},
]
## はじめから置いてある、お手本の歩兵ロボ工場。[設備, 横, 縦, 向き]
## 向きは 0=右 1=下 2=左 3=上
const STARTER: Array[Array] = [
	["miner", 2, 1, 3], ["miner", 3, 1, 3], ["miner", 4, 1, 3],
	["conveyor", 2, 0, 0], ["conveyor", 3, 0, 0], ["conveyor", 4, 0, 0],
	["conveyor", 5, 0, 0], ["conveyor", 6, 0, 0],
	["infantry", 7, 0, 0],
]
