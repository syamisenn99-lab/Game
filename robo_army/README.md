# 魔王討伐ロボ工場（仮題）

工場で量産したロボの大軍を送り込み、魔王軍の砦を落とすゲームの試作です。
いまは**第1段階（戦闘だけ）**です。工場づくりとワールドマップはまだありません。

同じリポジトリにある「安楽椅子冒険者」とは別のゲームで、このフォルダだけで完結しています。

## 遊びかた（かんたん）

ブラウザ版: https://claude.ai/artifact/GoZtnt83vfJVgp9Qk5MyiG （持ち主だけが開けます）

## Godotで起動するとき

1. Godot 4.6.3 を起動する
2. 最初の画面で「インポート」を押し、この `robo_army` フォルダの `project.godot` を選ぶ
3. 開いたら、F5キー（または右上の ▶）を押す

## 調整したいとき

- 強さ・速さ・生産時間・敵の数：`scripts/config/balance.gd`（日本語の説明付き）
- 絵の差し替え：`assets/units/README.md`

## 開発用

```sh
godot --headless --path . --import                                      # 初回のみ
godot --headless --path . --script tests/run_tests.gd                   # 動作確認
godot --headless --path . --script tests/auto_battle.gd -- 5,5,5 10,0,0 # 難易度の確認（歩兵,盾,砲撃）
godot --path . --disable-vsync --script tests/perf.gd -- 4              # 重さの確認
```

ブラウザ版の書き出し（できたフォルダの中身を、上のページに同じファイル名で上書きする）:

```sh
tools/build_web.sh <godot> <web_nothreads_release.zip> <出力先>
```

| 場所 | 内容 |
|---|---|
| `scripts/config/balance.gd` | 数値を1か所にまとめたもの |
| `scripts/battle/` | 戦闘の計算（画面に依存しない） |
| `scripts/battle/production_line.gd` | 生産。第2段階で本物の工場に置きかえる部分 |
| `scripts/view/` | 絵・演出・操作画面 |

文字は M PLUS Rounded 1c（無料、SIL Open Font License）を同梱しています。
