#!/usr/bin/env bash
# Zenn の記事を textlint で確かめる。
#   - 日本語と英数字の間の半角スペース（zenn-content の .textlintrc.json と同じ）
#   - インラインコードとリンクの前後の半角スペース（スキルで足した決まり）
#   - 見出しの半角スペース（textlint は見出しを確かめないため、このスクリプトで見る）
# 使い方:
#   lint.sh <記事.md> [--fix]     --fix を付けると、直せるものは textlint が直す
# textlint は初回だけキャッシュ（~/.cache/zenn-article-textlint）に入れる。
set -euo pipefail

[[ $# -ge 1 && -f "$1" ]] || { echo "使い方: $0 <記事.md> [--fix]" >&2; exit 1; }
article="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
fix="${2:-}"
skill="$(cd "$(dirname "$0")/.." && pwd)"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/zenn-article-textlint"

if [[ ! -x "$cache/node_modules/.bin/textlint" ]]; then
  command -v npm >/dev/null || { echo "error: npm がありません（Node.js を入れてください）" >&2; exit 1; }
  mkdir -p "$cache"
  npm install --silent --no-audit --no-fund --prefix "$cache" textlint@14 textlint-rule-preset-ja-spacing@2 >&2
fi

status=0
"$cache/node_modules/.bin/textlint" --config "$skill/assets/textlintrc.json" ${fix:+--fix} "$article" || status=1

# 見出し（# で始まる行。コードブロックの中は除く）の、日本語と英数字の間のスペースを確かめる
python3 - "$article" <<'PY' || status=1
import re, sys
jp = r'[\u3040-\u30ff\u3400-\u9fff]'
an = r'[A-Za-z0-9]'
bad = re.compile(f'{jp}{an}|{an}{jp}')
ng = 0
infence = False
for n, line in enumerate(open(sys.argv[1], encoding='utf-8'), 1):
    if line.lstrip().startswith('```'):
        infence = not infence
        continue
    if not infence and line.startswith('#') and bad.search(line):
        print(f'{sys.argv[1]}:{n}: 見出しの日本語と英数字の間にスペースがありません: {line.strip()}')
        ng = 1
sys.exit(ng)
PY
exit $status
