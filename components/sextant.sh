#!/usr/bin/env bash

# -----------------------------------------------------------------------------
# SEXTANT - Version 4.0.6 (H Navigator Multi-Process Supervisor)
# Copyright (c) 2026 Harmonious Platform Systems
# https://www.freedompublishersunion.net/h-linux.html
#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at http://mozilla.org/MPL/2.0/.
# -----------------------------------------------------------------------------

if [[ "${1:-}" == "--monitor" ]]; then
  TARGET_PID="$2"
  REFRESH="$3"
  CMD_LABEL="$4"
  _MONITOR_MODE=1
else
  _MONITOR_MODE=0
fi

if [[ $_MONITOR_MODE -eq 1 ]]; then

R=$'\033[0m'
BOLD=$'\033[1m'
DIM=$'\033[2m'
RED=$'\033[31m'
GRN=$'\033[32m'
YLW=$'\033[33m'
ORG=$'\033[38;5;208m'
BLU=$'\033[34m'
MAG=$'\033[35m'
CYN=$'\033[36m'
WHT=$'\033[37m'
BG_BLU=$'\033[44m'
BG_RED=$'\033[41m'
BG_YLW=$'\033[43m'
BG_ORG=$'\033[48;5;208m'
BLK=$'\033[30m'

SPARKS=('▁' '▂' '▃' '▄' '▅' '▆' '▇' '█')
cpu_history=()
MAX_HISTORY=60
PAUSED=0
STATUS_MSG=""
STATUS_TTL=0

tput smcup 2>/dev/null
tput civis 2>/dev/null
stty -echo 2>/dev/null || true
cleanup_monitor() {
  tput cnorm 2>/dev/null
  stty echo 2>/dev/null || true
  tput rmcup 2>/dev/null
  printf '\n'
}
trap cleanup_monitor EXIT INT TERM

set_status() {
  STATUS_MSG="$1"
  STATUS_TTL=3
}

hline() {
  local width=$1 char=${2:-─}
  [[ $width -lt 1 ]] && return
  local line
  printf -v line '%*s' "$width" ''
  printf '%s' "${line// /$char}"
}

bar() {
  local val=$1 max=$2 width=$3 color=$4
  [[ $width -lt 1 ]] && return
  [[ $max   -lt 1 ]] && max=1
  local filled=$(( val * width / max ))
  [[ $filled -gt $width ]] && filled=$width
  [[ $filled -lt 0      ]] && filled=0
  local empty=$(( width - filled ))
  local f_str="" e_str=""
  [[ $filled -gt 0 ]] && printf -v f_str '%*s' "$filled" '' && f_str="${f_str// /█}"
  [[ $empty  -gt 0 ]] && printf -v e_str '%*s' "$empty"  '' && e_str="${e_str// /░}"
  printf '%s%s%s%s%s' "$color" "$f_str" "$DIM" "$e_str" "$R"
}

# ANSI strip
strip_ansi() {
  local s="$1"
  while [[ "$s" =~ $'\033'\[[0-9\;]*[a-zA-Z] ]]; do
    s="${s/${BASH_REMATCH[0]}/}"
  done
  printf '%s' "$s"
}

pad_to() {
  local str=$1 target=$2 clean
  clean=$(strip_ansi "$str")
  local pad=$(( target - ${#clean} ))
  [[ $pad -lt 0 ]] && pad=0
  printf '%s%*s' "$str" "$pad" ''
}

trunc() {
  local str=$1 width=$2
  [[ ${#str} -gt $width ]] && str="${str:0:$width}"
  printf '%s' "$str"
}

sparkline() {
  local max_len=$1
  local total=${#cpu_history[@]}
  local start=0
  (( total > max_len )) && start=$(( total - max_len ))
  local spark='' val idx
  for (( i=start; i<total; i++ )); do
    val=${cpu_history[$i]:-0}
    idx=$(( val * 7 / 100 ))
    (( idx > 7 )) && idx=7
    (( idx < 0 )) && idx=0
    spark+="${SPARKS[$idx]}"
  done
  printf '%s' "$spark"
}

# Integer/fixed-point formatter
fmt_bytes() {
  local bytes=$1
  if (( bytes >= 1073741824 )); then
    local whole=$(( bytes / 1073741824 ))
    local frac=$(( (bytes % 1073741824) * 100 / 1073741824 ))
    printf '%d.%02d GB' "$whole" "$frac"
  elif (( bytes >= 1048576 )); then
    local whole=$(( bytes / 1048576 ))
    local frac=$(( (bytes % 1048576) * 100 / 1048576 ))
    printf '%d.%02d MB' "$whole" "$frac"
  elif (( bytes >= 1024 )); then
    local whole=$(( bytes / 1024 ))
    local frac=$(( (bytes % 1024) * 100 / 1024 ))
    printf '%d.%02d KB' "$whole" "$frac"
  else
    printf '%d B' "$bytes"
  fi
}

# PID tree collector. Starts from TARGET_PID
get_tree_pids() {
  local root=$1
  local queue=("$root")
  local all=("$root")
  local children child
  while (( ${#queue[@]} > 0 )); do
    local curr="${queue[0]}"
    queue=("${queue[@]:1}")
    if [[ -r "/proc/$curr/task/$curr/children" ]]; then
      read -ra children < "/proc/$curr/task/$curr/children" 2>/dev/null || true
    else
      mapfile -t children < <(pgrep -P "$curr" 2>/dev/null)
    fi
    for child in "${children[@]}"; do
      [[ -n "$child" && -d "/proc/$child" ]] && all+=("$child") && queue+=("$child")
    done
  done
  printf '%s\n' "${all[@]}"
}

# Classify process role from /proc/<pid>/cmdline
classify_proc() {
  local pid=$1
  [[ "$pid" == "$TARGET_PID" ]] && printf 'browser' && return
  [[ ! -r "/proc/$pid/cmdline" ]] && printf 'exited' && return
  local cmdline
  cmdline=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null) || { printf 'exited'; return; }
  if [[ "$cmdline" =~ --type=([a-zA-Z0-9_-]+) ]]; then
    local ptype="${BASH_REMATCH[1]}"
    if [[ "$ptype" == "utility" && "$cmdline" =~ --utility-sub-type=([a-zA-Z0-9._-]+) ]]; then
      local sub="${BASH_REMATCH[1]##*.}"
      printf 'util:%s' "${sub:0:12}"
    else
      printf '%s' "$ptype"
    fi
  else
    printf 'helper'
  fi
}

read_net_connections() {
  local pid=$1
  awk '
    FNR > 1 {
      split($2, la, ":"); split($3, ra, ":")
      state = $4
      if      (state == "01") s = "ESTAB"
      else if (state == "0A") s = "LISTEN"
      else next
      lport = strtonum("0x" la[2])
      rport = strtonum("0x" ra[2])
      proto = (FILENAME ~ /tcp6$/) ? "TCP6" : "TCP "
      key = proto ":" lport "->" rport ":" s
      if (!seen[key]++) {
        printf "  %s :%d -> :%d [%s]\n", proto, lport, rport, s
      }
    }
  ' "/proc/$pid/net/tcp" "/proc/$pid/net/tcp6" 2>/dev/null | head -5
}

row() {
  local inner=$1 content=$2
  local padded
  padded=$(pad_to "$content" "$inner")
  printf "${DIM}║${R}%s${DIM}║${R}\n" "$padded"
}

while kill -0 "$TARGET_PID" 2>/dev/null; do

  cols=$(tput cols)
  inner=$(( cols - 2 ))

  if [[ $inner -lt 24 ]]; then
    read -rsn1 -t "$REFRESH" _ 2>/dev/null || sleep "$REFRESH"
    continue
  fi

  if [[ $PAUSED -eq 0 ]]; then
    mapfile -t TREE_PIDS < <(get_tree_pids "$TARGET_PID")
    proc_count=${#TREE_PIDS[@]}
    pid_csv=$(IFS=,; echo "${TREE_PIDS[*]}")

    # Aggregate CPU, MEM, Threads, and collect top consumers across entire tree
    total_cpu="0.0"
    total_mem="0.0"
    total_threads=0
    elapsed="00:00"
    n_browser=0; n_renderer=0; n_gpu=0; n_utility=0; n_zygote=0
    top_procs=()

    while read -r p_pid p_cpu p_mem p_etime p_nlwp; do
      [[ -z "$p_pid" ]] && continue
      [[ "$p_pid" == "$TARGET_PID" ]] && elapsed="$p_etime"
      total_cpu=$(awk -v a="$total_cpu" -v b="$p_cpu" 'BEGIN { printf "%.1f", a + b }')
      total_mem=$(awk -v a="$total_mem" -v b="$p_mem" 'BEGIN { printf "%.1f", a + b }')
      total_threads=$(( total_threads + ${p_nlwp:-0} ))

      role=$(classify_proc "$p_pid")
      case "$role" in
        browser)  (( n_browser++  )) || true ;;
        renderer) (( n_renderer++ )) || true ;;
        gpu*)     (( n_gpu++      )) || true ;;
        zygote)   (( n_zygote++   )) || true ;;
        util*)    (( n_utility++  )) || true ;;
      esac

      top_procs+=("${p_mem}|${p_cpu}|${p_pid}|${role}")
    done < <(ps -o pid=,pcpu=,pmem=,etime=,nlwp= --no-headers -p "$pid_csv" 2>/dev/null | sort -k3 -rn)

    cpu_int=${total_cpu%.*}; cpu_int=${cpu_int:-0}
    mem_int=${total_mem%.*}; mem_int=${mem_int:-0}
    (( cpu_int < 0 )) && cpu_int=0
    (( mem_int < 0 )) && mem_int=0

    cpu_history+=("$cpu_int")
    if (( ${#cpu_history[@]} > MAX_HISTORY )); then
      cpu_history=("${cpu_history[@]:1}")
    fi

    # Aggregate I/O and FDs across all tree PIDs
    io_read=0
    io_write=0
    fd_files=0; fd_socks=0; fd_pipes=0; fd_other=0
    for p in "${TREE_PIDS[@]}"; do
      if [[ -r "/proc/$p/io" ]]; then
        while read -r k v; do
          [[ "$k" == "read_bytes:" ]]  && (( io_read  += v )) || true
          [[ "$k" == "write_bytes:" ]] && (( io_write += v )) || true
        done < "/proc/$p/io" 2>/dev/null
      fi
      if [[ -d "/proc/$p/fd" ]]; then
        for link in /proc/"$p"/fd/*; do
          [[ -L "$link" ]] || continue
          target=$(readlink "$link" 2>/dev/null) || continue
          case "$target" in
            socket:*) (( fd_socks++ )) || true ;;
            pipe:*)   (( fd_pipes++ )) || true ;;
            /*)       (( fd_files++ )) || true ;;
            *)        (( fd_other++ )) || true ;;
          esac
        done
      fi
    done

    io_r_fmt=$(fmt_bytes "$io_read")
    io_w_fmt=$(fmt_bytes "$io_write")
    fd_total=$(( fd_files + fd_socks + fd_pipes + fd_other ))

    net_lines=$(read_net_connections "$TARGET_PID")
  fi

  cpu_col="$GRN"
  mem_col="$ORG"

  spark_max=$(( inner - 12 ))
  [[ $spark_max -lt 1 ]] && spark_max=1
  [[ $spark_max -gt $MAX_HISTORY ]] && spark_max=$MAX_HISTORY
  spark_str=$(sparkline "$spark_max")

  bar_width=$(( inner - 21 ))
  [[ $bar_width -lt 1 ]] && bar_width=1

  frame=''

# Title bar
  state_tag=""
  [[ $PAUSED -eq 1 ]] && state_tag=" [PAUSED]"
  Title=" H-NAVIGATOR • PID ${TARGET_PID} (${proc_count} procs)${state_tag} "
  Title_len=${#Title}
  pad=$(( (cols - Title_len) / 2 ))
  [[ $pad -lt 0 ]] && pad=0
  rpad=$(( cols - Title_len - pad ))
  [[ $rpad -lt 0 ]] && rpad=0
  hdr_bg="$BG_RED"; hdr_fg="$WHT"
  [[ $PAUSED -eq 1 ]] && hdr_bg="$BG_YLW" && hdr_fg="$BLK"
  frame+="${hdr_bg}${BOLD}${hdr_fg}$(printf '%*s' $pad '')${Title}$(printf '%*s' $rpad '')${R}\n\n"

  # Frame 1: Uptime + Process Counts
  frame+="${DIM}╔$(hline $inner ═)╗${R}\n"
  frame+="$(row $inner " ${WHT}${BOLD}UPTIME${R} ${WHT}${elapsed}${R}  ${DIM}threads:${R}${WHT}${total_threads}${R}  ${DIM}R:${R}${WHT}${n_renderer}${R} ${DIM}G:${R}${WHT}${n_gpu}${R} ${DIM}U:${R}${WHT}${n_utility}${R}")\n"
  frame+="${DIM}╚$(hline $inner ═)╝${R}\n\n"

  # Frame 2: CPU, RAM + History
  frame+="${DIM}╔$(hline $inner ═)╗${R}\n"
  frame+="$(row $inner " ${BOLD}${cpu_col}CPU${R}  $(printf '%5s' "$total_cpu")%  $(bar $cpu_int 100 $bar_width $cpu_col)")\n"
  frame+="$(row $inner " ${BOLD}${mem_col}RAM${R}  $(printf '%5s' "$total_mem")%  $(bar $mem_int 100 $bar_width $mem_col)")\n"
  frame+="${DIM}╟$(hline $inner ─)╢${R}\n"
  frame+="$(row $inner " ${DIM}history:${R} ${YLW}${spark_str}${R}")\n"
  frame+="${DIM}╚$(hline $inner ═)╝${R}\n\n"

  # Frame 3: Top Tree Processes
  frame+="${DIM}╔$(hline $inner ═)╗${R}\n"
  frame+="$(row $inner " ${BOLD}${WHT}PROCESS TREE${R}")\n"
  frame+="${DIM}╟$(hline $inner ─)╢${R}\n"
  shown=0
  for entry in "${top_procs[@]}"; do
    (( shown >= 4 )) && break
    IFS='|' read -r p_mem p_cpu p_pid p_role <<< "$entry"
    frame+="$(row $inner "   ${BLU}$(printf '%-16s' "$p_role")${R} ${DIM}pid:${R}${WHT}$(printf '%-7s' "$p_pid")${R}  ${DIM}ram:${R}${WHT}${p_mem}%${R}  ${DIM}cpu:${R}${WHT}${p_cpu}%${R}")\n"
    (( shown++ ))
  done
  frame+="${DIM}╚$(hline $inner ═)╝${R}\n\n"

  # Frame 4: IO + File Descriptors
  frame+="${DIM}╔$(hline $inner ═)╗${R}\n"
  frame+="$(row $inner " ${BOLD}${WHT}IO${R}  ${DIM}read${R} ${WHT}${io_r_fmt}${R}  ${DIM}write${R} ${WHT}${io_w_fmt}${R}")\n"
  frame+="$(row $inner " ${BOLD}${WHT}FD${R}  ${WHT}${fd_total}${R} total  ${DIM}files:${R}${WHT}${fd_files}${R}  ${DIM}socks:${R}${WHT}${fd_socks}${R}  ${DIM}pipes:${R}${WHT}${fd_pipes}${R}")\n"
  frame+="${DIM}╚$(hline $inner ═)╝${R}\n\n"

  # Frame 5: Network
  frame+="${DIM}╔$(hline $inner ═)╗${R}\n"
  frame+="$(row $inner " ${BOLD}${WHT}NETWORK${R}")\n"
  frame+="${DIM}╟$(hline $inner ─)╢${R}\n"
  if [[ -n "$net_lines" ]]; then
    while IFS= read -r line; do
      frame+="$(row $inner " ${DIM}${line}${R}")\n"
    done <<< "$net_lines"
  else
    frame+="$(row $inner " ${DIM}no active sockets${R}")\n"
  fi
  frame+="${DIM}╚$(hline $inner ═)╝${R}\n\n"

  # Bottom Bar: Controls + Status
  if (( STATUS_TTL > 0 )); then
    bot_text=" >> ${STATUS_MSG} "
    bot_bg="$BG_YLW"; bot_fg="$BLK"
    (( STATUS_TTL-- ))
  else
    bot_text=" [p]ause  •  [r]efresh "
    bot_bg="$BG_RED"; bot_fg="$WHT"
    [[ $PAUSED -eq 1 ]] && bot_bg="$BG_YLW" && bot_fg="$BLK"
  fi
  bot_len=${#bot_text}
  bpad=$(( (cols - bot_len) / 2 ))
  [[ $bpad -lt 0 ]] && bpad=0
  brpad=$(( cols - bot_len - bpad ))
  [[ $brpad -lt 0 ]] && brpad=0
  frame+="${bot_bg}${BOLD}${bot_fg}$(printf '%*s' $bpad '')${bot_text}$(printf '%*s' $brpad '')${R}"

  printf '\033[H'
  printf '%b' "$frame"
  printf '\033[J'

  # Non-blocking hotkey read replacing plain sleep
  key=""
  if read -rsn1 -t "$REFRESH" key 2>/dev/null; then
    case "$key" in
      p|P)
        PAUSED=$(( 1 - PAUSED ))
        ;;
      r|R)
        set_status "Refreshed tree (${proc_count} processes)"
        ;;
    esac
  fi
done 2>/dev/null

tput cnorm 2>/dev/null
stty echo 2>/dev/null || true
tput rmcup 2>/dev/null
printf '\n'
printf "${BG_BLU}${BOLD}${WHT} H Navigator session ${TARGET_PID} exited ${R}\n"
read -r -n1 -p 'Press Return to exit...'
exit 0

fi

# ====
# LAUNCHER MODE
# ====

REFRESH=1

usage() {
  printf 'Usage: %s [--rate <seconds>] <command> [args...]\n' "$(basename "$0")"
  printf '  --rate  Refresh interval in seconds (default: 1)\n'
  exit 1
}

while [[ "${1:-}" == --* ]]; do
  case "$1" in
    --rate)
      [[ -z "${2:-}" ]] && usage
      REFRESH="$2"
      shift 2
      ;;
    --help|-h)
      usage
      ;;
    *)
      printf 'Unknown option: %s\n' "$1"
      usage
      ;;
  esac
done

[[ $# -eq 0 ]] && usage

SCRIPT_PATH="$(realpath "$0")"
CMD_LABEL="$(basename "$1")"

"$@" &
TARGET_PID=$!

cleanup_launcher() {
  kill "$TARGET_PID" 2>/dev/null || true
}
trap cleanup_launcher EXIT

if command -v rio &>/dev/null; then
  rio --title "SEXTANT - H Navigator | Blackbox-hwm" -e bash "$SCRIPT_PATH" --monitor "$TARGET_PID" "$REFRESH" "$CMD_LABEL" &
elif command -v cherry-terminal &>/dev/null; then
  cherry-terminal --title "SEXTANT - H Navigator | Blackbox-hwm" bash "$SCRIPT_PATH" --monitor "$TARGET_PID" "$REFRESH" "$CMD_LABEL" &
else
  printf 'Error: no supported terminal console found\n' >&2
  exit 1
fi

wait "$TARGET_PID"
EXIT_CODE=$?
exit "$EXIT_CODE"
