#!/bin/bash
# Claude Code Status Line
# Layout:
#   current folder path
#   repo-name | branch-name
#   [Model] BAR X%

# stdin 全体を変数に読み取る
# JSON 形式であり jq でフィールドを抽出する
input=$(cat)

# 念の為フォールバック
if [ -z "$input" ]; then
    printf "Failed to read statusline input from Claude Code."
    exit 0
fi

CYAN='\033[36m'; GREEN='\033[32m'; YELLOW='\033[33m'; RED='\033[31m'; RESET='\033[0m'

# モデル
MODEL=$(echo "$input" | jq -r '.model.display_name // "Unknown"')

# ディレクトリは~/pathの形式で表示
DIR=$(echo "$input" | jq -r '.workspace.current_dir // empty')
if [ -z "$DIR" ] || [ "$DIR" = "null" ]; then
    DIR="$HOME"
fi
DISPLAY_DIR=$(printf '%s\n' "$DIR" | sed "s|^$HOME|~|")


# Git info
REPO_NAME=""
BRANCH=""
if git -C "$DIR" rev-parse --git-dir > /dev/null 2>&1; then
    REPO_NAME=$(basename "$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null)")
    BRANCH=$(git -C "$DIR" branch --show-current 2>/dev/null)
fi

# コンテキスト使用率
# "// 0" は null のフォールバック
PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' 2>/dev/null | cut -d. -f1)
# 数値以外を弾く
case "$PCT" in
    ''|*[!0-9]*)
        PCT=0
        ;;
esac
# 0-100 の範囲に収める
if [ "$PCT" -lt 0 ]; then
    PCT=0
elif [ "$PCT" -gt 100 ]; then
    PCT=100
fi
# コンテキスト使用状況に基づいてバーの色を選択
if [ "$PCT" -ge 90 ]; then BAR_COLOR="$RED"
elif [ "$PCT" -ge 70 ]; then BAR_COLOR="$YELLOW"
else BAR_COLOR="$GREEN"; fi
# BAR の構成
FILLED=$((PCT / 10)); EMPTY=$((10 - FILLED))
BAR=$(printf "%${FILLED}s" | tr ' ' '█')$(printf "%${EMPTY}s" | tr ' ' '░')

# Line 1: Current folder path
printf '📂 %s\n' "$DISPLAY_DIR"

# Line 2: Repo | Branch
if [ -n "$REPO_NAME" ] && [ -n "$BRANCH" ]; then
    printf '🐙 %s 🌿 %s\n' "$REPO_NAME" "$BRANCH"
elif [ -n "$REPO_NAME" ]; then
    printf '🐙 %s\n' "$REPO_NAME"
fi

# Line 3: [Model] BAR X%
printf '%b\n' "${CYAN}[$MODEL]${RESET} ${BAR_COLOR}${BAR} ${PCT}%${RESET}"
