#!/usr/bin/env bash
# Febreze Sysman - Standalone single-file systemd process manager
# Usage: bash <(curl -fsSL https://raw.githubusercontent.com/febreze-gamerz/FebrezeSysman/main/install.sh)
set -Eeuo pipefail
IFS=$'\n\t'
export LC_ALL=C

VERSION="0.1.2"
APP_DIR="/etc/sysman/apps"
UNIT_DIR="/etc/systemd/system"
INSTALL_PATH="/usr/local/lib/sysman/sysman"
BIN_PATH="/usr/local/bin/sysman"
REPO_URL="https://raw.githubusercontent.com/febreze-gamerz/FebrezeSysman/main/install.sh"
SELF="${BASH_SOURCE[0]:-}"
NAME="Febreze Sysman"

if [[ -t 1 ]] && [[ "${NO_COLOR:-}" != "1" ]] && [[ "${TERM:-}" != "dumb" ]]; then
    BLUE=$'\033[38;5;39m'
    CYAN=$'\033[38;5;81m'
    GREEN=$'\033[38;5;84m'
    YELLOW=$'\033[38;5;221m'
    RED=$'\033[38;5;204m'
    WHITE=$'\033[38;5;255m'
    DIM=$'\033[38;5;245m'
    BOLD=$'\033[1m'
    RESET=$'\033[0m'
else
    BLUE='' CYAN='' GREEN='' YELLOW='' RED='' WHITE='' DIM='' BOLD='' RESET=''
fi

info()    { printf '%b[INFO]%b %b%s%b\n' "$BOLD$CYAN" "$RESET" "$WHITE" "$*" "$RESET"; }
ok()      { printf '%b[ OK ]%b %b%s%b\n' "$BOLD$GREEN" "$RESET" "$WHITE" "$*" "$RESET"; }
warn()    { printf '%b[WARN]%b %b%s%b\n' "$BOLD$YELLOW" "$RESET" "$YELLOW" "$*" "$RESET" >&2; }
err()     { printf '%b[FAIL]%b %b%s%b\n' "$BOLD$RED" "$RESET" "$RED" "$*" "$RESET" >&2; }
line()    { printf '%b%s%b\n' "$BLUE" "────────────────────────────────────────────────────────────" "$RESET"; }
die()     { err "$*"; exit 1; }
need()    { command -v "$1" >/dev/null 2>&1; }
pause()   { printf '\n'; read -r -p "Press Enter to continue..." _ || true; }

# Count display columns, ignoring ANSI escape codes.
visible_len() {
    local s="$1"
    if need python3; then
        python3 -c '
import re, sys
ansi_re = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")
print(len(ansi_re.sub("", sys.argv[1])))
' "$s"
        return
    fi
    local esc=$'\033' out="" i=0 ch n=${#s}
    while (( i < n )); do
        ch="${s:i:1}"
        if [[ "$ch" == "$esc" && "${s:i+1:1}" == "[" ]]; then
            (( i += 2 ))
            while (( i < n )); do
                ch="${s:i:1}"
                (( i++ ))
                if [[ "$ch" =~ [A-Za-z] ]]; then break; fi
            done
        else
            out+="$ch"
            (( i++ ))
        fi
    done
    printf '%s' "${#out}"
}

box_line() {
    local base_color="$1" content="$2" content_w=56 vlen pad
    vlen="$(visible_len "$content")"
    if (( vlen >= content_w )); then pad=0; else pad=$(( content_w - vlen )); fi
    printf '%b║%b %b%s%b%*s %b║%b\n' \
        "$BLUE" "$RESET" "$base_color" "$content" "$RESET" "$pad" "" "$BLUE" "$RESET"
}

box_center() {
    local base_color="$1" content="$2" content_w=56 vlen total_pad left_pad right_pad
    vlen="$(visible_len "$content")"
    if (( vlen >= content_w )); then
        left_pad=0; right_pad=0
    else
        total_pad=$(( content_w - vlen ))
        left_pad=$(( total_pad / 2 ))
        right_pad=$(( total_pad - left_pad ))
    fi
    printf '%b║%b %*s%b%s%b%*s %b║%b\n' \
        "$BLUE" "$RESET" "$left_pad" "" "$base_color" "$content" "$RESET" "$right_pad" "" "$BLUE" "$RESET"
}

panel_top() {
    printf '%b╔══════════════════════════════════════════════════════════╗%b\n' "$BLUE" "$RESET"
    box_line "$BOLD$CYAN" "$1"
    printf '%b╠══════════════════════════════════════════════════════════╣%b\n' "$BLUE" "$RESET"
}
panel_row()     { box_line "$WHITE" "$1"; }
panel_blank()   { box_line "$WHITE" ""; }
panel_bottom()  { printf '%b╚══════════════════════════════════════════════════════════╝%b\n' "$BLUE" "$RESET"; }
panel_section() { printf '\n'; panel_top "$1"; }

banner() {
    clear 2>/dev/null || true
    panel_top "FEBREZE SYSMAN"
    panel_blank
    box_center "$BOLD$CYAN" "███████╗██╗   ██╗███████╗███╗   ███╗ █████╗ ███╗   ██╗"
    box_center "$BOLD$CYAN" "██╔════╝╚██╗ ██╔╝██╔════╝████╗ ████║██╔══██╗████╗  ██║"
    box_center "$BOLD$CYAN" "███████╗ ╚████╔╝ ███████╗██╔████╔██║███████║██╔██╗ ██║"
    box_center "$BOLD$CYAN" "╚════██║  ╚██╔╝  ╚════██║██║╚██╔╝██║██╔══██║██║╚██╗██║"
    box_center "$BOLD$CYAN" "███████║   ██║   ███████║██║ ╚═╝ ██║██║  ██║██║ ╚████║"
    box_center "$BOLD$CYAN" "╚══════╝   ╚═╝   ╚══════╝╚═╝     ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝"
    panel_blank
    box_center "$BOLD$CYAN" "FEBREZE SYSMAN"
    box_center "$CYAN" "SYSTEMD PROCESS MANAGER"
    panel_blank
    box_center "$BOLD$GREEN" "Version ${VERSION}"
    panel_blank
    panel_bottom
}

ask() {
    local prompt="$1" var="$2" default_val="${3:-}" value=""
    if [[ -n "$default_val" ]]; then
        printf '%b%s [%s]: %b' "$BOLD$CYAN" "$prompt" "$default_val" "$RESET"
    else
        printf '%b%s: %b' "$BOLD$CYAN" "$prompt" "$RESET"
    fi
    IFS= read -r value || die "No input received. Run this in an interactive terminal."
    if [[ -z "$value" && -n "$default_val" ]]; then
        value="$default_val"
    fi
    printf -v "$var" '%s' "$value"
}

# Installer stage
if [[ "$(basename -- "${0:-}")" != "sysman" || "${SYSMAN_INSTALL_STAGE:-0}" == "1" ]]; then
    banner
    printf '\n'
    if [[ ! -d /run/systemd/system ]]; then
        die "systemd is not running. Febreze Sysman requires a systemd-based Linux host."
    fi
    need curl || die "curl is required by the installer."

    make_installer_copy() {
        local destination="$1"
        if [[ -n "$SELF" && -f "$SELF" && "$SELF" != /dev/fd/* && "$SELF" != /proc/*/fd/* ]]; then
            cp -- "$SELF" "$destination"
        else
            curl -fsSL --proto '=https' --tlsv1.2 -H "User-Agent: FebrezeSysman/${VERSION}" "$REPO_URL" -o "$destination"
        fi
    }

    if [[ $EUID -ne 0 ]]; then
        info "Installing Febreze Sysman requires administrator privileges."
        need sudo || die "Please install sudo or run this installer as root."
        tmp="$(mktemp)"
        make_installer_copy "$tmp"
        chmod 0644 "$tmp"
        sudo env SYSMAN_INSTALL_STAGE=1 bash "$tmp" "$@"
        rc=$?
        rm -f -- "$tmp"
        exit "$rc"
    fi

    info "Installing Febreze Sysman ${VERSION}..."
    tmp="$(mktemp)"
    make_installer_copy "$tmp"
    install -D -m 0755 "$tmp" "$INSTALL_PATH"
    rm -f -- "$tmp"
    ln -sfn "$INSTALL_PATH" "$BIN_PATH"
    mkdir -p "$APP_DIR"

    panel_section "INSTALLATION COMPLETE"
    panel_blank
    panel_row "Binary : ${BOLD}${WHITE}${BIN_PATH}${RESET}"
    panel_row "Library: ${BOLD}${WHITE}${INSTALL_PATH}${RESET}"
    panel_row "Apps   : ${BOLD}${WHITE}${APP_DIR}${RESET}"
    panel_blank
    panel_row "Run ${BOLD}${GREEN}sysman${RESET} to open the dashboard or ${BOLD}${CYAN}sysman help${RESET}."
    panel_blank
    panel_bottom
    exit 0
fi

# CLI mode requires root (escalates via sudo if needed)
if [[ $EUID -ne 0 ]]; then
    if need sudo; then
        exec sudo -E "$INSTALL_PATH" "$@"
    fi
    die "Run Febreze Sysman as root (or install sudo)."
fi

valid_name() { [[ "$1" =~ ^[a-zA-Z0-9][a-zA-Z0-9_.@-]{0,62}$ ]]; }
app_dir()    { printf '%s/%s' "$APP_DIR" "$1"; }
unit_name()  { printf 'sysman-%s.service' "$1"; }
unit_path()  { printf '%s/%s' "$UNIT_DIR" "$(unit_name "$1")"; }
has_app()    { [[ -d "$(app_dir "$1")" && -f "$(unit_path "$1")" ]]; }

load_meta() {
    local file
    file="$(app_dir "$1")/meta"
    [[ -f "$file" ]] || die "No Sysman metadata found for '$1'."
    # Metadata is generated by Sysman and root-owned.
    # shellcheck disable=SC1090
    source "$file"
}

daemon_reload() { systemctl daemon-reload; }

create_app() {
    local app command workdir mode user restart boot session dir runner unit meta tmux_bin start_now default_user

    panel_section "CREATE MANAGED PROCESS"
    panel_blank
    panel_row "Configure a background service or tmux console session"
    panel_row "supervised automatically by systemd."
    panel_blank
    panel_bottom
    printf '\n'

    ask "Process name" app
    valid_name "$app" || die "Invalid name. Use letters, numbers, ., _, @ or -."
    [[ ! -e "$(unit_path "$app")" && ! -e "$(app_dir "$app")" ]] || die "A Sysman service named '$app' already exists."

    ask "Working directory" workdir "$(pwd -P)"
    [[ -d "$workdir" ]] || die "Directory does not exist: $workdir"
    workdir="$(cd -- "$workdir" && pwd -P)"

    ask "Startup command (e.g. node index.js)" command
    [[ -n "$command" ]] || die "Startup command cannot be empty."

    panel_section "RUN MODE"
    panel_blank
    panel_row "${BOLD}${YELLOW}[1]${RESET} ${BOLD}${WHITE}Service${RESET}  ${DIM}-${RESET} Output goes to journalctl (recommended)"
    panel_row "${BOLD}${YELLOW}[2]${RESET} ${BOLD}${WHITE}Console${RESET}  ${DIM}-${RESET} tmux session you can attach/detach"
    panel_blank
    panel_bottom
    printf '\n'

    ask "Choose [1/2]" mode "1"
    case "$mode" in
        1) mode="service" ;;
        2)
            mode="console"
            need tmux || die "tmux is required for console mode. Install tmux and retry."
            ;;
        *) die "Choose 1 or 2." ;;
    esac

    default_user="${SUDO_USER:-root}"
    ask "Run as Linux user" user "$default_user"
    id "$user" >/dev/null 2>&1 || die "Linux user '$user' does not exist."

    ask "Restart automatically if it exits? [Y/n]" restart "Y"
    ask "Start automatically on boot? [Y/n]" boot "Y"

    session="sysman-$app"
    tmux_bin="$(command -v tmux 2>/dev/null || true)"
    dir="$(app_dir "$app")"
    mkdir -p "$dir"
    runner="$dir/runner.sh"
    meta="$dir/meta"
    unit="$(unit_path "$app")"

    {
        printf '#!/usr/bin/env bash\nset -Eeuo pipefail\n'
        printf 'WORKDIR=%q\n' "$workdir"
        printf 'COMMAND=%q\n' "$command"
        printf 'MODE=%q\n' "$mode"
        printf 'SESSION=%q\n' "$session"
        printf 'TMUX_BIN=%q\n' "$tmux_bin"
        cat <<'RUNNER'
cd -- "$WORKDIR"
if [[ "$MODE" == "service" ]]; then
    exec /bin/bash -lc "$COMMAND"
fi

# Dedicated tmux server socket (-L sysman) avoids socket mismatch across sudo/root.
"$TMUX_BIN" -L sysman kill-session -t "$SESSION" 2>/dev/null || true
"$TMUX_BIN" -L sysman new-session -d -s "$SESSION" -c "$WORKDIR" "/bin/bash -lc $(printf '%q' "$COMMAND")"

while "$TMUX_BIN" -L sysman has-session -t "$SESSION" 2>/dev/null; do
    sleep 1
done
RUNNER
    } > "$runner"
    chmod 0755 "$runner"

    {
        printf 'APP_NAME=%q\n' "$app"
        printf 'APP_USER=%q\n' "$user"
        printf 'APP_WORKDIR=%q\n' "$workdir"
        printf 'APP_COMMAND=%q\n' "$command"
        printf 'APP_MODE=%q\n' "$mode"
        printf 'APP_SESSION=%q\n' "$session"
    } > "$meta"
    chmod 0600 "$meta"

    # Keep WorkingDirectory and ExecStart unquoted so systemd parses paths cleanly.
    {
        printf '[Unit]\n'
        printf 'Description=Sysman managed process: %s\n' "$app"
        printf 'After=network-online.target\n'
        printf 'Wants=network-online.target\n\n'
        printf '[Service]\n'
        printf 'Type=simple\n'
        printf 'User=%s\n' "$user"
        printf 'WorkingDirectory=%s\n' "$workdir"
        printf 'ExecStart=%s\n' "$runner"
        printf 'MemoryAccounting=yes\n'
        printf 'CPUAccounting=yes\n'
        if [[ "$mode" == "console" ]]; then
            printf 'ExecStop=-%s -L sysman send-keys -t %s C-c\n' "$tmux_bin" "$session"
            printf 'ExecStop=-/bin/sleep 2\n'
            printf 'ExecStopPost=-%s -L sysman kill-session -t %s\n' "$tmux_bin" "$session"
        fi
        if [[ "$restart" =~ ^[Yy]$ ]]; then
            printf 'Restart=always\n'
            printf 'RestartSec=5\n'
        else
            printf 'Restart=no\n'
        fi
        printf 'KillMode=control-group\n'
        printf 'TimeoutStopSec=30\n\n'
        printf '[Install]\n'
        printf 'WantedBy=multi-user.target\n'
    } > "$unit"
    chmod 0644 "$unit"

    daemon_reload
    if [[ "$boot" =~ ^[Yy]$ ]]; then
        systemctl enable "$(unit_name "$app")" >/dev/null
    fi

    ask "Start '$app' now? [Y/n]" start_now "Y"
    if [[ ! "$start_now" =~ ^[Nn]$ ]]; then
        systemctl start "$(unit_name "$app")"
        ok "Started ${BOLD}${app}${RESET}."
    fi

    ok "Created ${BOLD}$(unit_name "$app")${RESET} (${mode} mode)."
    if [[ "$mode" == "console" ]]; then
        info "Attach with: sysman console ${app} (Detach: Ctrl+B, then D)"
    else
        info "View live logs with: sysman logs ${app} -f"
    fi
}

list_apps() {
    local meta app state row_fmt
    printf '\n'
    line
    printf '%b%-20s %-12s %-10s %-16s%b\n' "$BOLD$CYAN" "NAME" "STATUS" "MODE" "USER" "$RESET"
    line
    shopt -s nullglob
    for meta in "$APP_DIR"/*/meta; do
        app="$(basename "$(dirname "$meta")")"
        load_meta "$app"
        state="$(systemctl is-active "$(unit_name "$app")" 2>/dev/null || true)"
        case "$state" in
            active)   state="${BOLD}${GREEN}RUNNING${RESET}"; row_fmt='%-20s %-21b %-10s %-16s\n' ;;
            inactive) state="${DIM}STOPPED${RESET}";        row_fmt='%-20s %-19b %-10s %-16s\n' ;;
            failed)   state="${BOLD}${RED}FAILED${RESET}";    row_fmt='%-20s %-21b %-10s %-16s\n' ;;
            *)        state="${YELLOW}${state:-UNKNOWN}${RESET}"; row_fmt='%-20s %-21b %-10s %-16s\n' ;;
        esac
        # shellcheck disable=SC2059
        printf "$row_fmt" "$app" "$state" "$APP_MODE" "$APP_USER"
    done
    shopt -u nullglob
    line
}

need_app() {
    valid_name "${1:-}" || die "Provide a valid process name."
    has_app "$1" || die "Unknown Sysman process: $1"
}

start_app()   { need_app "${1:-}"; systemctl start "$(unit_name "$1")"; ok "Started $1."; }
stop_app()    { need_app "${1:-}"; systemctl stop "$(unit_name "$1")"; ok "Stopped $1."; }
restart_app() { need_app "${1:-}"; systemctl restart "$(unit_name "$1")"; ok "Restarted $1."; }
status_app()  { need_app "${1:-}"; printf '\n'; systemctl status --no-pager "$(unit_name "$1")" || true; }

logs_app() {
    need_app "${1:-}"
    local follow="${2:-}"
    load_meta "$1"
    if [[ "$APP_MODE" == "console" ]]; then
        if [[ "$follow" == "-f" || "$follow" == "--follow" ]]; then
            info "Console mode uses tmux. Attaching instead (detach with Ctrl+B, then D)..."
            console_app "$1"
        fi
        runuser -u "$APP_USER" -- tmux -L sysman capture-pane -p -S - -t "$APP_SESSION" 2>/dev/null || warn "No active console history."
    else
        if [[ "$follow" == "-f" || "$follow" == "--follow" ]]; then
            journalctl -u "$(unit_name "$1")" -n 50 -f
        else
            journalctl -u "$(unit_name "$1")" -n 100 --no-pager
        fi
    fi
}

console_app() {
    need_app "${1:-}"
    load_meta "$1"
    [[ "$APP_MODE" == "console" ]] || die "'$1' is service mode. Use 'sysman logs $1' instead."
    systemctl is-active --quiet "$(unit_name "$1")" || die "'$1' is not running. Start it first."
    need tmux || die "tmux is not installed."
    exec runuser -u "$APP_USER" -- tmux -L sysman attach-session -t "$APP_SESSION"
}

remove_app() {
    need_app "${1:-}"
    local app="$1" unit confirm
    unit="$(unit_name "$app")"
    ask "Remove '$app' and its systemd unit? (Keeps app files) [y/N]" confirm "N"
    [[ "$confirm" =~ ^[Yy]$ ]] || { info "Cancelled."; return; }
    systemctl disable --now "$unit" 2>/dev/null || true
    rm -f -- "$(unit_path "$app")"
    rm -rf -- "$(app_dir "$app")"
    daemon_reload
    ok "Removed Sysman configuration for $app. Application files were kept."
}

monitor_apps() {
    local meta app unit state mem cpu
    printf '\n'
    line
    printf '%b%-20s %-12s %-12s %-12s%b\n' "$BOLD$CYAN" "NAME" "STATE" "MEMORY" "CPU TIME" "$RESET"
    line
    shopt -s nullglob
    for meta in "$APP_DIR"/*/meta; do
        app="$(basename "$(dirname "$meta")")"
        unit="$(unit_name "$app")"
        state="$(systemctl is-active "$unit" 2>/dev/null || true)"
        mem="$(systemctl show "$unit" -p MemoryCurrent --value 2>/dev/null || true)"
        cpu="$(systemctl show "$unit" -p CPUUsageNSec --value 2>/dev/null || true)"
        [[ "$mem" =~ ^[0-9]+$ ]] && mem="$((mem / 1024 / 1024)) MiB" || mem="-"
        [[ "$cpu" =~ ^[0-9]+$ ]] && cpu="$((cpu / 1000000000))s" || cpu="-"
        printf '%-20s %-12s %-12s %-12s\n' "$app" "${state:-unknown}" "$mem" "$cpu"
    done
    shopt -u nullglob
    line
}

show_help() {
    panel_section "FEBREZE SYSMAN v${VERSION} - COMMANDS"
    panel_blank
    panel_row "${BOLD}${GREEN}sysman${RESET}               ${DIM}Open interactive dashboard${RESET}"
    panel_row "${BOLD}${YELLOW}sysman create${RESET}        ${DIM}Create a managed process${RESET}"
    panel_row "${BOLD}${YELLOW}sysman list${RESET}          ${DIM}List managed processes${RESET}"
    panel_row "${BOLD}${YELLOW}sysman start NAME${RESET}    ${DIM}Start a process${RESET}"
    panel_row "${BOLD}${YELLOW}sysman stop NAME${RESET}     ${DIM}Stop a process${RESET}"
    panel_row "${BOLD}${YELLOW}sysman restart NAME${RESET}  ${DIM}Restart a process${RESET}"
    panel_row "${BOLD}${YELLOW}sysman status NAME${RESET}   ${DIM}Show systemd status${RESET}"
    panel_row "${BOLD}${YELLOW}sysman logs NAME [-f]${RESET}${DIM} Show logs (-f to follow live)${RESET}"
    panel_row "${BOLD}${YELLOW}sysman console NAME${RESET}  ${DIM}Attach to tmux console mode${RESET}"
    panel_row "${BOLD}${YELLOW}sysman monitor${RESET}       ${DIM}Show RAM and CPU usage${RESET}"
    panel_row "${BOLD}${YELLOW}sysman remove NAME${RESET}   ${DIM}Remove Sysman config (keeps files)${RESET}"
    panel_blank
    panel_bottom
}

dashboard() {
    local choice app
    while true; do
        banner
        list_apps
        panel_section "CONTROLS"
        panel_blank
        panel_row "${BOLD}${GREEN}[1]${RESET} Create process      ${BOLD}${CYAN}[2]${RESET} Start process"
        panel_row "${BOLD}${YELLOW}[3]${RESET} Stop process        ${BOLD}${CYAN}[4]${RESET} Restart process"
        panel_row "${BOLD}${CYAN}[5]${RESET} Attach console      ${BOLD}${CYAN}[6]${RESET} View logs"
        panel_row "${BOLD}${CYAN}[7]${RESET} Resource monitor    ${BOLD}${CYAN}[8]${RESET} Service status"
        panel_row "${BOLD}${RED}[9]${RESET} Remove process      ${BOLD}${YELLOW}[0]${RESET} Exit"
        panel_blank
        panel_bottom
        printf '\n'
        ask "Select an option" choice
        case "$choice" in
            1) create_app; pause ;;
            2|3|4|5|6|8|9)
                ask "Process name" app
                case "$choice" in
                    2) start_app "$app" ;;
                    3) stop_app "$app" ;;
                    4) restart_app "$app" ;;
                    5) console_app "$app" ;;
                    6) logs_app "$app" ;;
                    8) status_app "$app" ;;
                    9) remove_app "$app" ;;
                esac
                [[ "$choice" == 5 ]] || pause
                ;;
            7) monitor_apps; pause ;;
            0) info "Goodbye."; exit 0 ;;
            *) warn "Invalid option."; sleep 1 ;;
        esac
    done
}

mkdir -p "$APP_DIR"
case "${1:-}" in
    create)          create_app ;;
    list|ls)         list_apps ;;
    start)           start_app "${2:-}" ;;
    stop)            stop_app "${2:-}" ;;
    restart)         restart_app "${2:-}" ;;
    status)          status_app "${2:-}" ;;
    logs)            logs_app "${2:-}" "${3:-}" ;;
    console|attach)  console_app "${2:-}" ;;
    monitor)         monitor_apps ;;
    remove|delete)   remove_app "${2:-}" ;;
    help|-h|--help)  show_help ;;
    "")              dashboard ;;
    *)               die "Unknown command '$1'. Run 'sysman help'." ;;
esac
