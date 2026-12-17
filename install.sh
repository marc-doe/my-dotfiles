#!/usr/bin/env bash
#
# install.sh - interactive installer for my-dotfiles
#
# Usage:
#   bash install.sh              # interactive menu
#   bash install.sh --all        # no menu: install everything that is ticked by default
#   bash install.sh --dry-run    # show what would happen, change nothing (works with the menu too)
#   bash install.sh --help
#
# Configs are symlinked into place. Anything already there is moved to
# ~/.dotfiles_backup/<timestamp>/ first, so nothing is lost.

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
  "Wallpaper"
)

DESCS=(
  "Mango window manager: keybinds, monitors, layout, window rules, autostart"
  "Noctalia shell: bar settings and avatar picture"
  "Fish shell config (greeting, prompt, PATH)"
  "Fastfetch system info themes"
  "Wallhaven wallpaper (optional)"
)

FILES=(
  "config.conf:.config/mango/config.conf cfg:.config/mango/cfg noctalia.conf:.config/mango/noctalia.conf"
  "settings.toml:.local/state/noctalia/settings.toml ttt.png:pfp/ttt.png"
  "fish:.config/fish"
  "fastfetch:.config/fastfetch"
  "wallhaven-8geml1_1920x1200.png:Pictures/Wallpapers/wallhaven-8geml1_1920x1200.png"
)

DEPS=(
  "mango noctalia"
  "noctalia"
  "fish starship path:/usr/share/cachyos-fish-config/cachyos-config.fish path:$HOME/.cargo/env.fish"
  "fastfetch"
  ""
)

# 1 = ticked by default, 0 = not ticked
SELECTED=(1 1 1 1 0)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
usage() {
  sed -n '3,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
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

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m  %s\n' "$*"; }
run()  { if $DRY_RUN; then echo "   [dry-run] $*"; else "$@"; fi; }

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

link_status() {
  local src="$DOTFILES_DIR/$1" dest="$HOME/$2"
  if [[ ! -e "$src" ]]; then echo "missing in repo"
  elif [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then echo "already linked"
  elif [[ -e "$dest" || -L "$dest" ]]; then echo "exists, will be backed up"
  else echo "new"
  fi
}

# ---------------------------------------------------------------------------
# Menu
# ---------------------------------------------------------------------------
cursor=0
KEY=""

details() {
  local i=$cursor f src dest d
  printf '\033[1m%s\033[0m - %s\n\n' "${NAMES[i]}" "${DESCS[i]}"
  printf 'Files:\n'
  for f in ${FILES[i]}; do
    src="${f%%:*}"; dest="${f##*:}"
    printf '  %s -> ~/%s  \033[2m(%s)\033[0m\n' "$src" "$dest" "$(link_status "$src" "$dest")"
  done
  printf '\nDependencies:\n'
  if [[ -z "${DEPS[i]}" ]]; then
    printf '  none\n'
  else
    for d in ${DEPS[i]}; do
      if dep_ok "$d"; then
        printf '  \033[32m✓\033[0m %s\n' "$(dep_label "$d")"
      else
        printf '  \033[31m✗\033[0m %s \033[2m(not found)\033[0m\n' "$(dep_label "$d")"
      fi
    done
  fi
}

draw() {
  local i mark
  printf '\033[H\033[2J'
  printf '\033[1;35m my-dotfiles installer\033[0m\n'
  printf ' Repo: %s\n' "$DOTFILES_DIR"
  if $DRY_RUN; then printf ' \033[1;33mDRY RUN: nothing will be changed\033[0m\n'; fi
  printf '\n'
  for i in "${!NAMES[@]}"; do
    mark="[ ]"
    if [[ "${SELECTED[i]}" == 1 ]]; then mark="[x]"; fi
    if [[ $i -eq $cursor ]]; then
      printf '\033[1;36m > %s %s\033[0m\n' "$mark" "${NAMES[i]}"
    else
      printf '   %s %s\n' "$mark" "${NAMES[i]}"
    fi
  done
  printf '\n'
  details
  printf '\n\033[2m up/down move   space tick   a all   n none   enter install   q quit\033[0m\n'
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
linked=0
skipped=0
MISSING_DEPS=()

install_component() {
  local i=$1 f src_rel dest_rel src dest
  say "${NAMES[i]}"
  for f in ${FILES[i]}; do
    src_rel="${f%%:*}"
    dest_rel="${f##*:}"
    src="$DOTFILES_DIR/$src_rel"
    dest="$HOME/$dest_rel"

    if [[ ! -e "$src" ]]; then
      warn "Skipping $src_rel (not found in repo)"
      skipped=$((skipped + 1))
      continue
    fi

    if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
      echo "   ok: ~/$dest_rel already linked"
      continue
    fi

    if [[ -e "$dest" || -L "$dest" ]]; then
      echo "   backing up existing ~/$dest_rel"
      run mkdir -p "$BACKUP_DIR/$(dirname "$dest_rel")"
      run mv "$dest" "$BACKUP_DIR/$dest_rel"
    fi

    run mkdir -p "$(dirname "$dest")"
    echo "   linking ~/$dest_rel -> $src_rel"
    run ln -s "$src" "$dest"
    linked=$((linked + 1))
  done

  local d
  for d in ${DEPS[i]}; do
    if ! dep_ok "$d"; then MISSING_DEPS+=("$(dep_label "$d") (for ${NAMES[i]})"); fi
  done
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

echo
say "About to install: $(for i in "${chosen[@]}"; do printf '%s  ' "${NAMES[i]}"; done)"
if $DRY_RUN; then warn "Dry run: no changes will be made."; fi

if ! $ASSUME_ALL; then
  read -rp "Continue? [Y/n] " answer
  if [[ "$answer" =~ ^[Nn] ]]; then echo "Cancelled."; exit 0; fi
fi
echo

for i in "${chosen[@]}"; do
  install_component "$i"
done

echo
say "Done. Linked: $linked, skipped: $skipped"
if [[ -d "$BACKUP_DIR" ]]; then say "Old files were saved in: $BACKUP_DIR"; fi

if [[ ${#MISSING_DEPS[@]} -gt 0 ]]; then
  echo
  warn "These dependencies were not found. Install them with your package manager:"
  for d in "${MISSING_DEPS[@]}"; do echo "     - $d"; done
fi

echo
say "Log out and back in (or restart the apps) to apply changes."
