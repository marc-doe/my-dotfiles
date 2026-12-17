#!/usr/bin/env bash
#
# install.sh - interactive installer for my-dotfiles
#
# Usage:
#   bash install.sh              # interactive menu
#   bash install.sh --all        # no menu: install everything that is ticked by default
#   bash install.sh --dry-run    # show what would happen, change nothing
#   bash install.sh --help
#
# Configs are symlinked into place. Anything already there is moved to
# ~/.dotfiles_backup/<timestamp>/ first, so nothing is lost.
# Set NO_COLOR=1 for plain output.

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles_backup/$(date +%Y%m%d-%H%M%S)"

# ---------------------------------------------------------------------------
# COMPONENTS - edit these lists to add/remove things.
# All arrays line up by position (item 0 of each belongs to the same component).
#
# FILES: space-separated "path in repo:destination relative to ~"
# DEPS:  space-separated commands to look for, or "path:/some/file" to check a file
# ---------------------------------------------------------------------------
NAMES=(
  "Mango"
  "Noctalia"
  "Fish"
  "Fastfetch"
  "Sounds"
  "Wallpaper"
)

DESCS=(
  "Mango window manager: keybinds, monitors, layout, window rules, autostart"
  "Noctalia shell: bar settings and avatar picture"
  "Fish shell config (greeting, prompt, PATH)"
  "Fastfetch system info themes"
  "Custom button sound (the button plugin itself is installed from Noctalia)"
  "Wallhaven wallpaper (optional, large file)"
)

FILES=(
  "config.conf:.config/mango/config.conf cfg:.config/mango/cfg noctalia.conf:.config/mango/noctalia.conf"
  "settings.toml:.local/state/noctalia/settings.toml ttt.png:pfp/ttt.png"
  "fish:.config/fish"
  "fastfetch:.config/fastfetch"
  "sounds/idk.wav:.local/share/sounds/idk.wav"
  "wallhaven-8geml1_1920x1200.png:Pictures/Wallpapers/wallhaven-8geml1_1920x1200.png"
)

DEPS=(
  "mango noctalia"
  "noctalia"
  "fish starship path:/usr/share/cachyos-fish-config/cachyos-config.fish path:$HOME/.cargo/env.fish"
  "fastfetch"
  ""
  ""
)

# 1 = ticked by default, 0 = not ticked
SELECTED=(1 1 1 1 1 0)

# ---------------------------------------------------------------------------
# Colors (theme: Noctalia purple/pink). Disabled when piped or NO_COLOR is set.
# ---------------------------------------------------------------------------
COLOR=false
C_RESET="" C_BOLD="" C_DIM="" C_PURPLE="" C_PINK="" C_TEXT="" C_GRAY=""
C_GREEN="" C_YELLOW="" C_RED="" C_BLUE=""
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  COLOR=true
  esc=$'\033'
  C_RESET="${esc}[0m";  C_BOLD="${esc}[1m";   C_DIM="${esc}[2m"
  C_PURPLE="${esc}[38;2;197;192;255m"; C_PINK="${esc}[38;2;235;184;208m"
  C_TEXT="${esc}[38;2;229;225;233m";   C_GRAY="${esc}[38;2;146;143;153m"
  C_GREEN="${esc}[38;2;166;227;161m";  C_YELLOW="${esc}[38;2;249;226;175m"
  C_RED="${esc}[38;2;255;180;171m";    C_BLUE="${esc}[38;2;137;180;250m"
fi

# ---------------------------------------------------------------------------
# Arguments
# ---------------------------------------------------------------------------
usage() {
  sed -n '3,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

DRY_RUN=false
ASSUME_ALL=false
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --all)     ASSUME_ALL=true ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $arg"; usage; exit 1 ;;
  esac
done

# ---------------------------------------------------------------------------
# Drawing helpers
# ---------------------------------------------------------------------------
cols=$(tput cols 2>/dev/null || echo 80)
rows=$(tput lines 2>/dev/null || echo 24)
W=$(( cols > 82 ? 80 : cols - 2 ))
if (( W < 40 )); then W=40; fi

rule() { local s; s=$(printf '%*s' "$1" ''); printf '%s' "${s// /─}"; }

# box_top "Title"  -> ╭─ Title ─────────
box_top() {
  local title="$1" n
  n=$(( W - ${#title} - 4 ))
  if (( n < 1 )); then n=1; fi
  printf '%s╭─ %s%s%s %s%s\n' "$C_GRAY" "$C_PURPLE$C_BOLD" "$title" "$C_RESET$C_GRAY" "$(rule "$n")" "$C_RESET"
}
box_bottom() { printf '%s╰%s%s\n' "$C_GRAY" "$(rule $(( W - 1 )))" "$C_RESET"; }
bar()        { printf '%s│%s ' "$C_GRAY" "$C_RESET"; }   # left border

# gradient color for t in 0..100 (purple -> pink)
grad() {
  if ! $COLOR; then return 0; fi
  local t=$1 r g b
  r=$(( 197 + (235 - 197) * t / 100 ))
  g=$(( 192 + (184 - 192) * t / 100 ))
  b=$(( 255 + (208 - 255) * t / 100 ))
  printf '\033[38;2;%d;%d;%dm' "$r" "$g" "$b"
}

print_logo() {
  local line i=0 n=5
  while IFS= read -r line; do
    printf ' %s%s%s\n' "$(grad $(( i * 100 / (n - 1) )))" "$line" "$C_RESET"
    i=$((i + 1))
  done <<'LOGO'
                  _     _    __ _ _        
 _ __ _  _ ___ __| |___| |_ / _(_) |___ ___
| '  \ || |___/ _` / _ \  _|  _| | / -_|_-<
|_|_|_\_, |   \__,_\___/\__|_| |_|_\___/__/
      |__/                                 
LOGO
}

print_header() {
  if (( rows >= 36 && cols >= 50 )); then
    print_logo
  else
    printf ' %s%smy-dotfiles%s\n' "$C_BOLD" "$C_PURPLE" "$C_RESET"
  fi
  printf ' %sMango · Noctalia · fish · fastfetch%s\n' "$C_PINK" "$C_RESET"
  printf ' %s%s%s\n' "$C_GRAY" "$DOTFILES_DIR" "$C_RESET"
  if $DRY_RUN; then
    printf ' %s%s DRY RUN: nothing will be changed %s\n' "$C_BOLD" "$C_YELLOW" "$C_RESET"
  fi
  printf '\n'
}

# ---------------------------------------------------------------------------
# Status helpers
# ---------------------------------------------------------------------------
say()  { printf '%s●%s %s\n' "$C_PURPLE" "$C_RESET" "$*"; }
warn() { printf '%s!%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
run()  { if ! $DRY_RUN; then "$@"; fi; }

dep_ok() {
  local d="$1"
  if [[ "$d" == path:* ]]; then [[ -e "${d#path:}" ]]; else command -v "$d" >/dev/null 2>&1; fi
}

dep_label() {
  local d="$1"
  if [[ "$d" == path:* ]]; then
    d="${d#path:}"
    printf '%s' "${d/#$HOME/\~}"
  else
    printf '%s' "$d"
  fi
}

# new | linked | backup | missing, for one file
link_status() {
  local src="$DOTFILES_DIR/$1" dest="$HOME/$2"
  if [[ ! -e "$src" ]]; then echo "missing"
  elif [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then echo "linked"
  elif [[ -e "$dest" || -L "$dest" ]]; then echo "backup"
  else echo "new"
  fi
}

# summary for a whole component
comp_status() {
  local i=$1 f st any_backup=0 any_missing=0 all_ok=1
  for f in ${FILES[i]}; do
    st="$(link_status "${f%%:*}" "${f##*:}")"
    case "$st" in
      missing) any_missing=1; all_ok=0 ;;
      linked)  ;;
      backup)  any_backup=1; all_ok=0 ;;
      *)       all_ok=0 ;;
    esac
  done
  if   (( any_missing )); then echo missing
  elif (( all_ok ));      then echo linked
  elif (( any_backup ));  then echo backup
  else echo new
  fi
}

badge() {
  case "$1" in
    linked)  printf '%s✓ up to date%s'      "$C_GREEN"  "$C_RESET" ;;
    new)     printf '%s+ new%s'             "$C_BLUE"   "$C_RESET" ;;
    backup)  printf '%s↻ will back up%s'    "$C_YELLOW" "$C_RESET" ;;
    missing) printf '%s✗ missing in repo%s' "$C_RED"    "$C_RESET" ;;
  esac
}

file_sym() {
  case "$1" in
    linked)  printf '%s✓%s' "$C_GREEN"  "$C_RESET" ;;
    new)     printf '%s+%s' "$C_BLUE"   "$C_RESET" ;;
    backup)  printf '%s↻%s' "$C_YELLOW" "$C_RESET" ;;
    missing) printf '%s✗%s' "$C_RED"    "$C_RESET" ;;
  esac
}

file_word() {
  case "$1" in
    linked)  printf 'already linked' ;;
    new)     printf 'new' ;;
    backup)  printf 'exists, will be backed up' ;;
    missing) printf 'missing in repo' ;;
  esac
}

# ---------------------------------------------------------------------------
# Menu
# ---------------------------------------------------------------------------
cursor=0
KEY=""

draw_list() {
  local i mark arrow name st
  box_top "Components"
  for i in "${!NAMES[@]}"; do
    bar
    if [[ "${SELECTED[i]}" == 1 ]]; then mark="${C_PURPLE}◉${C_RESET}"; else mark="${C_GRAY}○${C_RESET}"; fi
    st="$(comp_status "$i")"
    if [[ $i -eq $cursor ]]; then
      printf '%s▸%s %s %s%s%-12s%s %s\n' "$C_PINK" "$C_RESET" "$mark" "$C_BOLD" "$C_TEXT" "${NAMES[i]}" "$C_RESET" "$(badge "$st")"
    else
      printf '  %s %s%-12s%s %s\n' "$mark" "$C_GRAY" "${NAMES[i]}" "$C_RESET" "$(badge "$st")"
    fi
  done
  box_bottom
}

draw_details() {
  local i=$cursor f src dest st d
  box_top "${NAMES[i]}"
  bar; printf '%s%s%s\n' "$C_TEXT" "${DESCS[i]}" "$C_RESET"
  bar; printf '\n'
  bar; printf '%sFiles%s\n' "$C_BOLD$C_PINK" "$C_RESET"
  for f in ${FILES[i]}; do
    src="${f%%:*}"; dest="${f##*:}"
    st="$(link_status "$src" "$dest")"
    bar
    printf '  %s %s%s%s %s→%s %s~/%s%s  %s(%s)%s\n' \
      "$(file_sym "$st")" "$C_TEXT" "$src" "$C_RESET" "$C_GRAY" "$C_RESET" \
      "$C_TEXT" "$dest" "$C_RESET" "$C_GRAY" "$(file_word "$st")" "$C_RESET"
  done
  bar; printf '\n'
  bar; printf '%sDependencies%s\n' "$C_BOLD$C_PINK" "$C_RESET"
  if [[ -z "${DEPS[i]}" ]]; then
    bar; printf '  %snone%s\n' "$C_GRAY" "$C_RESET"
  else
    for d in ${DEPS[i]}; do
      bar
      if dep_ok "$d"; then
        printf '  %s✓%s %s\n' "$C_GREEN" "$C_RESET" "$(dep_label "$d")"
      else
        printf '  %s✗%s %s %s(not found)%s\n' "$C_RED" "$C_RESET" "$(dep_label "$d")" "$C_GRAY" "$C_RESET"
      fi
    done
  fi
  box_bottom
}

draw_footer() {
  local k
  k() { printf '%s%s%s %s%s%s   ' "$C_PURPLE" "$1" "$C_RESET" "$C_GRAY" "$2" "$C_RESET"; }
  printf ' '
  k "↑↓" "move"; k "space" "tick"; k "a" "all"; k "n" "none"; k "enter" "install"; k "q" "quit"
  printf '\n'
}

draw() {
  printf '\033[H\033[2J'
  print_header
  draw_list
  draw_details
  draw_footer
}

read_key() {
  local rest=""
  IFS= read -rsn1 KEY || { KEY=q; return 0; }
  if [[ "$KEY" == $'\e' ]]; then
    IFS= read -rsn2 -t 0.05 rest || true
    KEY+="$rest"
  fi
}

menu() {
  local i count=${#NAMES[@]}
  trap 'printf "\033[?25h"' EXIT
  trap 'exit 130' INT
  printf '\033[?25l'
  while true; do
    draw
    read_key
    case "$KEY" in
      $'\e[A'|$'\eOA'|k) cursor=$(( (cursor + count - 1) % count )) ;;
      $'\e[B'|$'\eOB'|j) cursor=$(( (cursor + 1) % count )) ;;
      ' ') SELECTED[cursor]=$(( 1 - SELECTED[cursor] )) ;;
      a|A) for i in "${!SELECTED[@]}"; do SELECTED[i]=1; done ;;
      n|N) for i in "${!SELECTED[@]}"; do SELECTED[i]=0; done ;;
      q|Q) printf '\033[?25h\033[H\033[2J'; echo "Cancelled."; exit 0 ;;
      '') break ;;
    esac
  done
  printf '\033[?25h\033[H\033[2J'
}

# ---------------------------------------------------------------------------
# Install
# ---------------------------------------------------------------------------
n_linked=0; n_ok=0; n_backup=0; n_skipped=0
done_files=0; total_files=0
declare -A MISS_FOR=()
MISS_ORDER=()

progress() {
  local width=32 filled i b=""
  if (( total_files > 0 )); then filled=$(( done_files * width / total_files )); else filled=$width; fi
  for (( i = 0; i < width; i++ )); do
    if (( i < filled )); then b+="█"; else b+="░"; fi
  done
  printf '  %s%s%s %s%3d%%%s\n\n' "$C_PURPLE" "$b" "$C_RESET" "$C_GRAY" \
    $(( total_files > 0 ? done_files * 100 / total_files : 100 )) "$C_RESET"
}

install_component() {
  local i=$1 f src_rel dest_rel src dest d backed lbl
  printf '%s%s%s\n' "$C_BOLD$C_PINK" "${NAMES[i]}" "$C_RESET"
  for f in ${FILES[i]}; do
    src_rel="${f%%:*}"
    dest_rel="${f##*:}"
    src="$DOTFILES_DIR/$src_rel"
    dest="$HOME/$dest_rel"
    backed=""
    done_files=$((done_files + 1))

    if [[ ! -e "$src" ]]; then
      printf '  %s✗%s %s %s(not found in repo, skipped)%s\n' "$C_RED" "$C_RESET" "$src_rel" "$C_GRAY" "$C_RESET"
      n_skipped=$((n_skipped + 1))
      continue
    fi

    if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
      printf '  %s✓%s ~/%s %s(already linked)%s\n' "$C_GREEN" "$C_RESET" "$dest_rel" "$C_GRAY" "$C_RESET"
      n_ok=$((n_ok + 1))
      continue
    fi

    if [[ -e "$dest" || -L "$dest" ]]; then
      run mkdir -p "$BACKUP_DIR/$(dirname "$dest_rel")"
      run mv "$dest" "$BACKUP_DIR/$dest_rel"
      backed=" ${C_YELLOW}(old one backed up)${C_RESET}"
      n_backup=$((n_backup + 1))
    fi

    run mkdir -p "$(dirname "$dest")"
    run ln -s "$src" "$dest"
    if $DRY_RUN; then
      printf '  %s●%s would link ~/%s %s←%s %s%s\n' "$C_PURPLE" "$C_RESET" "$dest_rel" "$C_GRAY" "$C_RESET" "$src_rel" "$backed"
    else
      printf '  %s●%s linked ~/%s %s←%s %s%s\n' "$C_GREEN" "$C_RESET" "$dest_rel" "$C_GRAY" "$C_RESET" "$src_rel" "$backed"
    fi
    n_linked=$((n_linked + 1))
  done

  for d in ${DEPS[i]}; do
    if ! dep_ok "$d"; then
      lbl="$(dep_label "$d")"
      if [[ -z "${MISS_FOR[$lbl]+x}" ]]; then
        MISS_ORDER+=("$lbl")
        MISS_FOR[$lbl]="${NAMES[i]}"
      else
        MISS_FOR[$lbl]+=", ${NAMES[i]}"
      fi
    fi
  done
  progress
}

summary() {
  local m
  box_top "Summary"
  bar; printf '%s%s%d%s linked   %s%d%s already ok   %s%d%s backed up   %s%d%s skipped\n' \
    "$C_GREEN" "$C_BOLD" "$n_linked" "$C_RESET" \
    "$C_TEXT" "$n_ok" "$C_RESET" \
    "$C_YELLOW" "$n_backup" "$C_RESET" \
    "$C_RED" "$n_skipped" "$C_RESET"
  if (( n_backup > 0 )) && ! $DRY_RUN; then
    bar; printf '%sOld files saved in:%s %s\n' "$C_GRAY" "$C_RESET" "$BACKUP_DIR"
  fi
  if [[ ${#MISS_ORDER[@]} -gt 0 ]]; then
    bar; printf '\n'
    bar; printf '%sMissing dependencies (install with your package manager)%s\n' "$C_YELLOW" "$C_RESET"
    for m in "${MISS_ORDER[@]}"; do
      bar; printf '  %s✗%s %s %s(for %s)%s\n' "$C_RED" "$C_RESET" "$m" "$C_GRAY" "${MISS_FOR[$m]}" "$C_RESET"
    done
  fi
  bar; printf '\n'
  if $DRY_RUN; then
    bar; printf '%sDry run only. Run again without --dry-run to apply.%s\n' "$C_YELLOW" "$C_RESET"
  else
    bar; printf '%sLog out and back in (or restart the apps) to apply changes.%s\n' "$C_PINK" "$C_RESET"
    bar; printf '%sKeep this folder: your configs are symlinked to it.%s\n' "$C_GRAY" "$C_RESET"
  fi
  box_bottom
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
if ! $ASSUME_ALL; then
  if [[ ! -t 0 || ! -t 1 ]]; then
    echo "No interactive terminal detected. Run with --all to skip the menu."
    exit 1
  fi
  menu
fi

chosen=()
for i in "${!NAMES[@]}"; do
  if [[ "${SELECTED[i]}" == 1 ]]; then chosen+=("$i"); fi
done

if [[ ${#chosen[@]} -eq 0 ]]; then
  echo "Nothing selected, nothing to do."
  exit 0
fi

for i in "${chosen[@]}"; do
  for f in ${FILES[i]}; do total_files=$((total_files + 1)); done
done

print_header
printf ' %sInstalling:%s ' "$C_GRAY" "$C_RESET"
for i in "${chosen[@]}"; do printf '%s%s%s  ' "$C_PURPLE" "${NAMES[i]}" "$C_RESET"; done
printf '\n\n'

if ! $ASSUME_ALL; then
  printf ' Continue? %s[Y/n]%s ' "$C_GRAY" "$C_RESET"
  read -r answer
  if [[ "$answer" =~ ^[Nn] ]]; then echo "Cancelled."; exit 0; fi
  echo
fi

for i in "${chosen[@]}"; do
  install_component "$i"
done

summary
