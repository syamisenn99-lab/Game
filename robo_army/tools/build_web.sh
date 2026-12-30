#!/bin/bash
# ブラウザで遊べる形に書き出す。
# 使い方: tools/build_web.sh <godotの場所> <web_nothreads_release.zipの場所> <出力先フォルダ>
set -euo pipefail
godot=$1; template=$(realpath "$2"); mkdir -p "$3"; out=$(realpath "$3")
cd "$(dirname "$0")/.."
work=$(mktemp -d); trap 'rm -rf "$work" export_presets.cfg' EXIT
sed "s#@TEMPLATE@#$template#" tools/web/preset_template.cfg > export_presets.cfg
"$godot" --headless --path . --import
"$godot" --headless --path . --export-release Web "$work/game.html"
cp "$work"/game*.js "$out/"
cp "$work/game.pck" "$out/game-data.bin"
# 公開先の1ファイルの上限（32MiB）に収まるよう、本体を分割する
rm -f "$out"/game-core-*.bin
split -b 20M -d -a 1 --additional-suffix=.bin "$work/game.wasm" "$out/game-core-"
parts=$(cd "$out" && ls game-core-*.bin | sed "s/.*/'&'/" | paste -sd,)
total=$(cat "$out"/*.bin | wc -c)
sed "s#@PARTS@#[$parts]#; s#@TOTAL@#$total#" tools/web/index.html > "$out/index.html"
ls -la "$out"
