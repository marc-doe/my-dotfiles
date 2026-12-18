#!/usr/bin/env bash
#
# install.sh - interactive installer for my-dotfiles
#
# Usage:
#   bash install.sh              # interactive menu (press u to switch to uninstall mode)
#   bash install.sh --all        # no menu: install everything that is ticked by default
#   bash install.sh --uninstall  # start in uninstall mode (add --all to skip the menu)
#   bash install.sh --user NAME  # use another username in config paths (default: you)
#   bash install.sh --dry-run    # show what would happen, change nothing
#   bash install.sh --help
#
# Install symlinks configs into place. Anything already there is moved to
# ~/.dotfiles_backup/<timestamp>/ first, so nothing is lost.
# Uninstall removes those links and restores the newest backup of each file.
# Some files contain paths like /home/tehan/... For those, the installer writes a copy with
# the path rewritten for your username and links to that copy (the repo stays untouched).
# Press e in the menu, or use --user NAME, to pick a different username.
# Set NO_COLOR=1 for plain output.

set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_ROOT="$HOME/.dotfiles_backup"
BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)"
STAGE_ROOT="$HOME/.local/share/my-dotfiles-rendered"

# The username baked into some files in this repo (paths like /home/tehan/...).
# Installing as another user copies those files with the path rewritten.
OLD_USER="tehan"
OLD_HOME="/home/$OLD_USER"
CURRENT_USER="$(id -un)"
TARGET_USER="$CURRENT_USER"
TARGET_HOME="$HOME"
declare -A RENDER_CACHE=()

# set_user NAME: returns 1 if NAME is not a valid username
set_user() {
  local name="$1"
  if [[ ! "$name" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]]; then return 1; fi
  TARGET_USER="$name"
  if [[ "$name" == "$CURRENT_USER" ]]; then TARGET_HOME="$HOME"; else TARGET_HOME="/home/$name"; fi
  RENDER_CACHE=()
  return 0
}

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
  "mango/config.conf:.config/mango/config.conf mango/cfg:.config/mango/cfg mango/noctalia.conf:.config/mango/noctalia.conf"
  "noctalia/settings.toml:.local/state/noctalia/settings.toml noctalia/ttt.png:pfp/ttt.png"
  "fish:.config/fish"
  "fastfetch:.config/fastfetch"
  "sounds/idk.wav:.local/share/sounds/idk.wav"
  "wallpapers/wallhaven-8geml1_1920x1200.png:Pictures/Wallpapers/wallhaven-8geml1_1920x1200.png"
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
  awk 'NR > 2 && /^#/ { sub(/^# ?/, ""); print; next } NR > 2 { exit }' "${BASH_SOURCE[0]}"
}

MODE=install
DRY_RUN=false
ASSUME_ALL=false
USER_ARG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)   DRY_RUN=true ;;
    --all)       ASSUME_ALL=true ;;
    --uninstall) MODE=uninstall ;;
    --user)      shift; USER_ARG="${1:-}"
                 if [[ -z "$USER_ARG" ]]; then echo "--user needs a username"; exit 1; fi ;;
    --user=*)    USER_ARG="${1#--user=}" ;;
    -h|--help)   usage; exit 0 ;;
    *) echo "Unknown option: $1"; usage; exit 1 ;;
  esac
  shift
done
if [[ -n "$USER_ARG" ]] && ! set_user "$USER_ARG"; then
  echo "Invalid username: $USER_ARG (use letters, numbers, _ . -)"
  exit 1
fi

# ---------------------------------------------------------------------------
# Drawing helpers
# ---------------------------------------------------------------------------
cols=$(tput cols 2>/dev/null || echo 80)
rows=$(tput lines 2>/dev/null || echo 24)
W=$(( cols > 82 ? 80 : cols - 2 ))
if (( W < 40 )); then W=40; fi

rule() { local s; s=$(printf '%*s' "$1" ''); printf '%s' "${s// /─}"; }

box_top() {
  local title="$1" n
  n=$(( W - ${#title} - 4 ))
  if (( n < 1 )); then n=1; fi
  printf '%s╭─ %s%s%s %s%s\n' "$C_GRAY" "$C_PURPLE$C_BOLD" "$title" "$C_RESET$C_GRAY" "$(rule "$n")" "$C_RESET"
}
box_bottom() { printf '%s╰%s%s\n' "$C_GRAY" "$(rule $(( W - 1 )))" "$C_RESET"; }
bar()        { printf '%s│%s ' "$C_GRAY" "$C_RESET"; }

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
  if [[ "$MODE" == install ]]; then
    if rewrite_active; then
      printf ' %sUser:%s %s%s%s %s(✎ paths %s → %s)%s\n' "$C_GRAY" "$C_RESET" "$C_PINK" "$TARGET_USER" "$C_RESET" "$C_GRAY" "$OLD_HOME" "$TARGET_HOME" "$C_RESET"
    else
      printf ' %sUser:%s %s%s%s\n' "$C_GRAY" "$C_RESET" "$C_PINK" "$TARGET_USER" "$C_RESET"
    fi
  fi
  if [[ "$MODE" == uninstall ]]; then
    printf ' %s%sUNINSTALL MODE%s %s(removes links, restores your backups)%s\n' "$C_BOLD" "$C_RED" "$C_RESET" "$C_GRAY" "$C_RESET"
  fi
  if $DRY_RUN; then
    printf ' %s%sDRY RUN: nothing will be changed%s\n' "$C_BOLD" "$C_YELLOW" "$C_RESET"
  fi
  printf '\n'
}

# ---------------------------------------------------------------------------
# Status helpers
# ---------------------------------------------------------------------------
run() { if ! $DRY_RUN; then "$@"; fi; }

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

# --- username rewriting -------------------------------------------------------

# true when the chosen user's home differs from the one baked into the repo
rewrite_active() { [[ "$TARGET_HOME" != "$OLD_HOME" ]]; }

# does this repo path contain the old home path (and do we need to rewrite it)?
needs_render() {
  local rel="$1"
  if ! rewrite_active; then return 1; fi
  if [[ -z "${RENDER_CACHE[$rel]+x}" ]]; then
    if grep -rqI -- "$OLD_HOME" "$DOTFILES_DIR/$rel" 2>/dev/null; then RENDER_CACHE[$rel]=1; else RENDER_CACHE[$rel]=0; fi
  fi
  [[ "${RENDER_CACHE[$rel]}" == 1 ]]
}

# where a link for this repo path should point: the repo itself, or a rewritten copy
want_src() {
  if needs_render "$1"; then printf '%s' "$STAGE_ROOT/$1"; else printf '%s' "$DOTFILES_DIR/$1"; fi
}

# is this link target something this installer created?
is_ours() { [[ "$1" == "$DOTFILES_DIR"/* || "$1" == "$STAGE_ROOT"/* ]]; }

esc_sed() { printf '%s' "$1" | sed -e 's/[\\&#]/\\&/g'; }

# copy a repo path into the staging folder and rewrite the old home path in its text files
render_to_stage() {
  local rel="$1" out="$STAGE_ROOT/$1" f new_e
  run rm -rf "$out"
  run mkdir -p "$(dirname "$out")"
  run cp -a "$DOTFILES_DIR/$rel" "$out"
  if ! $DRY_RUN; then
    new_e="$(esc_sed "$TARGET_HOME")"
    while IFS= read -r -d '' f; do
      sed -i "s#${OLD_HOME}#${new_e}#g" "$f"
    done < <(grep -rIlZ -- "$OLD_HOME" "$out" 2>/dev/null || true)
  fi
}

# install status of one file: new | linked | refresh | relink | backup | missing
link_status() {
  local rel="$1" src="$DOTFILES_DIR/$1" dest="$HOME/$2" want
  want="$(want_src "$rel")"
  if [[ ! -e "$src" ]]; then echo "missing"
  elif [[ -L "$dest" && "$(readlink "$dest")" == "$want" ]]; then
    if needs_render "$rel"; then echo "refresh"; else echo "linked"; fi
  elif [[ -L "$dest" ]] && is_ours "$(readlink "$dest")"; then echo "relink"
  elif [[ -e "$dest" || -L "$dest" ]]; then echo "backup"
  else echo "new"
  fi
}

comp_status() {
  local i=$1 f st any_backup=0 any_missing=0 any_new=0 all_ok=1
  for f in ${FILES[i]}; do
    st="$(link_status "${f%%:*}" "${f##*:}")"
    case "$st" in
      missing)       any_missing=1; all_ok=0 ;;
      linked)        ;;
      backup|relink) any_backup=1; all_ok=0 ;;
      new)           any_new=1; all_ok=0 ;;
      *)             all_ok=0 ;;
    esac
  done
  if   (( any_missing )); then echo missing
  elif (( all_ok ));      then echo linked
  elif (( any_backup ));  then echo backup
  elif (( any_new ));     then echo new
  else echo refresh
  fi
}

badge() {
  case "$1" in
    linked)  printf '%s✓ up to date%s'      "$C_GREEN"  "$C_RESET" ;;
    new)     printf '%s+ new%s'             "$C_BLUE"   "$C_RESET" ;;
    backup)  printf '%s↻ will back up%s'    "$C_YELLOW" "$C_RESET" ;;
    missing) printf '%s✗ missing in repo%s' "$C_RED"    "$C_RESET" ;;
    refresh) printf '%s✎ will refresh%s'       "$C_PINK"   "$C_RESET" ;;
  esac
}

file_sym() {
  case "$1" in
    linked)        printf '%s✓%s' "$C_GREEN"  "$C_RESET" ;;
    new)           printf '%s+%s' "$C_BLUE"   "$C_RESET" ;;
    backup|relink) printf '%s↻%s' "$C_YELLOW" "$C_RESET" ;;
    missing)       printf '%s✗%s' "$C_RED"    "$C_RESET" ;;
    refresh)       printf '%s✎%s' "$C_PINK"   "$C_RESET" ;;
  esac
}

file_word() {
  case "$1" in
    linked)  printf 'already linked' ;;
    new)     printf 'new' ;;
    relink)  printf 'old link, will be replaced' ;;
    backup)  printf 'exists, will be backed up' ;;
    missing) printf 'missing in repo' ;;
    refresh) printf 'paths rewritten, will refresh' ;;
  esac
}

# --- uninstall helpers ------------------------------------------------------

# is the destination a symlink into this repo?  linked | none
unlink_status() {
  local dest="$HOME/$1"
  if [[ -L "$dest" ]] && is_ours "$(readlink "$dest")"; then echo linked; else echo none; fi
}

# newest backup copy of a file (skips dead links and links back into this repo)
find_backup() {
  local rel="$1" b cand found=""
  for b in "$BACKUP_ROOT"/*/; do
    cand="${b%/}/$rel"
    if [[ ! -e "$cand" && ! -L "$cand" ]]; then continue; fi
    if [[ -L "$cand" ]]; then
      if [[ ! -e "$cand" ]]; then continue; fi
      case "$(readlink -f "$cand")" in "$DOTFILES_DIR"/*|"$STAGE_ROOT"/*) continue ;; esac
    fi
    found="$cand"
  done
  printf '%s' "$found"
}

bk_ts() { local x="${1#"$BACKUP_ROOT"/}"; printf '%s' "${x%%/*}"; }

# none | restore | unlink
comp_ustatus() {
  local i=$1 f any=0 all_bk=1
  for f in ${FILES[i]}; do
    if [[ "$(unlink_status "${f##*:}")" == linked ]]; then
      any=1
      if [[ -z "$(find_backup "${f##*:}")" ]]; then all_bk=0; fi
    fi
  done
  if   (( ! any ));  then echo none
  elif (( all_bk )); then echo restore
  else echo unlink
  fi
}

ubadge() {
  case "$1" in
    restore) printf '%s✂ unlink + restore backup%s' "$C_YELLOW" "$C_RESET" ;;
    unlink)  printf '%s✂ unlink (no backup)%s'      "$C_YELLOW" "$C_RESET" ;;
    none)    printf '%s– not linked%s'              "$C_GRAY"   "$C_RESET" ;;
  esac
}

# ---------------------------------------------------------------------------
# Menu
# ---------------------------------------------------------------------------
cursor=0
KEY=""
MENU_MSG=""

draw_list() {
  local i mark st badge_txt
  if [[ "$MODE" == install ]]; then box_top "Components"; else box_top "Components to uninstall"; fi
  for i in "${!NAMES[@]}"; do
    bar
    if [[ "${SELECTED[i]}" == 1 ]]; then mark="${C_PURPLE}◉${C_RESET}"; else mark="${C_GRAY}○${C_RESET}"; fi
    if [[ "$MODE" == install ]]; then
      st="$(comp_status "$i")"; badge_txt="$(badge "$st")"
    else
      st="$(comp_ustatus "$i")"; badge_txt="$(ubadge "$st")"
    fi
    if [[ $i -eq $cursor ]]; then
      printf '%s▸%s %s %s%s%-12s%s %s\n' "$C_PINK" "$C_RESET" "$mark" "$C_BOLD" "$C_TEXT" "${NAMES[i]}" "$C_RESET" "$badge_txt"
    else
      printf '  %s %s%-12s%s %s\n' "$mark" "$C_GRAY" "${NAMES[i]}" "$C_RESET" "$badge_txt"
    fi
  done
  box_bottom
}

draw_details() {
  local i=$cursor f src dest st d bk
  box_top "${NAMES[i]}"
  bar; printf '%s%s%s\n' "$C_TEXT" "${DESCS[i]}" "$C_RESET"
  bar; printf '\n'
  bar; printf '%sFiles%s\n' "$C_BOLD$C_PINK" "$C_RESET"
  for f in ${FILES[i]}; do
    src="${f%%:*}"; dest="${f##*:}"
    bar
    if [[ "$MODE" == install ]]; then
      st="$(link_status "$src" "$dest")"
      printf '  %s %s%s%s %s→%s %s~/%s%s  %s(%s)%s\n' \
        "$(file_sym "$st")" "$C_TEXT" "$src" "$C_RESET" "$C_GRAY" "$C_RESET" \
        "$C_TEXT" "$dest" "$C_RESET" "$C_GRAY" "$(file_word "$st")" "$C_RESET"
      if needs_render "$src"; then
        bar; printf '      %s✎ rewrites %s → %s%s\n' "$C_PINK" "$OLD_HOME" "$TARGET_HOME" "$C_RESET"
      fi
    else
      if [[ "$(unlink_status "$dest")" == linked ]]; then
        bk="$(find_backup "$dest")"
        if [[ -n "$bk" ]]; then
          printf '  %s✂%s %s~/%s%s  %s(unlink, restore from backup %s)%s\n' "$C_YELLOW" "$C_RESET" "$C_TEXT" "$dest" "$C_RESET" "$C_GRAY" "$(bk_ts "$bk")" "$C_RESET"
        else
          printf '  %s✂%s %s~/%s%s  %s(unlink, no backup found)%s\n' "$C_YELLOW" "$C_RESET" "$C_TEXT" "$dest" "$C_RESET" "$C_GRAY" "$C_RESET"
        fi
      else
        printf '  %s–%s %s~/%s%s  %s(not linked by this repo, left alone)%s\n' "$C_GRAY" "$C_RESET" "$C_TEXT" "$dest" "$C_RESET" "$C_GRAY" "$C_RESET"
      fi
    fi
  done
  if [[ "$MODE" == install ]]; then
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
  fi
  box_bottom
}

draw_footer() {
  local other="uninstall"
  if [[ "$MODE" == uninstall ]]; then other="install"; fi
  k() { printf '%s%s%s %s%s%s   ' "$C_PURPLE" "$1" "$C_RESET" "$C_GRAY" "$2" "$C_RESET"; }
  printf ' '
  k "↑↓" "move"; k "space" "tick"; k "a" "all"; k "n" "none"; k "u" "$other"; k "e" "user"; k "enter" "go"; k "q" "quit"
  printf '\n'
}

draw() {
  printf '\033[H\033[2J'
  print_header
  draw_list
  draw_details
  draw_footer
  if [[ -n "$MENU_MSG" ]]; then printf ' %s%s%s\n' "$C_YELLOW" "$MENU_MSG" "$C_RESET"; fi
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
      u|U) if [[ "$MODE" == install ]]; then MODE=uninstall; else MODE=install; fi ;;
      e|E) printf '\033[?25h\n %sUsername for config paths%s [%s]: ' "$C_PINK" "$C_RESET" "$TARGET_USER"
           newuser=""
           IFS= read -r newuser || newuser=""
           printf '\033[?25l'
           MENU_MSG=""
           if [[ -n "$newuser" ]] && ! set_user "$newuser"; then
             MENU_MSG="Invalid username: $newuser (use letters, numbers, _ . -)"
           fi ;;
      q|Q) printf '\033[?25h\033[H\033[2J'; echo "Cancelled."; exit 0 ;;
      '') break ;;
    esac
  done
  printf '\033[?25h\033[H\033[2J'
}

# ---------------------------------------------------------------------------
# Install / uninstall
# ---------------------------------------------------------------------------
n_linked=0; n_ok=0; n_backup=0; n_skipped=0; n_unlinked=0; n_restored=0; n_rendered=0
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
  local i=$1 f src_rel dest_rel src dest d note lbl want rendered old
  printf '%s%s%s\n' "$C_BOLD$C_PINK" "${NAMES[i]}" "$C_RESET"
  for f in ${FILES[i]}; do
    src_rel="${f%%:*}"
    dest_rel="${f##*:}"
    src="$DOTFILES_DIR/$src_rel"
    dest="$HOME/$dest_rel"
    note=""
    done_files=$((done_files + 1))

    if [[ ! -e "$src" ]]; then
      printf '  %s✗%s %s %s(not found in repo, skipped)%s\n' "$C_RED" "$C_RESET" "$src_rel" "$C_GRAY" "$C_RESET"
      n_skipped=$((n_skipped + 1))
      continue
    fi

    want="$src"
    rendered=false
    if needs_render "$src_rel"; then
      rendered=true
      want="$STAGE_ROOT/$src_rel"
      render_to_stage "$src_rel"
      n_rendered=$((n_rendered + 1))
    fi

    if [[ -L "$dest" && "$(readlink "$dest")" == "$want" ]]; then
      if $rendered; then
        printf '  %s✎%s ~/%s %s(paths rewritten for %s)%s\n' "$C_PINK" "$C_RESET" "$dest_rel" "$C_GRAY" "$TARGET_USER" "$C_RESET"
      else
        printf '  %s✓%s ~/%s %s(already linked)%s\n' "$C_GREEN" "$C_RESET" "$dest_rel" "$C_GRAY" "$C_RESET"
      fi
      n_ok=$((n_ok + 1))
      continue
    fi

    if [[ -L "$dest" ]] && is_ours "$(readlink "$dest")"; then
      # stale link made by this installer (older folder layout, or another username): replace it
      old="$(readlink "$dest")"
      run rm "$dest"
      if [[ "$old" == "$STAGE_ROOT"/* && "$old" != "$want" ]]; then run rm -rf "$old"; fi
      note=" ${C_GRAY}(replaced old link)${C_RESET}"
    elif [[ -e "$dest" || -L "$dest" ]]; then
      run mkdir -p "$BACKUP_DIR/$(dirname "$dest_rel")"
      run mv "$dest" "$BACKUP_DIR/$dest_rel"
      note=" ${C_YELLOW}(old one backed up)${C_RESET}"
      n_backup=$((n_backup + 1))
    fi

    if $rendered; then note+=" ${C_PINK}(✎ paths rewritten)${C_RESET}"; fi
    run mkdir -p "$(dirname "$dest")"
    run ln -s "$want" "$dest"
    if $DRY_RUN; then
      printf '  %s●%s would link ~/%s %s←%s %s%s\n' "$C_PURPLE" "$C_RESET" "$dest_rel" "$C_GRAY" "$C_RESET" "$src_rel" "$note"
    else
      printf '  %s●%s linked ~/%s %s←%s %s%s\n' "$C_GREEN" "$C_RESET" "$dest_rel" "$C_GRAY" "$C_RESET" "$src_rel" "$note"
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

uninstall_component() {
  local i=$1 f dest_rel dest bk old v_unlink="unlinked" v_restore="restored"
  if $DRY_RUN; then v_unlink="would unlink"; v_restore="would restore"; fi
  printf '%s%s%s\n' "$C_BOLD$C_PINK" "${NAMES[i]}" "$C_RESET"
  for f in ${FILES[i]}; do
    dest_rel="${f##*:}"
    dest="$HOME/$dest_rel"
    done_files=$((done_files + 1))

    if [[ -L "$dest" ]] && is_ours "$(readlink "$dest")"; then
      bk="$(find_backup "$dest_rel")"
      old="$(readlink "$dest")"
      run rm "$dest"
      if [[ "$old" == "$STAGE_ROOT"/* ]]; then run rm -rf "$old"; fi
      n_unlinked=$((n_unlinked + 1))
      if [[ -n "$bk" ]]; then
        run mkdir -p "$(dirname "$dest")"
        run cp -a "$bk" "$dest"
        n_restored=$((n_restored + 1))
        printf '  %s●%s %s ~/%s %s←%s %s%s backup %s%s\n' "$C_GREEN" "$C_RESET" "$v_unlink" "$dest_rel" "$C_GRAY" "$C_RESET" "$v_restore" "$C_GRAY" "$(bk_ts "$bk")" "$C_RESET"
      else
        printf '  %s✂%s %s ~/%s %s(no backup to restore)%s\n' "$C_YELLOW" "$C_RESET" "$v_unlink" "$dest_rel" "$C_GRAY" "$C_RESET"
      fi
    else
      printf '  %s–%s ~/%s %s(not linked by this repo, left alone)%s\n' "$C_GRAY" "$C_RESET" "$dest_rel" "$C_GRAY" "$C_RESET"
      n_skipped=$((n_skipped + 1))
    fi
  done
  if ! $DRY_RUN && [[ -d "$STAGE_ROOT" ]]; then
    find "$STAGE_ROOT" -mindepth 1 -type d -empty -delete 2>/dev/null || true
    rmdir "$STAGE_ROOT" 2>/dev/null || true
  fi
  progress
}

# remove empty folders (and the staging root itself) left over in the rewritten-copies area
prune_stage() {
  if $DRY_RUN || [[ ! -d "$STAGE_ROOT" ]]; then return 0; fi
  find "$STAGE_ROOT" -mindepth 1 -type d -empty -delete 2>/dev/null || true
  rmdir "$STAGE_ROOT" 2>/dev/null || true
}

summary() {
  local m
  box_top "Summary"
  if [[ "$MODE" == install ]]; then
    bar; printf '%s%s%d%s linked   %s%d%s already ok   %s%d%s backed up   %s%d%s skipped\n' \
      "$C_GREEN" "$C_BOLD" "$n_linked" "$C_RESET" \
      "$C_TEXT" "$n_ok" "$C_RESET" \
      "$C_YELLOW" "$n_backup" "$C_RESET" \
      "$C_RED" "$n_skipped" "$C_RESET"
    if (( n_backup > 0 )) && ! $DRY_RUN; then
      bar; printf '%sOld files saved in:%s %s\n' "$C_GRAY" "$C_RESET" "$BACKUP_DIR"
    fi
    if (( n_rendered > 0 )); then
      bar; printf '%s✎ %d item(s) copied with %s → %s%s\n' "$C_PINK" "$n_rendered" "$OLD_HOME" "$TARGET_HOME" "$C_RESET"
      bar; printf '%s  copies live in %s: edit the repo version and re-run to update%s\n' "$C_GRAY" "${STAGE_ROOT/#$HOME/\~}" "$C_RESET"
    fi
    if [[ ${#MISS_ORDER[@]} -gt 0 ]]; then
      bar; printf '\n'
      bar; printf '%sMissing dependencies (install with your package manager)%s\n' "$C_YELLOW" "$C_RESET"
      for m in "${MISS_ORDER[@]}"; do
        bar; printf '  %s✗%s %s %s(for %s)%s\n' "$C_RED" "$C_RESET" "$m" "$C_GRAY" "${MISS_FOR[$m]}" "$C_RESET"
      done
    fi
  else
    bar; printf '%s%s%d%s unlinked   %s%d%s restored from backup   %s%d%s left alone\n' \
      "$C_GREEN" "$C_BOLD" "$n_unlinked" "$C_RESET" \
      "$C_YELLOW" "$n_restored" "$C_RESET" \
      "$C_GRAY" "$n_skipped" "$C_RESET"
    bar; printf '%sYour backups in %s were kept.%s\n' "$C_GRAY" "$BACKUP_ROOT" "$C_RESET"
  fi
  bar; printf '\n'
  if $DRY_RUN; then
    bar; printf '%sDry run only. Run again without --dry-run to apply.%s\n' "$C_YELLOW" "$C_RESET"
  elif [[ "$MODE" == install ]]; then
    bar; printf '%sLog out and back in (or restart the apps) to apply changes.%s\n' "$C_PINK" "$C_RESET"
    bar; printf '%sKeep this folder: your configs are symlinked to it.%s\n' "$C_GRAY" "$C_RESET"
  else
    bar; printf '%sLog out and back in (or restart the apps) to apply changes.%s\n' "$C_PINK" "$C_RESET"
  fi
  box_bottom
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
if [[ "$MODE" == uninstall && "$ASSUME_ALL" == true ]]; then
  for i in "${!SELECTED[@]}"; do SELECTED[i]=1; done
fi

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
if [[ "$MODE" == install ]]; then verb="Installing"; else verb="Uninstalling"; fi
printf ' %s%s:%s ' "$C_GRAY" "$verb" "$C_RESET"
for i in "${chosen[@]}"; do printf '%s%s%s  ' "$C_PURPLE" "${NAMES[i]}" "$C_RESET"; done
printf '\n\n'

if ! $ASSUME_ALL; then
  printf ' Continue? %s[Y/n]%s ' "$C_GRAY" "$C_RESET"
  read -r answer
  if [[ "$answer" =~ ^[Nn] ]]; then echo "Cancelled."; exit 0; fi
  echo
fi

for i in "${chosen[@]}"; do
  if [[ "$MODE" == install ]]; then install_component "$i"; else uninstall_component "$i"; fi
done

prune_stage
summary
