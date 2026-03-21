#!/bin/bash
# Claude Code Status Line
# Layout:
#   📂 current folder path
#   🐙 repo-name 🌿 branch-name
#   [Model] BAR X% | 5h BAR Y% @hh:mm | 7d BAR Z% @day-of-week, hh:mm

# stdin 全体を変数に読み取る
# JSON 形式であり jq でフィールドを抽出する
input=$(cat)

# 念の為フォールバック
if [ -z "$input" ]; then
    printf "Failed to read statusline input from Claude Code."
    exit 0
fi

# 壊れた JSON は以降の jq エラーを避けるため即終了する
if ! printf '%s' "$input" | jq empty >/dev/null 2>&1; then
    printf "Failed to parse statusline input from Claude Code."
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

# パーセント値を 0-100 に正規化してバーを生成する関数
normalize_pct() {
    local p="$1"
    case "$p" in ''|*[!0-9]*) p=0 ;; esac
    [ "$p" -lt 0 ] && p=0
    [ "$p" -gt 100 ] && p=100
    echo "$p"
}
make_bar() {
    local p="$1"
    local filled=$((p / 10)); local empty=$((10 - filled))
    printf "%${filled}s" | tr ' ' '█'
    printf "%${empty}s" | tr ' ' '░'
}
bar_color() {
    local p="$1"
    if [ "$p" -ge 90 ]; then echo "$RED"
    elif [ "$p" -ge 70 ]; then echo "$YELLOW"
    else echo "$GREEN"; fi
}

# コンテキスト使用率
PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' 2>/dev/null | cut -d. -f1)
PCT=$(normalize_pct "$PCT")
BAR_COLOR=$(bar_color "$PCT")
BAR=$(make_bar "$PCT")

# レートリミット (5h)
FIVE_PCT_RAW=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty' 2>/dev/null | cut -d. -f1)
FIVE_RESET=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty' 2>/dev/null)

# レートリミット (7d)
SEVEN_PCT_RAW=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty' 2>/dev/null | cut -d. -f1)
SEVEN_RESET=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty' 2>/dev/null)

# unix epoch → 表示文字列
format_hhmm() {
    local epoch="$1"
    [ -z "$epoch" ] && echo "" && return
    date -r "$epoch" '+%H:%M' 2>/dev/null || date -d "@$epoch" '+%H:%M' 2>/dev/null
}
format_day_hhmm() {
    local epoch="$1"
    [ -z "$epoch" ] && echo "" && return
    local day
    day=$(date -r "$epoch" '+%u' 2>/dev/null || date -d "@$epoch" '+%u' 2>/dev/null)
    local time
    time=$(date -r "$epoch" '+%H:%M' 2>/dev/null || date -d "@$epoch" '+%H:%M' 2>/dev/null)
    local days=("" "Mon" "Tue" "Wed" "Thu" "Fri" "Sat" "Sun")
    echo "${days[$day]}, ${time}"
}

# Line 1: Current folder path
printf '📂 %s\n' "$DISPLAY_DIR"

# Line 2: Repo | Branch
if [ -n "$REPO_NAME" ] && [ -n "$BRANCH" ]; then
    printf '🐙 %s 🌿 %s\n' "$REPO_NAME" "$BRANCH"
elif [ -n "$REPO_NAME" ]; then
    printf '🐙 %s\n' "$REPO_NAME"
fi

# Line 3: [Model] BAR X% | 5h BAR Y% @hh:mm | 7d BAR Z% @day-of-week, hh:mm
LINE3="${CYAN}[$MODEL]${RESET} ${BAR_COLOR}${BAR} ${PCT}%${RESET}"

if [ -n "$FIVE_PCT_RAW" ]; then
    FIVE_PCT=$(normalize_pct "$FIVE_PCT_RAW")
    FIVE_BAR=$(make_bar "$FIVE_PCT")
    FIVE_COLOR=$(bar_color "$FIVE_PCT")
    FIVE_TIME=$(format_hhmm "$FIVE_RESET")
    FIVE_LABEL="${FIVE_COLOR}${FIVE_BAR} ${FIVE_PCT}%${RESET}"
    [ -n "$FIVE_TIME" ] && FIVE_LABEL="${FIVE_LABEL} @${FIVE_TIME}"
    LINE3="${LINE3} | 5h ${FIVE_LABEL}"
fi

if [ -n "$SEVEN_PCT_RAW" ]; then
    SEVEN_PCT=$(normalize_pct "$SEVEN_PCT_RAW")
    SEVEN_BAR=$(make_bar "$SEVEN_PCT")
    SEVEN_COLOR=$(bar_color "$SEVEN_PCT")
    SEVEN_DAY=$(format_day_hhmm "$SEVEN_RESET")
    SEVEN_LABEL="${SEVEN_COLOR}${SEVEN_BAR} ${SEVEN_PCT}%${RESET}"
    [ -n "$SEVEN_DAY" ] && SEVEN_LABEL="${SEVEN_LABEL} @${SEVEN_DAY}"
    LINE3="${LINE3} | 7d ${SEVEN_LABEL}"
fi

printf '%b\n' "$LINE3"
