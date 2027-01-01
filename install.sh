#!/usr/bin/env bash
#
# install.sh — Nisfere installer
#
# Asks which desktop to install: the shell on Hyprland, on Nisfere's own
# window manager (nisfere-wm, on river), or both, to pick at the login.
#
# Installs: the desktop picked, qtengine, GTK settings (from
# dots/), the daemon + Quickshell shell + templates/color-schemes
# (~/.config/nisfere), all required packages (via yay), fonts,
# systemd --user socket-activated service for the daemon, XDG user
# dirs, and a first-run default theme apply.
#
# Run from the root of the nisfere repo (the folder containing
# daemon/, dots/, shell/, templates/, color-schemes/, templates.json).
#
# Usage:
#   ./install.sh            normal (fresh) run — packages, dotfiles,
#                            prompts, the works.
#   ./install.sh --dry-run  print every command that WOULD run, touch
#                           nothing — safe to run on your real machine
#                           just to sanity-check paths/package list.
#   ./install.sh --update   for machines that already have nisfere
#                           installed — re-syncs daemon/shell/
#                           templates/color-schemes from this checkout,
#                           refreshes the Papirus icon copy and
#                           restarts the daemon + Quickshell to pick
#                           up the change, but skips EVERYTHING that's
#                           one-time setup (packages, dotfiles, XDG
#                           dirs, sudoers/docker/SDDM prompts, the
#                           default-theme apply). Combine with
#                           --dry-run to preview an update too.
#   ./install.sh --desktop=hyprland|nisfere|both
#                           answers the question of which desktop. With
#                           --update it adds that desktop to an install
#                           that has the other. Nothing is ever removed.
#
# nisfere-wm is downloaded from its own repo, at $NISFERE_WM_VERSION. A
# checkout of it is built instead when there is one: a folder nisfere-wm next
# to this one or in $HOME, or wherever $NISFERE_WM_DIR says.
#
# For active development against a git checkout, use dev-mode.sh
# instead (switches ~/.config/nisfere between this install and a
# symlinked, live-editable copy of your repo) — run install.sh once
# to get everything else (packages, systemd units, dotfiles) in place.

set -euo pipefail

DRY_RUN=0
UPDATE_MODE=0
DESKTOP="" # hyprland, nisfere or both; empty until it is known
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        --update) UPDATE_MODE=1 ;;
        --desktop=hyprland | --desktop=nisfere | --desktop=both) DESKTOP="${arg#*=}" ;;
        *)
            echo "Unknown option: $arg" >&2
            echo "Usage: $0 [--dry-run] [--update] [--desktop=hyprland|nisfere|both]" >&2
            exit 1
            ;;
    esac
done

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NISFERE_DIR="$HOME/.config/nisfere"

MAX_BACKUPS=3
LOG_FILE="/tmp/nisfere-install-$(date +%Y%m%d-%H%M%S).log"
: > "$LOG_FILE" 2>/dev/null || LOG_FILE="$(mktemp)"

STEP_NUM=0

log()  { echo -e "\033[1;34m[nisfere]\033[0m $*"; }
warn() { echo -e "\033[1;33m[nisfere]\033[0m $*"; }
err()  { echo -e "\033[1;31m[nisfere]\033[0m $*" >&2; }

# Numbered section header for the big, user-visible phases of the install.
# Purely cosmetic/orientation — doesn't gate any logic.
step() {
    STEP_NUM=$((STEP_NUM + 1))
    echo
    echo -e "\033[1;35m▸ $STEP_NUM.\033[0m \033[1m$*\033[0m"
    # Refresh sudo's cached credentials right here, in the foreground.
    # Cheap/instant if already valid; if it somehow lapsed, this prompts
    # visibly and normally instead of a later background step silently
    # failing (or worse) because sudo couldn't ask for a password it needed.
    [[ $DRY_RUN -eq 0 ]] && sudo -v
    return 0
}

print_logo() {
    [[ -t 1 ]] || return 0
    echo -e "\033[1;35m"
    cat <<'EOF'
 _  _ ___ ___ ___ ___ ___ ___ 
| \| |_ _/ __| __| __| _ \ __|
| .` || |\__ \ _|| _||   / _| 
|_|\_|___|___/_| |___|_|_\___|
EOF
    echo -e "\033[0m\033[2m  Desktop shell — installer\033[0m"
    echo
}

run() {
    if [[ $DRY_RUN -eq 1 ]]; then
        echo -e "\033[2m[dry-run]\033[0m $*"
    else
        "$@"
    fi
}

# Runs a noisy/slow command in the background, hides its output behind a
# spinner, and only ever shows that output if the command actually fails
# (tail of $LOG_FILE, plus the full path so it can be inspected after).
# Used for things like `yay -S`, `makepkg`, `git clone` — commands whose
# normal output is hundreds of lines that don't help the user follow along,
# but whose failure output is exactly what they need to debug.
# Runs a noisy/slow command in the background, hides its output behind a
# spinner, and only ever shows that output if the command actually fails
# (tail of $LOG_FILE, plus the full path so it can be inspected after).
# Used for things like `yay -S`, `makepkg`, `git clone` — commands whose
# normal output is hundreds of lines that don't help the user follow along,
# but whose failure output is exactly what they need to debug.
#
# IMPORTANT: stdin is closed (</dev/null) for the backgrounded command. If
# it ever needs interactive confirmation we haven't accounted for, it gets
# EOF and fails fast/visibly instead of hanging forever on a prompt that's
# buried in the log file where nobody can see or answer it.
spin() {
    local pid="$1" msg="$2"
    local frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
    local i=0 elapsed=0
    if [[ ! -t 1 ]]; then
        # Not an interactive terminal (piped/logged) — skip the animation
        # but still print something, so logs aren't silent while waiting.
        echo "... $msg"
        local status
        if wait "$pid"; then status=0; else status=$?; fi
        if [[ $status -eq 0 ]]; then
            echo "done: $msg"
        else
            echo "FAILED: $msg"
        fi
        return $status
    fi
    tput civis 2>/dev/null || true
    local start_s=$SECONDS hint_shown=0 cols
    cols=$(tput cols 2>/dev/null || echo 80)
    while kill -0 "$pid" 2>/dev/null; do
        local elapsed=$((SECONDS - start_s))
        if (( elapsed >= 20 && hint_shown == 0 )); then
            hint_shown=1
            # Print this once as a normal scrolling line — NOT part of the
            # repeatedly-overwritten spinner line, so a long path can never
            # cause the wrap-induced duplicate-line bug below.
            printf "\r\033[2K\033[2m  (still going — tail -f %s to watch)\033[0m\n" "$LOG_FILE"
        fi
        local line="${frames:$i:1} $msg"
        (( elapsed >= 20 )) && line="$line (${elapsed}s)"
        # Truncate to terminal width. Without this, a line longer than the
        # terminal wraps onto a second row; \r then returns to the start of
        # that WRAPPED row (not the true start of the printed line), so
        # each redraw appends a new line instead of overwriting — exactly
        # the runaway-scrolling bug seen with a long $LOG_FILE path baked
        # into every frame.
        if (( ${#line} >= cols )); then
            line="${line:0:$((cols > 1 ? cols - 1 : 1))}"
        fi
        printf "\r\033[2K%s" "$line"
        i=$(( (i + 1) % ${#frames} ))
        sleep 0.15
    done
    # `wait "$pid"` as a bare statement can trip `set -e` and kill the
    # whole script silently if the job's exit status handling is ever
    # unusual (e.g. sudo re-forking under a new session because it needed
    # a password). Wrapping it as an `if` condition exempts it from that.
    local status
    if wait "$pid"; then status=0; else status=$?; fi
    tput cnorm 2>/dev/null || true
    if [[ $status -eq 0 ]]; then
        printf "\r\033[2K\033[1;32m✓\033[0m %s\n" "$msg"
    else
        printf "\r\033[2K\033[1;31m✗\033[0m %s\n" "$msg"
    fi
    return $status
}

CURRENT_BG_PID=""
# On Ctrl+C, kill whatever's currently running quietly in the background
# instead of leaving an orphaned build/pacman process behind.
trap '[[ -n "$CURRENT_BG_PID" ]] && kill -TERM "$CURRENT_BG_PID" 2>/dev/null; echo; err "Interrupted."; exit 130' INT

run_quiet() {
    local msg="$1"; shift
    if [[ $DRY_RUN -eq 1 ]]; then
        echo -e "\033[2m[dry-run]\033[0m $*"
        return 0
    fi
    {
        echo "=== $(date '+%H:%M:%S') — $msg ==="
        echo "+ $*"
    } >> "$LOG_FILE"
    "$@" </dev/null >> "$LOG_FILE" 2>&1 &
    local pid=$! status=0
    CURRENT_BG_PID="$pid"
    # `||` keeps `set -e` from ending the script here, before the log tail
    # below has been shown.
    spin "$pid" "$msg" || status=$?
    CURRENT_BG_PID=""
    if [[ $status -ne 0 ]]; then
        err "$msg — failed. Last 30 lines of log:"
        echo -e "\033[2m$(tail -n 30 "$LOG_FILE")\033[0m" >&2
        err "Full log: $LOG_FILE"
    fi
    return $status
}

prune_backups() {
    local dst="$1"
    local dir base
    dir="$(dirname "$dst")"
    base="$(basename "$dst")"

    local backups=()
    while IFS= read -r -d '' f; do
        backups+=("$f")
    done < <(find "$dir" -maxdepth 1 -name "${base}.bak-*" -print0 2>/dev/null | sort -z -r)

    if (( ${#backups[@]} > MAX_BACKUPS )); then
        local old
        for old in "${backups[@]:$MAX_BACKUPS}"; do
            run rm -rf "$old"
        done
    fi
}

copy_backed_up() {
    local src="$1"
    local dst="$2"

    if [[ -e "$dst" || -L "$dst" ]]; then
        warn "Existing $dst found — backing up to ${dst}.bak-$(date +%s)"
        run mv "$dst" "${dst}.bak-$(date +%s)"
        prune_backups "$dst"
    fi
    run mkdir -p "$(dirname "$dst")"
    run cp -r "$src" "$dst"
}

install_dotdir() {
    local name="$1"
    copy_backed_up "$REPO_DIR/dots/$name" "$HOME/.config/$name"
}

if [[ $EUID -eq 0 ]]; then
    err "Don't run this as root — it installs into your own \$HOME. Run as your normal user (it'll ask for sudo/yay password when needed)."
    exit 1
fi

print_logo

if [[ $DRY_RUN -eq 1 ]]; then
    warn "DRY RUN — no packages will be installed, no files written, nothing enabled. Just printing what would happen."
fi
if [[ $UPDATE_MODE -eq 1 ]]; then
    log "UPDATE MODE — skipping packages/dotfiles/prompts, only re-syncing daemon/shell/templates/color-schemes/icons and restarting the daemon + Quickshell."
    if [[ ! -d "$NISFERE_DIR" ]]; then
        err "--update given, but $NISFERE_DIR doesn't exist yet — run a normal (non --update) install first."
        exit 1
    fi
fi

# ── Which desktop ────────────────────────────────────────────────────────────

# The nisfere-wm that goes with this version of the shell: a tag, so that work
# in progress there doesn't reach new installs. Raise it with each release.
NISFERE_WM_VERSION="v0.5.0"
NISFERE_WM_REPO="https://github.com/Nisfeight8/nisfere-wm.git"

# Where nisfere-wm's checkout is. Fails when there is none.
find_nisfere_wm() {
    local dir
    for dir in "${NISFERE_WM_DIR:-}" "$REPO_DIR/../nisfere-wm" "$HOME/nisfere-wm"; do
        if [[ -n "$dir" && -f "$dir/packaging/PKGBUILD" ]]; then
            (cd "$dir" && pwd)
            return 0
        fi
    done
    return 1
}

choose_desktop() {
    # No one to ask.
    if [[ ! -t 0 ]]; then
        DESKTOP=hyprland
        warn "Can't ask which desktop without a terminal: installing on Hyprland. --desktop= picks another."
        return 0
    fi

    echo
    echo "Which desktop do you want Nisfere on?"
    echo "  1) Hyprland"
    echo "  2) Nisfere's own window manager (nisfere-wm, on river; new, still being tried)"
    echo "  3) Both, and you pick at the login"
    local answer
    while [[ -z "$DESKTOP" ]]; do
        read -r -p "$(echo -e '\033[1;33m[nisfere]\033[0m')  1, 2 or 3 [1] " answer
        case "$answer" in
            1 | "") DESKTOP=hyprland ;;
            2) DESKTOP=nisfere ;;
            3) DESKTOP=both ;;
        esac
    done
}

on_hyprland() { [[ "$DESKTOP" == hyprland || "$DESKTOP" == both ]]; }
on_nisfere() { [[ "$DESKTOP" == nisfere || "$DESKTOP" == both ]]; }

# What starts the desktops installed, for a text console.
start_commands() {
    case "$DESKTOP" in
        nisfere) echo "nisfere-wm-session" ;;
        both) echo "start-hyprland or nisfere-wm-session" ;;
        *) echo "start-hyprland" ;;
    esac
}

if [[ -n "${NISFERE_WM_DIR:-}" && ! -f "$NISFERE_WM_DIR/packaging/PKGBUILD" ]]; then
    err "NISFERE_WM_DIR is $NISFERE_WM_DIR, but nisfere-wm isn't there."
    exit 1
fi
[[ $UPDATE_MODE -eq 0 && -z "$DESKTOP" ]] && choose_desktop

HYPRLAND_PACKAGES=(
    hyprland
    xdg-desktop-portal-hyprland
    hyprshutdown
)

# What nisfere-wm's own package needs, so that pacman finds it all there.
NISFERE_WM_PACKAGES=(
    river
    libxkbcommon
    xorg-xwayland
    xdg-desktop-portal-wlr
    grim
)

# Built quietly and installed in the foreground, as qmltermwidget below.
install_nisfere_wm() {
    step "Building nisfere-wm, Nisfere's own window manager"
    local src
    if src="$(find_nisfere_wm)"; then
        log "Using your checkout, as it is now: $src"
    else
        src="$HOME/.cache/nisfere/nisfere-wm"
        run rm -rf "$src"
        run mkdir -p "${src%/*}"
        run_quiet "Downloading nisfere-wm $NISFERE_WM_VERSION" git clone --depth 1 --branch "$NISFERE_WM_VERSION" "$NISFERE_WM_REPO" "$src"
    fi
    run_quiet "Compiling nisfere-wm" bash -c 'cd "$1" && makepkg -f --noconfirm' _ "$src/packaging"
    log "Installing nisfere-wm (uses sudo — visible here, not hidden)..."
    run bash -c 'cd "$1" && sudo pacman -U --noconfirm $(makepkg --packagelist)' _ "$src/packaging"
    # What was downloaded has done its work, and the build is large.
    [[ "$src" != "$HOME/.cache/nisfere/nisfere-wm" ]] || run rm -rf "$src"
}

if [[ $DRY_RUN -eq 0 ]]; then
    log "Full build/install logs are being written to $LOG_FILE (only shown here if a step fails)."
    log "Requesting sudo access up front, so it doesn't interrupt a step later..."
    sudo -v
    # Keep the sudo timestamp alive for the whole script so none of the
    # quiet/spinner steps below end up silently blocked on a password
    # prompt that's buried in $LOG_FILE instead of on screen.
    ( while true; do sudo -n true 2>/dev/null; sleep 60; kill -0 "$$" 2>/dev/null || exit; done ) &
    SUDO_KEEPALIVE_PID=$!
    trap '[[ -n "${SUDO_KEEPALIVE_PID:-}" ]] && kill "$SUDO_KEEPALIVE_PID" 2>/dev/null' EXIT
fi

if [[ $UPDATE_MODE -eq 0 ]]; then

if ! command -v yay >/dev/null 2>&1; then
    step "Installing yay (AUR helper)"
    log "Installing git + base-devel (build prerequisites)..."
    run sudo pacman -S --needed --noconfirm git base-devel go
    tmp_yay="$(mktemp -d)"
    run_quiet "Cloning yay from the AUR" git clone https://aur.archlinux.org/yay.git "$tmp_yay/yay"
    # Same build/install split as qmltermwidget below: compile quietly in
    # the background (no privilege needed), install in the foreground
    # (needs sudo — must NOT be hidden behind closed stdin).
    run_quiet "Compiling yay" bash -c "cd '$tmp_yay/yay' && makepkg -s --noconfirm"
    log "Installing yay (uses sudo — visible here, not hidden)..."
    run bash -c "cd '$tmp_yay/yay' && sudo pacman -U --noconfirm \$(makepkg --packagelist)"
    rm -rf "$tmp_yay"
else
    log "yay already installed, skipping"
fi

PACKAGES=(
    xdg-desktop-portal
    xdg-desktop-portal-gtk
    xdg-user-dirs
    bluez
    bluez-utils
    networkmanager
    wl-clipboard
    libnotify
    trash-cli
    quickshell
    qt6-5compat
    awww
    mpv
    mpvpaper
    ffmpeg
    adw-gtk-theme
    papirus-icon-theme
    papirus-folders
    breeze
    qtengine
    bibata-cursor-theme
    ttf-noto-nerd
    noto-fonts
    noto-fonts-emoji
    unicode-emoji
    noto-fonts-cjk
    # The styles' fonts (see shell/services/Styles.qml).
    inter-font
    ttf-roboto
    ttf-ibm-plex
    ttf-fira-sans
    ttf-ubuntu-font-family
    ttf-jetbrains-mono-nerd
    pipewire
    pipewire-pulse
    pipewire-alsa
    pipewire-jack
    wireplumber
    nwg-look
    thunar
    thunar-volman
    thunar-archive-plugin
    xarchiver
    xfconf
    gvfs
    gvfs-mtp
    gvfs-gphoto2
    udisks2
    tumbler
    ffmpegthumbnailer
    zip
    unzip
    7zip
    unrar
    firefox
    alacritty
    bpytop
    zsh
    fastfetch
    cava
    power-profiles-daemon
    brightnessctl
    cliphist
    hyprpicker
    wlsunset
    gpu-screen-recorder
    grim
    slurp
    jq
    pacman-contrib
    python-jinja
    python-psutil
    python-pillow
    python-numpy
)

on_hyprland && PACKAGES+=("${HYPRLAND_PACKAGES[@]}")
if on_nisfere; then
    PACKAGES+=("${NISFERE_WM_PACKAGES[@]}")
    # To build it. rustup gives it too, and the two don't go together.
    pacman -T rust >/dev/null || PACKAGES+=(rust)
fi

step "Installing ${#PACKAGES[@]} packages via yay (this can take a few minutes on a fresh system)"
# Before all the others. Many of them need some "jack", and yay would first
# install pacman's own choice for it (jack2) with what the AUR packages need:
# then this one can't be installed any more. --ask 4 lets it take the place of
# a jack2 that is there, which --noconfirm alone refuses.
if ! pacman -Q pipewire-jack >/dev/null 2>&1; then
    if pacman -Q jack2 >/dev/null 2>&1; then
        warn "pipewire-jack takes the place of jack2: the two can't be installed together."
    fi
    run sudo pacman -S --needed --noconfirm --ask 4 pipewire-jack
fi
run_quiet "Installing packages (pacman + AUR)" yay -S --needed --noconfirm "${PACKAGES[@]}"

log "Enabling NetworkManager.service (system-level, not --user)..."
run sudo systemctl enable --now NetworkManager.service

log "Enabling bluetooth.service (system-level, not --user)..."
run sudo systemctl enable --now bluetooth.service || warn "Could not enable bluetooth.service — probably no Bluetooth hardware on this machine, safe to ignore."

# ── 2a. qmltermwidget — OUR patched fork, not upstream/AUR ───────────────────
# Fixed a genuine bug in TerminalDisplay::setColorScheme upstream: it
# gated every lookup on a once-ever-cached availableColorSchemes()
# list, so a color-scheme file created AFTER the process started (e.g.
# a live theme change) was silently ignored, falling back to the
# default scheme, until a full restart forced a fresh scan. The fix
# calls findColorScheme(name) directly (which already does a correct,
# uncached, fresh per-name lookup) instead of gating on that cached
# list. provides/conflicts=qmltermwidget in our PKGBUILD means pacman
# treats this as a drop-in replacement for the real package — nothing
# else needs to reference "qmltermwidget" by name anywhere else in
# this script; it was deliberately REMOVED from the PACKAGES array
# above, since it's no longer coming from yay/AUR at all.
step "Building patched qmltermwidget (fixes live terminal theming — see comment above)"
# Deliberately split build from install here: `makepkg -si` bundles the
# (noisy, no-privilege) compile step with a (privileged) `sudo pacman -U`
# at the end. Backgrounding the whole thing behind a closed stdin (safe
# for the compile part) meant that final internal sudo call — if it ever
# needed to re-check/re-prompt for credentials — had nowhere to read from
# and failed instantly ("sudo: timed out reading password"). The plain
# `sudo systemctl enable`/`chown`/`chsh` calls elsewhere in this script
# never had this problem, because they run in the foreground with a real
# stdin — so the fix is to do the same here: build quietly in the
# background, then install in the foreground where sudo behaves normally.
QMLTERMWIDGET_PKG_DIR="$REPO_DIR/packaging/qmltermwidget-nisfere"
run_quiet "Compiling qmltermwidget-nisfere" bash -c "cd '$QMLTERMWIDGET_PKG_DIR' && makepkg -sf --noconfirm"
log "Installing qmltermwidget-nisfere (uses sudo — this step is NOT hidden, so a password prompt would show up here normally if one's ever needed)..."
run bash -c "cd '$QMLTERMWIDGET_PKG_DIR' && sudo pacman -U --noconfirm \$(makepkg --packagelist)"

# ── 2b. QMLTermWidget color-schemes dir ownership ────────────────────────────
QMLTERMWIDGET_SCHEMES_DIR="/usr/lib/qt6/qml/QMLTermWidget/color-schemes"
if [[ -d "$QMLTERMWIDGET_SCHEMES_DIR" ]]; then
    log "Handing ownership of $QMLTERMWIDGET_SCHEMES_DIR to $USER (for live terminal theming)..."
    run sudo chown -R "$USER":"$USER" "$QMLTERMWIDGET_SCHEMES_DIR"
else
    warn "$QMLTERMWIDGET_SCHEMES_DIR not found — qmltermwidget may have installed elsewhere on this system. Terminal theming won't work until you locate the real color-schemes dir and chown it yourself (see comment above this step in install.sh)."
fi

log "Setting up XDG user directories..."
run xdg-user-dirs-update

run mkdir -p "$HOME/.config"

on_nisfere && install_nisfere_wm

step "Installing dotfiles (fontconfig, qtengine, gtk, bpytop, alacritty, fastfetch, and hypr for Hyprland)"
on_hyprland && install_dotdir "hypr"
install_dotdir "fontconfig"
install_dotdir "qtengine"
install_dotdir "gtk-3.0"
install_dotdir "gtk-4.0"
install_dotdir "bpytop"
install_dotdir "alacritty"
install_dotdir "fastfetch"

install_zsh() {
    step "Configuring Zsh (dotfiles, plugins, default shell)"
    copy_backed_up "$REPO_DIR/dots/zsh/.zshrc" "$HOME/.zshrc"
    copy_backed_up "$REPO_DIR/dots/zsh/.profile" "$HOME/.profile"

    local zsh_dir="$NISFERE_DIR/zsh"
    local plugins_dir="$zsh_dir/plugins"
    run mkdir -p "$plugins_dir"

    local plugin
    for plugin in zsh-syntax-highlighting zsh-autosuggestions zsh-history-substring-search; do
        if [[ ! -d "$plugins_dir/$plugin" ]]; then
            run_quiet "Cloning $plugin" git clone "https://github.com/zsh-users/$plugin.git" "$plugins_dir/$plugin"
        fi
    done

    local history_file="$HOME/.zsh_history"
    if [[ ! -f "$history_file" ]]; then
        run touch "$history_file"
        run chmod 600 "$history_file"
    fi

    run sudo chsh -s /bin/zsh "$USER"
    log "Zsh configured (default shell — takes effect on your next login)."
}
install_zsh

elif [[ -n "$DESKTOP" ]]; then

# --update --desktop=...: the desktop that isn't there yet.
if on_hyprland; then
    step "Adding Hyprland"
    run_quiet "Installing Hyprland" yay -S --needed --noconfirm "${HYPRLAND_PACKAGES[@]}"
    # One that is there stays as it is, as in every update.
    if [[ -f "$HOME/.config/hypr/hyprland.lua" ]]; then
        log "Your ~/.config/hypr stays as it is."
    else
        # The daemon may have written the colors there already: they stay.
        run mkdir -p "$HOME/.config/hypr"
        run cp -r --update=none "$REPO_DIR/dots/hypr/." "$HOME/.config/hypr/"
    fi
fi
if on_nisfere; then
    step "Adding what nisfere-wm needs"
    pacman -T rust >/dev/null || NISFERE_WM_PACKAGES+=(rust)
    run_quiet "Installing river and the rest" yay -S --needed --noconfirm "${NISFERE_WM_PACKAGES[@]}"
    install_nisfere_wm
fi

elif wm_installed="$(pacman -Q nisfere-wm 2>/dev/null)"; then
    if [[ "$wm_installed" == "nisfere-wm ${NISFERE_WM_VERSION#v}-"* ]]; then
        log "nisfere-wm itself stays as it is: --update --desktop=nisfere builds it again."
    else
        warn "This shell goes with nisfere-wm ${NISFERE_WM_VERSION#v}, and you have ${wm_installed#* }. Update that too, before you log in to it again: $0 --update --desktop=nisfere"
    fi
fi # end one-time setup (UPDATE_MODE -eq 0)

# The folder is replaced, but the color schemes the user has added stay.
# It was called "themes" in older versions.
sync_color_schemes() {
    local dst="$NISFERE_DIR/color-schemes"
    local old_name="$NISFERE_DIR/themes"
    local own file
    own="$(mktemp -d)"

    for file in "$old_name"/*.json "$dst"/*.json; do
        [[ -f "$file" && ! -e "$REPO_DIR/color-schemes/${file##*/}" ]] || continue
        cp "$file" "$own/"
        log "Keeping your color scheme ${file##*/}"
    done

    copy_backed_up "$REPO_DIR/color-schemes" "$dst"
    for file in "$own"/*.json; do
        [[ -f "$file" ]] || continue
        run cp "$file" "$dst/"
    done
    rm -rf "$own"

    if [[ -e "$old_name" || -L "$old_name" ]]; then
        run mv "$old_name" "$old_name.bak-$(date +%s)"
        prune_backups "$old_name"
    fi
}

step "Syncing daemon + shell + templates/color-schemes -> $NISFERE_DIR"
run mkdir -p "$NISFERE_DIR"
copy_backed_up "$REPO_DIR/daemon" "$NISFERE_DIR/daemon"
run rm -f "$NISFERE_DIR/daemon/output.log" "$NISFERE_DIR/daemon/output2.log"
copy_backed_up "$REPO_DIR/shell" "$NISFERE_DIR/shell"
copy_backed_up "$REPO_DIR/templates" "$NISFERE_DIR/templates"
sync_color_schemes
copy_backed_up "$REPO_DIR/templates.json" "$NISFERE_DIR/templates.json"

QUICKSHELL_DEFAULT_DIR="$HOME/.config/quickshell"
if [[ $UPDATE_MODE -eq 0 ]]; then
    if [[ -e "$QUICKSHELL_DEFAULT_DIR" || -L "$QUICKSHELL_DEFAULT_DIR" ]]; then
        warn "Existing $QUICKSHELL_DEFAULT_DIR found — backing up to ${QUICKSHELL_DEFAULT_DIR}.bak-$(date +%s)"
        run mv "$QUICKSHELL_DEFAULT_DIR" "${QUICKSHELL_DEFAULT_DIR}.bak-$(date +%s)"
    fi
    run ln -s "$NISFERE_DIR/shell" "$QUICKSHELL_DEFAULT_DIR"
else
    if [[ ! -L "$QUICKSHELL_DEFAULT_DIR" ]]; then
        warn "$QUICKSHELL_DEFAULT_DIR isn't a symlink to $NISFERE_DIR/shell — something's unusual about this install. Leaving it alone; check it manually if the shell doesn't pick up the update."
    fi
fi

# papirus-folders needs a user-writable copy of Papirus to recolor folders
# without sudo. That copy hides the system theme, so it has to be replaced
# whenever the package is updated, or icons added since stay missing.
sync_papirus() {
    local icons_dir="$HOME/.local/share/icons"
    local marker="$icons_dir/.nisfere-papirus-version"
    local version variant src dst
    version="$(pacman -Q papirus-icon-theme 2>/dev/null || true)"

    if [[ -z "$version" ]]; then
        warn "papirus-icon-theme isn't installed — skipping the icon theme copy."
        return 0
    fi
    if [[ -d "$icons_dir/Papirus" && "$(cat "$marker" 2>/dev/null || true)" == "$version" ]]; then
        log "Papirus copy is up to date, skipping"
        return 0
    fi

    run mkdir -p "$icons_dir"
    for variant in Papirus Papirus-Dark Papirus-Light; do
        src="/usr/share/icons/$variant"
        dst="$icons_dir/$variant"
        [[ -d "$src" ]] || continue
        # Copy next to the target first, so a failed copy (e.g. full disk)
        # leaves the old theme in place.
        run rm -rf "$dst.nisfere-new"
        run_quiet "Copying $variant" cp -r "$src" "$dst.nisfere-new"
        run rm -rf "$dst"
        run mv "$dst.nisfere-new" "$dst"
    done

    # Reapply the folder color that was in use before the copy.
    if command -v papirus-folders >/dev/null 2>&1; then
        run papirus-folders -R || true
    fi
    run gtk-update-icon-cache -qf "$icons_dir/Papirus" 2>/dev/null || true
    if [[ $DRY_RUN -eq 0 ]]; then
        echo "$version" > "$marker"
    fi
}

step "Syncing the Papirus icon theme -> ~/.local/share/icons"
sync_papirus

if [[ $UPDATE_MODE -eq 0 ]]; then

step "Setting up cache/data directories and system defaults"
log "Creating cache/data directories..."
run mkdir -p "$HOME/.cache/nisfere"
run mkdir -p "$HOME/Pictures/Wallpapers"
run mkdir -p "$HOME/Pictures/Screenshots"
run mkdir -p "$HOME/Videos/Recordings"

create_cache_file() {
    local name="$1"
    local default_content="$2"
    local dst="$HOME/.cache/nisfere/$name"
    if [[ -f "$dst" ]]; then
        return
    fi
    if [[ $DRY_RUN -eq 1 ]]; then
        echo -e "\033[2m[dry-run]\033[0m write $dst: $default_content"
    else
        echo "$default_content" > "$dst"
    fi
}

log "Applying Papirus icon theme (best-effort gsettings, harmless if it no-ops)..."
run gsettings set org.gnome.desktop.interface icon-theme 'Papirus' || true
run gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark' || true


if [[ $DRY_RUN -eq 1 ]]; then
    warn "Skipping the sudoers prompt in dry-run mode."
else
    echo
    read -r -p "$(echo -e '\033[1;33m[nisfere]\033[0m')  Allow passwordless 'pacman' for in-UI Arch updates? (adds a sudoers rule) [y/N] " allow_nopasswd
    if [[ "$allow_nopasswd" =~ ^[Yy]$ ]]; then

        echo "${SUDO_USER:-$USER} ALL=(ALL) NOPASSWD: /usr/bin/pacman --version, /usr/bin/pacman -Syu --noconfirm" | sudo tee /etc/sudoers.d/nisfere-pacman >/dev/null

        sudo chmod 0440 /etc/sudoers.d/nisfere-pacman
        log "Passwordless pacman enabled for strictly in-UI updates (-Syu)."
    else
        warn "Skipped — Arch updates in the UI will fall back to a polkit (pkexec) prompt. The shell asks for the password itself."
    fi
fi

step "Docker (optional — powers the Dashboard's Docker tab)"
if [[ $DRY_RUN -eq 1 ]]; then
    warn "Skipping the Docker prompt in dry-run mode."
elif command -v docker >/dev/null 2>&1; then
    log "Docker is already installed — skipping the install prompt."
    if systemctl is-enabled --quiet docker.service 2>/dev/null; then
        log "docker.service is already enabled."
    else
        run sudo systemctl enable --now docker.service
    fi
    if groups "$USER" | grep -qw docker; then
        log "$USER is already in the docker group."
    else
        run sudo usermod -aG docker "$USER"
        log "Added $USER to the docker group — log out and back in for it to take effect."
    fi
else
    echo
    read -r -p "$(echo -e '\033[1;33m[nisfere]\033[0m')  Install Docker Engine (for the Dashboard's Docker tab)? [y/N] " install_docker
    if [[ "$install_docker" =~ ^[Yy]$ ]]; then
        run_quiet "Installing docker, docker-compose, python-docker" yay -S --needed --noconfirm docker docker-compose python-docker
        run sudo systemctl enable --now docker.service
        run sudo usermod -aG docker "$USER"
        log "Docker installed and enabled. Log out and back in for group membership to take effect."
    else
        warn "Skipped — the Docker tab won't have anything to show, but nothing else is affected."
    fi
fi

KNOWN_DMS=(sddm gdm lightdm ly greetd)

detect_active_dm() {
    local dm
    for dm in "${KNOWN_DMS[@]}"; do
        if systemctl is-enabled --quiet "${dm}.service" 2>/dev/null; then
            echo "$dm"
            return 0
        fi
    done
    return 1
}

step "Display manager (optional — graphical login screen)"
if [[ $DRY_RUN -eq 1 ]]; then
    warn "Skipping the SDDM prompt in dry-run mode."
else
    active_dm="$(detect_active_dm || true)"
    if [[ -n "$active_dm" ]]; then
        log "A display manager is already enabled (${active_dm}.service) — skipping the SDDM prompt."
    else
        echo
        read -r -p "$(echo -e '\033[1;33m[nisfere]\033[0m')  Install SDDM (graphical login screen)? [y/N] " install_sddm
        if [[ "$install_sddm" =~ ^[Yy]$ ]]; then
            run_quiet "Installing SDDM" yay -S --needed --noconfirm sddm
            run sudo systemctl enable sddm.service
            log "SDDM installed and enabled — will show a login screen starting your NEXT boot."
        else
            warn "Skipped — you'll start the desktop yourself ($(start_commands)) from a TTY each boot, or via the prompt at the end of this script for right now."
        fi
    fi
fi

fi # end one-time setup (UPDATE_MODE -eq 0), part 2

step "Installing the daemon's systemd --user service + socket"
run mkdir -p "$HOME/.config/systemd/user"
run cp "$REPO_DIR/dots/systemd/nisfere-daemon.service" "$HOME/.config/systemd/user/nisfere-daemon.service"
run cp "$REPO_DIR/dots/systemd/nisfere-daemon.socket" "$HOME/.config/systemd/user/nisfere-daemon.socket"
run systemctl --user daemon-reload

if [[ $UPDATE_MODE -eq 0 ]]; then
    run systemctl --user enable --now nisfere-daemon.socket
    # Installed over an older one: that daemon doesn't know the new templates.
    if systemctl --user is-active --quiet nisfere-daemon.service; then
        run systemctl --user restart nisfere-daemon.socket
    fi
    log "Daemon socket enabled and listening (daemon service itself starts on-demand, on first connection)."
else
    if [[ $DRY_RUN -eq 0 ]] && systemctl --user is-active --quiet nisfere-daemon.socket; then
        log "Restarting nisfere-daemon.socket to pick up the updated daemon code..."
        run systemctl --user restart nisfere-daemon.socket
        # At its start it writes the files that new templates are for.
        run systemctl --user start nisfere-daemon.service
    elif on_nisfere; then
        log "Starting the daemon, which writes nisfere-wm's settings..."
        run systemctl --user start nisfere-daemon.service
    else
        log "Daemon socket isn't currently active — nothing to restart, it'll come up fresh (with the updated code) next time it's started."
    fi
fi

if [[ $UPDATE_MODE -eq 0 ]]; then

step "Applying the default theme (Tokyo Dusk)"
SOCKET_PATH="${XDG_RUNTIME_DIR:-/tmp}/nisfere-shell.sock"
# A whole theme from the catalog (wallpaper, colors, style and bar), and
# if it can't be had (no network, say) the color scheme it is built on.
DEFAULT_LOOK="tokyo-dusk"
FALLBACK_COLORS="tokyo-night"

log "Waiting for the daemon socket to come up..."
if [[ $DRY_RUN -eq 0 ]]; then
    for _ in $(seq 1 20); do
        [[ -S "$SOCKET_PATH" ]] && break
        sleep 0.5
    done
    if [[ ! -S "$SOCKET_PATH" ]]; then
        warn "Daemon socket never appeared at $SOCKET_PATH — skipping default theme apply. Check 'systemctl --user status nisfere-daemon.socket nisfere-daemon.service' and 'journalctl --user -u nisfere-daemon' and apply a theme manually from the shell once it's running."
    fi
fi

if [[ $DRY_RUN -eq 1 ]]; then
    echo -e "\033[2m[dry-run]\033[0m install and apply the $DEFAULT_LOOK theme through $SOCKET_PATH (or the $FALLBACK_COLORS colors)"
elif [[ -S "$SOCKET_PATH" ]]; then
    log "Installing the $DEFAULT_LOOK theme from the catalog and applying it..."
    python3 - "$SOCKET_PATH" "$DEFAULT_LOOK" "$FALLBACK_COLORS" <<'PY'
import json, re, socket, sys, time

path, catalog_id, fallback = sys.argv[1:4]
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.connect(path)
buffer = b""


def send(action, payload):
    s.sendall((json.dumps({"module": "theme", "action": action, "payload": payload}) + "\n").encode())


def answer(action, seconds):
    """The daemon's answer to `action`: the looks list, or None on an error
    or when it takes too long. Other messages go to every client: skipped."""
    global buffer
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        while b"\n" in buffer:
            line, buffer = buffer.split(b"\n", 1)
            try:
                msg = json.loads(line)
            except ValueError:
                continue
            payload = msg.get("payload") or {}
            if not isinstance(payload, dict) or payload.get("action") != action:
                continue
            if msg.get("type") == "looks":
                return payload
            if msg.get("type") == "error":
                print(f"The daemon said: {payload.get('error')}")
                return None
        s.settimeout(max(0.1, end - time.monotonic()))
        try:
            chunk = s.recv(65536)
        except socket.timeout:
            break
        if not chunk:
            break
        buffer += chunk
    return None


try:
    # Installed already (an install run again): used as it is, not twice.
    send("get_looks", {})
    looks = answer("get_looks", 10) or {}
    look_id = next((l["id"] for l in looks.get("looks", []) if l.get("catalog_id") == catalog_id), "")
    if not look_id:
        send("install_look", {"catalog_id": catalog_id})
        installed = answer("install_look", 180)
        if installed and installed.get("name"):
            # The daemon names the folder after the theme (LookStore.make_id).
            look_id = re.sub(r"[^\w]+", "-", installed["name"].lower()).strip("-_")
    if look_id:
        send("apply_look", {"look_id": look_id})
        if answer("apply_look", 30) is not None:
            print(f"Theme {look_id} applied.")
            sys.exit(0)
    print(f"Could not install the theme, using the {fallback} colors instead.")
    send("set_colors", {"theme_name": fallback, "mode": "dark"})
    time.sleep(1)
except OSError as e:
    print(f"Could not reach daemon socket: {e}")
PY
fi

fi # end first-run defaults (UPDATE_MODE -eq 0)

# Without this file nisfere-wm starts with no shell in it.
if on_nisfere && [[ $DRY_RUN -eq 0 ]]; then
    for _ in $(seq 1 20); do
        [[ -s "$HOME/.config/nisfere-wm/conf.d/nisfere.toml" ]] && break
        sleep 0.5
    done
    if [[ ! -s "$HOME/.config/nisfere-wm/conf.d/nisfere.toml" ]]; then
        warn "The daemon hasn't written ~/.config/nisfere-wm/conf.d/nisfere.toml, and without it Nisfere's own desktop starts empty. See 'journalctl --user -u nisfere-daemon' before you log in to it."
    fi
fi

step "Done"
if [[ $DRY_RUN -eq 1 ]]; then
    log "Dry run complete — nothing was changed."
elif [[ $UPDATE_MODE -eq 1 ]]; then
    log "Update complete!"
else
    log "Install complete!"
fi
if [[ $DRY_RUN -eq 0 && -f "$LOG_FILE" ]]; then
    log "Build/install logs from this run: $LOG_FILE"
fi
echo

if [[ $UPDATE_MODE -eq 0 ]]; then
    echo "Next steps:"
    echo "  1. Drop at least one wallpaper image into ~/Pictures/Wallpapers/"
    echo "     (a default static theme is already applied, but no wallpaper is set yet)."
    echo "  2. The shell starts with the desktop: $(start_commands), or its entry at the login."
    echo "     Its log is in ~/.cache/nisfere/quickshell.log."
    echo "  3. systemctl --user status nisfere-daemon.socket nisfere-daemon.service"
    echo "     -> the .socket should show 'active (listening)'; the .service starts"
    echo "     automatically on first connection, no need to start it yourself."
    echo "  4. journalctl --user -u nisfere-daemon -f   -> daemon logs, if anything looks off."
fi

# Same allocator settings as dots/hypr/modules/autostart.lua, which
# explains them. Without them quickshell uses about twice the memory.
QUICKSHELL_ENV="MALLOC_CONF=narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0,background_thread:true"

start_quickshell() {
    run bash -c "mkdir -p '$HOME/.cache/nisfere' && $QUICKSHELL_ENV quickshell > '$HOME/.cache/nisfere/quickshell.log' 2>&1 &"
}

# In a session: the shell with the new files.
refresh_quickshell() {
    if ! pgrep -x quickshell >/dev/null 2>&1; then
        log "Quickshell isn't running — starting it in the background."
        start_quickshell
    elif [[ $UPDATE_MODE -eq 1 ]]; then
        log "Restarting Quickshell to pick up the updated shell..."
        run pkill -x quickshell
        sleep 0.3
        start_quickshell
    else
        log "Quickshell is already running — leaving it as is."
    fi
}

launch_desktop() {
    local answer
    echo
    if [[ "$DESKTOP" == both ]]; then
        read -r -p "$(echo -e '\033[1;33m[nisfere]\033[0m')  Launch a desktop now? (replaces this shell session) 1) Hyprland, 2) Nisfere's own, Enter for no: " answer
        case "$answer" in
            1) answer=start-hyprland ;;
            2) answer=nisfere-wm-session ;;
            *) answer="" ;;
        esac
    else
        read -r -p "$(echo -e '\033[1;33m[nisfere]\033[0m')  Launch the desktop now? (replaces this shell session) [y/N] " answer
        if [[ "$answer" =~ ^[Yy]$ ]]; then answer="$(start_commands)"; else answer=""; fi
    fi
    if [[ -n "$answer" ]]; then
        log "Launching $answer..."
        exec "$answer"
    fi
    log "Skipped — log out and start the desktop (or reboot) whenever you're ready."
}

if [[ $DRY_RUN -eq 1 ]]; then
    warn "Skipping the reload / launch step in dry-run mode."
elif [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    log "Detected an active Hyprland session — reloading config."
    run hyprctl reload
    refresh_quickshell
elif [[ "${XDG_CURRENT_DESKTOP:-}" =~ ^(nisfere-wm|Nisfere)$ && -n "${WAYLAND_DISPLAY:-}" ]]; then
    # nisfere-wm sees by itself when its settings change. Up to 0.1.0 the
    # session was called Nisfere.
    refresh_quickshell
    if on_nisfere; then
        log "The nisfere-wm just installed runs from your next login."
    fi
elif [[ -n "${SSH_CONNECTION:-}${SSH_TTY:-}" ]]; then
    warn "Detected an SSH session — can't launch a desktop from here (no real seat/display to render into). Log in on the actual console/TTY and run $(start_commands), or reboot into it."
elif [[ $UPDATE_MODE -eq 1 ]]; then
    warn "Not currently inside the desktop — nothing running to restart. The update will take effect the next time you log in."
else
    launch_desktop
fi
