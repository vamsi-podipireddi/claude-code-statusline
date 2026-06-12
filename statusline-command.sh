#!/bin/bash
# ~/.claude/statusline-command.sh
# Claude Code statusline: user@host, cwd, git branch, model + effort,
# caveman badge, context-window bar, plan rate-limit usage (claude.ai /usage).
#
# Reads JSON payload from stdin (Claude Code statusLine protocol).
# Mid-tone 256-color palette — readable on both dark and light backgrounds.
# Icons require a Nerd Font (classic FA range f000-f2ff + powerline e0a0).

# --- Palette ---
C_USER='\033[1;38;5;35m'    # green
C_DIR='\033[1;38;5;32m'     # blue
C_GIT='\033[38;5;140m'      # soft purple
C_MODEL='\033[1;38;5;170m'  # orchid
C_EFFORT='\033[38;5;172m'   # amber-orange
C_CAVE='\033[38;5;137m'     # clay
C_OK='\033[38;5;35m'        # green  (< 50%)
C_WARN='\033[38;5;172m'     # amber  (< 80%)
C_HOT='\033[1;38;5;167m'    # red    (>= 80%)
C_LBL='\033[38;5;244m'      # dim labels / secondary text
R='\033[0m'

SEP=$(printf "  ${C_LBL}\xe2\x94\x82${R}  ")   # │ with breathing room

# --- Read stdin JSON once ---
INPUT=$(cat)

# --- user@host + cwd (with ~ shortening) ---
DIR="${PWD/#$HOME/\~}"
USER_SEG=$(printf "${C_USER}\xef\x80\x87 %s@%s${R}" "$(whoami)" "$(hostname -s)")   #  user
DIR_SEG=$(printf "${C_DIR}\xef\x81\xbb %s${R}" "$DIR")                              #  folder

# --- git branch (only inside a repo) ---
GIT_SEG=""
BRANCH=$(git branch --show-current 2>/dev/null)
if [ -n "$BRANCH" ]; then
  GIT_SEG=$(printf "${C_GIT}\xee\x82\xa0 %s${R}" "$BRANCH")                         #  branch
fi

# --- Parse model / effort / context / rate limits from JSON (jq, python3 fallback) ---
MODEL_NAME="" EFFORT_LEVEL="" USED_PCT="" TOTAL_INPUT="" WINDOW_SIZE=""
RL_5H="" RL_7D="" RL_5H_RESET="" RL_7D_RESET=""
if command -v jq >/dev/null 2>&1; then
  IFS='|' read -r MODEL_NAME EFFORT_LEVEL USED_PCT TOTAL_INPUT WINDOW_SIZE RL_5H RL_7D RL_5H_RESET RL_7D_RESET <<EOF
$(printf '%s' "$INPUT" | jq -r '[
    (.model.display_name // ""),
    (.effort.level // ""),
    (.context_window.used_percentage // ""),
    (.context_window.total_input_tokens // ""),
    (.context_window.context_window_size // ""),
    (.rate_limits.five_hour.used_percentage // ""),
    (.rate_limits.seven_day.used_percentage // ""),
    (.rate_limits.five_hour.resets_at // ""),
    (.rate_limits.seven_day.resets_at // "")
  ] | map(tostring) | join("|")' 2>/dev/null)
EOF
elif command -v python3 >/dev/null 2>&1; then
  IFS='|' read -r MODEL_NAME EFFORT_LEVEL USED_PCT TOTAL_INPUT WINDOW_SIZE RL_5H RL_7D RL_5H_RESET RL_7D_RESET <<EOF
$(printf '%s' "$INPUT" | python3 -c '
import sys, json
try:
    d = json.load(sys.stdin)
except Exception:
    d = {}
cw = d.get("context_window") or {}
rl = d.get("rate_limits") or {}
def s(v): return "" if v is None else str(v)
print(s((d.get("model") or {}).get("display_name")),
      s((d.get("effort") or {}).get("level")),
      s(cw.get("used_percentage")),
      s(cw.get("total_input_tokens")),
      s(cw.get("context_window_size")),
      s((rl.get("five_hour") or {}).get("used_percentage")),
      s((rl.get("seven_day") or {}).get("used_percentage")),
      s((rl.get("five_hour") or {}).get("resets_at")),
      s((rl.get("seven_day") or {}).get("resets_at")), sep="|")
' 2>/dev/null)
EOF
fi

# --- Model + effort segment ---
MODEL_SEG=""
if [ -n "$MODEL_NAME" ]; then
  MODEL_SEG=$(printf "${C_MODEL}\xe2\x9c\xbb %s${R}" "$MODEL_NAME")                 # ✻
  if [ -n "$EFFORT_LEVEL" ]; then
    MODEL_SEG=$(printf '%s %s' "$MODEL_SEG" "$(printf "${C_EFFORT}\xef\x83\xa4 %s${R}" "$EFFORT_LEVEL")")  #  gauge
  fi
fi

# --- Caveman badge ---
FLAG="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/.caveman-active"
CAVE_SEG=""
if [ ! -L "$FLAG" ] && [ -f "$FLAG" ]; then
  MODE=$(head -c 64 "$FLAG" 2>/dev/null | tr -d '\n\r' | tr '[:upper:]' '[:lower:]')
  MODE=$(printf '%s' "$MODE" | tr -cd 'a-z0-9-')
  case "$MODE" in
    off) ;;
    lite|full|ultra|wenyan-lite|wenyan|wenyan-full|wenyan-ultra|commit|review|compress|'')
      if [ -z "$MODE" ] || [ "$MODE" = "full" ]; then
        CAVE_SEG=$(printf "${C_CAVE}\xf0\x9f\x97\xbf caveman${R}")
      else
        CAVE_SEG=$(printf "${C_CAVE}\xf0\x9f\x97\xbf caveman:%s${R}" "$MODE")
      fi
      ;;
  esac
fi

# --- Shared helpers ---
pct_color() {
  if   [ "$1" -ge 80 ] 2>/dev/null; then printf '%s' "$C_HOT"
  elif [ "$1" -ge 50 ] 2>/dev/null; then printf '%s' "$C_WARN"
  else printf '%s' "$C_OK"; fi
}
fmt_k() {
  # 850 -> 850 | 85432 -> 85k | 1000000 -> 1M | 1500000 -> 1.5M
  awk -v n="$1" 'BEGIN{
    if (n >= 1000000)   printf "%.1fM", n/1000000;
    else if (n >= 1000) printf "%.0fk", n/1000;
    else                printf "%d", n }' | sed 's/\.0M/M/'
}

# --- Context usage: continuous two-tone bar + pct + compact tokens ---
CTX_SEG=""
if [ -n "$TOTAL_INPUT" ] && [ "$TOTAL_INPUT" -ge 0 ] 2>/dev/null; then
  TOTAL_FMT=$(fmt_k "$TOTAL_INPUT")
  if [ -n "$USED_PCT" ]; then
    PCT_INT=$(printf '%.0f' "$USED_PCT" 2>/dev/null)
    C_CTX=$(pct_color "$PCT_INT")
    FILLED=$(( (PCT_INT * 8 + 50) / 100 )); [ "$FILLED" -gt 8 ] && FILLED=8
    [ "$PCT_INT" -gt 0 ] && [ "$FILLED" -lt 1 ] && FILLED=1
    BAR="${C_CTX}"
    i=0
    while [ "$i" -lt 8 ]; do
      [ "$i" -eq "$FILLED" ] && BAR="${BAR}${C_LBL}"
      BAR="${BAR}\xe2\x94\x81"                                                      # ━
      i=$((i+1))
    done
    BAR="${BAR}${R}"
    if [ -n "$WINDOW_SIZE" ] && [ "$WINDOW_SIZE" -gt 0 ] 2>/dev/null; then
      WINDOW_FMT=$(fmt_k "$WINDOW_SIZE")
      CTX_SEG=$(printf "${BAR} ${C_CTX}\033[1m%s%%${R} ${C_LBL}%s/%s${R}" "$PCT_INT" "$TOTAL_FMT" "$WINDOW_FMT")
    else
      CTX_SEG=$(printf "${BAR} ${C_CTX}\033[1m%s%%${R}" "$PCT_INT")
    fi
  else
    CTX_SEG=$(printf "${C_LBL}\xef\x87\x80 %s tok${R}" "$TOTAL_FMT")                #  database
  fi
fi

# --- Plan rate-limit usage (same values as claude.ai /usage; Pro/Max only) ---
NOW=$(date +%s)
rl_reset() {
  # epoch -> compact time-until-reset: 42m / 3h10m / 2d4h
  local left=$(( $1 - NOW ))
  [ "$left" -lt 0 ] && left=0
  if   [ "$left" -ge 86400 ]; then printf '%dd%dh' $((left/86400)) $((left%86400/3600))
  elif [ "$left" -ge 3600 ];  then printf '%dh%dm' $((left/3600))  $((left%3600/60))
  else printf '%dm' $((left/60)); fi
}
rl_window() {
  # $1=label  $2=used_pct  $3=resets_at  ->  "label 7% · 2h51m" (label/reset dim, pct colored)
  local pct reset seg
  pct=$(printf '%.0f' "$2" 2>/dev/null)
  seg=$(printf "${C_LBL}%s${R} $(pct_color "$pct")\033[1m%s%%${R}" "$1" "$pct")
  if [ -n "$3" ] && [ "$3" -gt 0 ] 2>/dev/null; then
    reset=$(rl_reset "$3")
    seg=$(printf "%s ${C_LBL}\xc2\xb7 %s${R}" "$seg" "$reset")                      # · separator
  fi
  printf '%s' "$seg"
}
RL_SEG=""
[ -n "$RL_5H" ] && RL_SEG=$(rl_window "5h" "$RL_5H" "$RL_5H_RESET")
if [ -n "$RL_7D" ]; then
  WK=$(rl_window "7d" "$RL_7D" "$RL_7D_RESET")
  RL_SEG="${RL_SEG:+$RL_SEG   }$WK"
fi

# --- Assemble ---
OUT="$USER_SEG$SEP$DIR_SEG"
[ -n "$GIT_SEG" ]   && OUT="$OUT$SEP$GIT_SEG"
[ -n "$MODEL_SEG" ] && OUT="$OUT$SEP$MODEL_SEG"
[ -n "$CAVE_SEG" ]  && OUT="$OUT$SEP$CAVE_SEG"
[ -n "$CTX_SEG" ]   && OUT="$OUT$SEP$CTX_SEG"
[ -n "$RL_SEG" ]    && OUT="$OUT$SEP$RL_SEG"

printf '%b' "$OUT"
