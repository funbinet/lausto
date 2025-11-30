#!/bin/bash
# TOOLNAME: lausto
# Author: Funbinet Ops
# Description: John the Ripper interactive wrapper — wordlist, incremental, mask, external, sessions, parsing and results management.

set -euo pipefail
IFS=$'\n\t'

RED="\e[31m"; GREEN="\e[32m"; YELLOW="\e[33m"; CYAN="\e[36m"; BLUE="\e[34m"; RESET="\e[0m"

banner() {
        local NOW
        NOW=$(get_timestamp)
        printf "${RED}  ╔═════════════════════════╗${RESET}"
        printf "\n${RED}  ║${RESET}${GREEN}       L Λ U S T O       ${RESET}${RED}║${RESET}"
        printf "\n${RED}  ║  Git Terminal Automata  ║${RESET}"
        printf "\n${RED}  ║     Author: ${RESET}${GREEN}Funbin💀${RESET}${RED}    ║${RESET}"
        printf "\n${RED}  ╚═════════════════════════╝${RESET}"
        printf "\n${RED}  [%s]:[EAT]${RESET}\n\n" "$NOW"
}
TOOLNAME="lausto"
WORKDIR="$PWD"
RESULTS_DIR="$WORKDIR/results"
LOGFILE="$RESULTS_DIR/${TOOLNAME}_$(date '+%Y%m%dT%H%M%S').log"
mkdir -p "$RESULTS_DIR"

JOHN_CMD="john"
DEFAULT_WORDLIST="$WORKDIR/rockyou.txt"
DEFAULT_SESSION_PREFIX="lausto"

get_ts(){ date '+%Y-%m-%d_%H-%M-%S'; }
get_display_ts(){ date '+%Y-%m-%d:%H:%M:%S:%Z'; }
pause(){ read -rp "$(printf "${GREEN}[${TOOLNAME}]::[Next]:${RESET} Press Enter to continue ${YELLOW}(or Ctrl+C)${RESET}\n ")" _; }
safefn(){ echo "$1" | sed -E 's#[/:]+#_#g' | sed -E 's/[^A-Za-z0-9._-]//g' | cut -c1-220; }

check_deps() {
    echo -e ""
    echo -e "${CYAN}[?]::[Checking Dependencies]${RESET}"
    local DEPS=(john unshadow sshpass)
    local miss=()
    for d in "${DEPS[@]}"; do
        if ! command -v "$d" &>/dev/null; then
            echo -e "${RED}[✖]:: ${d} not found${RESET}"
            miss+=("$d")
        else
            echo -e "${GREEN}[✔]:: ${d} found${RESET}"
        fi
    done
    if [ "${#miss[@]}" -gt 0 ]; then
        echo -e ""
        echo -e "${YELLOW}[+] Attempting apt install: ${miss[*]}${RESET}"
        sudo apt-get update -qq
        for p in "${miss[@]}"; do
            sudo apt-get install -y "$p" >/dev/null 2>&1 && echo -e "${GREEN}[✔]:: Installed $p${RESET}" || echo -e "${RED}[✖]:: Failed $p${RESET}"
        done
    fi
    echo -e ""
}

save_result() {
    local tag="$1"; local target="$2"
    local out="$RESULTS_DIR/${TOOLNAME}_${tag}_$(safefn "$target")_$(date '+%Y%m%dT%H%M%S').txt"
    printf "[%s] %s | %s\n" "$(date '+%F %T')" "$TOOLNAME" "$tag" > "$out"
    cat - >> "$out"
    echo -e ""
    echo -e "${GREEN}[✔]:: Saved: ${CYAN}${out}${RESET}"
    echo "$out" >> "$LOGFILE"
}

run_john_wordlist() {
    local pwfile="$1"; local wordlist="${2:-$DEFAULT_WORDLIST}"; local session="${3:-${DEFAULT_SESSION_PREFIX}_wl_$(get_ts)}"
    if [ ! -f "$pwfile" ]; then
        echo -e "${RED}[✖]:: Password file not found: $pwfile${RESET}"; return 1
    fi
    if [ ! -f "$wordlist" ]; then
        echo -e "${YELLOW}[!]:: Wordlist not found: ${wordlist}. Proceeding, but likely no matches.${RESET}"
    fi
    tmpf=$(mktemp)
    echo -e "${CYAN}[${TOOLNAME}]::[john -wordlist] session:${session} target:${pwfile}${RESET}"
    $JOHN_CMD --session="$session" --wordlist="$wordlist" "$pwfile" 2>&1 | tee "$tmpf" >/dev/null
    cat "$tmpf" | save_result "john_wordlist" "$pwfile"
    rm -f "$tmpf"
}

run_john_incremental() {
    local pwfile="$1"; local mode="${2:-$JOHN_CMD}"; local session="${3:-${DEFAULT_SESSION_PREFIX}_inc_$(get_ts)}"
    if [ ! -f "$pwfile" ]; then
        echo -e "${RED}[✖]:: Password file not found: $pwfile${RESET}"; return 1
    fi
    tmpf=$(mktemp)
    echo -e "${CYAN}[${TOOLNAME}]::[john --incremental] session:${session} target:${pwfile}${RESET}"
    $JOHN_CMD --session="$session" --incremental "$pwfile" 2>&1 | tee "$tmpf" >/dev/null
    cat "$tmpf" | save_result "john_incremental" "$pwfile"
    rm -f "$tmpf"
}

run_john_mask() {
    local pwfile="$1"; local mask="$2"; local session="${3:-${DEFAULT_SESSION_PREFIX}_mask_$(get_ts)}"
    if [ ! -f "$pwfile" ]; then
        echo -e "${RED}[✖]:: Password file not found: $pwfile${RESET}"; return 1
    fi
    tmpf=$(mktemp)
    echo -e "${CYAN}[${TOOLNAME}]::[john --mask] session:${session} mask:${mask}${RESET}"
    $JOHN_CMD --session="$session" --mask="$mask" "$pwfile" 2>&1 | tee "$tmpf" >/dev/null
    cat "$tmpf" | save_result "john_mask" "$pwfile"
    rm -f "$tmpf"
}

run_john_external() {
    local pwfile="$1"; local extmode="$2"; local session="${3:-${DEFAULT_SESSION_PREFIX}_ext_$(get_ts)}"
    if [ ! -f "$pwfile" ]; then
        echo -e "${RED}[✖]:: Password file not found: $pwfile${RESET}"; return 1
    fi
    tmpf=$(mktemp)
    echo -e "${CYAN}[${TOOLNAME}]::[john --external] session:${session} mode:${extmode}${RESET}"
    $JOHN_CMD --session="$session" --external="$extmode" "$pwfile" 2>&1 | tee "$tmpf" >/dev/null
    cat "$tmpf" | save_result "john_external" "$pwfile"
    rm -f "$tmpf"
}

show_cracked() {
    local pwfile="$1"
    if [ ! -f "$pwfile" ]; then
        echo -e "${RED}[✖]:: Password file not found: $pwfile${RESET}"; return 1
    fi
    tmpf=$(mktemp)
    echo -e "${CYAN}[${TOOLNAME}]::[john --show] ${pwfile}${RESET}"
    $JOHN_CMD --show "$pwfile" 2>&1 | tee "$tmpf" >/dev/null
    cat "$tmpf" | save_result "john_show" "$pwfile"
    rm -f "$tmpf"
}

list_formats() {
    echo -e "${CYAN}[${TOOLNAME}]::[Available hash formats]${RESET}"
    $JOHN_CMD --list=formats 2>/dev/null || echo -e "${YELLOW}[!]:: Could not list formats${RESET}"
}

restore_session() {
    local session_name="$1"
    if [ -z "$session_name" ]; then
        echo -e "${RED}[✖]:: Session name required${RESET}"; return 1
    fi
    tmpf=$(mktemp)
    echo -e "${CYAN}[${TOOLNAME}]::[john --restore] session:${session_name}${RESET}"
    $JOHN_CMD --restore="$session_name" 2>&1 | tee "$tmpf" >/dev/null
    cat "$tmpf" | save_result "john_restore" "$session_name"
    rm -f "$tmpf"
}

list_sessions() {
    echo -e "${CYAN}[${TOOLNAME}]::[Sessions (rec files)]${RESET}"
    ls -1t john.*.rec 2>/dev/null || echo -e "${YELLOW}[!]:: No session rec files found${RESET}"
}

run_custom() {
    local args="$*"
    if [ -z "$args" ]; then
        echo -e "${RED}[✖]:: Provide john args${RESET}"; return 1
    fi
    tmpf=$(mktemp)
    echo -e "${CYAN}[${TOOLNAME}]::[john ${args}]${RESET}"
    $JOHN_CMD $args 2>&1 | tee "$tmpf" >/dev/null
    cat "$tmpf" | save_result "john_custom" "custom"
    rm -f "$tmpf"
}

view_results() {
    echo -e ""
    echo -e "${CYAN}[${TOOLNAME}]::[Result Files]${RESET}"
    shopt -s nullglob
    local files=("$RESULTS_DIR"/*"${TOOLNAME}"*.txt)
    shopt -u nullglob
    if [ ${#files[@]} -eq 0 ]; then
        echo -e "${YELLOW}[!]:: No result files found.${RESET}"
        return 0
    fi
    local i=1
    for f in "${files[@]}"; do
        echo -e "  [${YELLOW}$i${RESET}]:: $(basename "$f")"
        ((i++))
    done
    echo -e ""
    echo -e "  [${YELLOW}$i${RESET}]:: Cancel"
    read -rp "$(printf "${BLUE}[?]:: Choose file (number): ${RESET}")" choice
    if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice < i )); then
        local sel="${files[$((choice-1))]}"
        if command -v xdg-open &>/dev/null; then
            xdg-open "$sel" & disown
        elif command -v nano &>/dev/null; then
            nano "$sel"
        else
            less "$sel"
        fi
    fi
}

show_config() {
    echo -e ""
    echo -e "${CYAN}[${TOOLNAME}]::[ Current ]${RESET}"
    echo -e "  ${YELLOW}Results dir:${RESET} ${RESULTS_DIR}"
    echo -e "  ${YELLOW}john:${RESET} $(command -v $JOHN_CMD || echo 'missing')"
    echo -e "  ${YELLOW}Default wordlist:${RESET} ${DEFAULT_WORDLIST}"
    echo -e "  ${YELLOW}Logfile:${RESET} ${LOGFILE}"
}

quick_menu() {
    echo -e ""
    echo -e "${CYAN}[=]::[Quick Actions]${RESET}"
    echo -e ""
    echo -e "${YELLOW}  [1]:: Wordlist mode (rockyou default)${RESET}"
    echo -e "${YELLOW}  [2]:: Incremental (brute)${RESET}"
    echo -e "${YELLOW}  [3]:: Mask mode${RESET}"
    echo -e "${YELLOW}  [4]:: Show cracked${RESET}"
    echo -e "${YELLOW}  [5]:: List formats${RESET}"
    echo -e "${YELLOW}  [6]:: Return${RESET}"
    read -rp "$(printf "${BLUE}[?]: Select: ${RESET}")" q
    case $q in
        1)
            read -rp "$(printf "${CYAN}[?]: Path to password-hash file: ${RESET}")" pfile
            run_john_wordlist "$pfile" "$DEFAULT_WORDLIST"
            ;;
        2)
            read -rp "$(printf "${CYAN}[?]: Path to password-hash file: ${RESET}")" pfile
            run_john_incremental "$pfile"
            ;;
        3)
            read -rp "$(printf "${CYAN}[?]: Path to password-hash file: ${RESET}")" pfile
            read -rp "$(printf "${CYAN}[?]: Mask (e.g. ?l?l?l?d): ${RESET}")" mask
            run_john_mask "$pfile" "$mask"
            ;;
        4)
            read -rp "$(printf "${CYAN}[?]: Path to password-hash file: ${RESET}")" pfile
            show_cracked "$pfile"
            ;;
        5) list_formats ;;
        *) return 0 ;;
    esac
}

main_menu() {
    check_deps
    banner
    echo -e ""
    echo -e "${CYAN}[=]::[${TOOLNAME}]: Started${RESET}"
    echo -e "${YELLOW}[${TOOLNAME}]::[$(date '+%Y-%m-%d %H:%M:%S')]:[EAT]${RESET}"
    echo -e ""
    while true; do
        echo -e "${BLUE}     [ MAIN MENU ]${RESET}"
        echo -e ""
        echo -e "${YELLOW}     [1]:: Quick Actions${RESET}"
        echo -e "${YELLOW}     [2]:: Custom john command${RESET}"
        echo -e "${YELLOW}     [3]:: Restore session${RESET}"
        echo -e "${YELLOW}     [4]:: List rec sessions${RESET}"
        echo -e "${YELLOW}     [5]:: View Results${RESET}"
        echo -e "${YELLOW}     [6]:: Show Config${RESET}"
        echo -e "${RED}     [7]:: Exit${RESET}"
        echo -e ""
        read -rp "$(printf "${BLUE}[${TOOLNAME}]::[SELECT OPTION]: ${RESET}")" opt
        case $opt in
            1) quick_menu ;;
            2)
                echo -e ""
                read -rp "$(printf "${CYAN}[?]: Enter full john args (example: --wordlist=rockyou.txt hashes.txt): ${RESET}")" args
                run_custom $args
                ;;
            3)
                read -rp "$(printf "${CYAN}[?]: Session name to restore (john.*.rec or session name): ${RESET}")" s
                restore_session "$s"
                ;;
            4) list_sessions ;;
            5) view_results ;;
            6) show_config ;;
            7) echo -e "${RED}[✖]:: Exiting${RESET}"; exit 0 ;;
            *) echo -e "${RED}[✖]:: Invalid Option${RESET}" ;;
        esac
        echo -e ""
        pause
    done
}

main_menu

