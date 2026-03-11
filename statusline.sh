#!/bin/bash
# Claude Code Status Line
# Layout:
#   📂 current folder path
#   🐙 repo-name | 🌿 branch-name
#   🧠 [context bar] X% | 💪 Model
#   💰 5h X% (🔄 reset) | 7d X% (🔄 reset)

input=$(cat)

# Parse JSON input
MODEL=$(echo "$input" | jq -r '.model.display_name // "Unknown"')
MODEL_ID=$(echo "$input" | jq -r '.model.id // ""')
DIR=$(echo "$input" | jq -r '.workspace.current_dir // "~"')
CONTEXT_PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)

# Expand ~ for display, but keep it short
DISPLAY_DIR=$(echo "$DIR" | sed "s|^$HOME|~|")

# Git info
REPO_NAME=""
BRANCH=""
if git -C "$DIR" rev-parse --git-dir > /dev/null 2>&1; then
    REPO_NAME=$(basename "$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null)")
    BRANCH=$(git -C "$DIR" branch --show-current 2>/dev/null)
fi

# Build context usage bar (20 chars wide)
BAR_WIDTH=20
FILLED=$((CONTEXT_PCT * BAR_WIDTH / 100))
if [ "$FILLED" -gt "$BAR_WIDTH" ]; then
    FILLED=$BAR_WIDTH
fi
EMPTY=$((BAR_WIDTH - FILLED))
BAR=$(printf '█%.0s' $(seq 1 $FILLED 2>/dev/null))
BAR="${BAR}$(printf '░%.0s' $(seq 1 $EMPTY 2>/dev/null))"
if [ "$FILLED" -eq 0 ]; then
    BAR=$(printf '░%.0s' $(seq 1 $BAR_WIDTH))
fi

# Model display name
case "$MODEL_ID" in
    *opus*) MODEL_DISPLAY="Opus 4.6" ;;
    *sonnet*) MODEL_DISPLAY="Sonnet 4.6" ;;
    *haiku*) MODEL_DISPLAY="Haiku 4.5" ;;
    *) MODEL_DISPLAY="$MODEL" ;;
esac

# 5h/7d usage tracking
USAGE_FILE="$HOME/.claude/usage_log.jsonl"
NOW=$(date +%s)
COST=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
SESSION_ID=$(echo "$input" | jq -r '.session_id // "unknown"')

# Log current session cost (append only if cost changed)
LAST_ENTRY=$(tail -1 "$USAGE_FILE" 2>/dev/null)
LAST_SID=$(echo "$LAST_ENTRY" | jq -r '.sid // ""' 2>/dev/null)
LAST_COST=$(echo "$LAST_ENTRY" | jq -r '.cost // 0' 2>/dev/null)
if [ "$LAST_SID" != "$SESSION_ID" ] || [ "$LAST_COST" != "$COST" ]; then
    echo "{\"ts\":$NOW,\"sid\":\"$SESSION_ID\",\"cost\":$COST}" >> "$USAGE_FILE" 2>/dev/null
fi

# Calculate 5h window usage
FIVE_H_AGO=$((NOW - 18000))
COST_5H=$(awk -F'"' -v cutoff="$FIVE_H_AGO" '
    BEGIN { total=0 }
    {
        match($0, /"ts":([0-9]+)/, ts)
        match($0, /"cost":([0-9.]+)/, c)
        if (ts[1]+0 >= cutoff) total += c[1]+0
    }
    END { printf "%.2f", total }
' "$USAGE_FILE" 2>/dev/null)
[ -z "$COST_5H" ] && COST_5H="0.00"

# Calculate 7d window usage
SEVEN_D_AGO=$((NOW - 604800))
COST_7D=$(awk -F'"' -v cutoff="$SEVEN_D_AGO" '
    BEGIN { total=0 }
    {
        match($0, /"ts":([0-9]+)/, ts)
        match($0, /"cost":([0-9.]+)/, c)
        if (ts[1]+0 >= cutoff) total += c[1]+0
    }
    END { printf "%.2f", total }
' "$USAGE_FILE" 2>/dev/null)
[ -z "$COST_7D" ] && COST_7D="0.00"

# 5h reset time (next 5h boundary from oldest entry in window)
RESET_5H=$(date -v+5H "+%-l%p" 2>/dev/null | tr '[:upper:]' '[:lower:]')
[ -z "$RESET_5H" ] && RESET_5H=$(date -d "+5 hours" "+%-l%P" 2>/dev/null)

# 7d reset date
RESET_7D=$(date -v+7d "+%-m/%-d %-l%p" 2>/dev/null | tr '[:upper:]' '[:lower:]')
[ -z "$RESET_7D" ] && RESET_7D=$(date -d "+7 days" "+%-m/%-d %-l%P" 2>/dev/null)

# Line 1: Current folder path
echo "📂 $DISPLAY_DIR"

# Line 2: Repo | Branch
if [ -n "$REPO_NAME" ] && [ -n "$BRANCH" ]; then
    echo "🐙 $REPO_NAME  |  🌿 $BRANCH"
elif [ -n "$REPO_NAME" ]; then
    echo "🐙 $REPO_NAME"
fi

# Line 3: Context usage | Model
echo "🧠 $BAR ${CONTEXT_PCT}%  |  💪 $MODEL_DISPLAY"

# Line 4: 5h/7d usage
echo "💰 5h \$${COST_5H} (🔄 ${RESET_5H})  |  7d \$${COST_7D} (🔄 ${RESET_7D})"
