#!/usr/bin/env bash
#
# install.sh - symlink the config files in this repo into your home folder.
#
# Usage:
#   ./install.sh             # install
#   ./install.sh --dry-run   # show what would happen, change nothing
#
# Anything that already exists at the destination is moved to
# ~/.dotfiles_backup/<timestamp>/ first, so nothing is lost.

set -euo pipefail

# ---------------------------------------------------------------------------
# 1. EDIT THIS LIST: "path inside the repo : where it should go on your system"
#    Paths on the right are relative to your home folder (~).
# ---------------------------------------------------------------------------
FILES=(
  # Mango window manager (config.conf sources cfg/ and noctalia.conf from ~/.config/mango)
  "config.conf:.config/mango/config.conf"
  "cfg:.config/mango/cfg"
  "noctalia.conf:.config/mango/noctalia.conf"

  # Noctalia shell
  "settings.toml:.local/state/noctalia/settings.toml"
  "ttt.png:pfp/ttt.png"            # avatar used in settings.toml

  # Terminal / shell
  "fastfetch:.config/fastfetch"
  "fish:.config/fish"

  # Optional: wallpaper (uncomment and pick a destination you like)
  # "wallhaven-8geml1_1920x1200.png:Pictures/Wallpapers/wallhaven-8geml1_1920x1200.png"
)

# ---------------------------------------------------------------------------
# Setup (you shouldn't need to change anything below)
# ---------------------------------------------------------------------------
DRY_RUN=false
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=true

# The folder this script lives in (i.e. your cloned repo)
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles_backup/$(date +%Y%m%d-%H%M%S)"

say()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m  %s\n' "$*"; }
run()  { if $DRY_RUN; then echo "   [dry-run] $*"; else "$@"; fi; }

say "Repo:   $DOTFILES_DIR"
say "Target: $HOME"
$DRY_RUN && warn "Dry run: no changes will be made."

linked=0
skipped=0

for entry in "${FILES[@]}"; do
  src_rel="${entry%%:*}"
  dest_rel="${entry##*:}"
  src="$DOTFILES_DIR/$src_rel"
  dest="$HOME/$dest_rel"

  # Skip files that aren't in your repo
  if [[ ! -e "$src" ]]; then
    warn "Skipping $src_rel (not found in repo)"
    skipped=$((skipped + 1))
    continue
  fi

  # Already linked correctly? Nothing to do.
  if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
    echo "   ok: $dest_rel already linked"
    continue
  fi

  # Back up whatever is already there
  if [[ -e "$dest" || -L "$dest" ]]; then
    say "Backing up existing $dest_rel"
    run mkdir -p "$BACKUP_DIR/$(dirname "$dest_rel")"
    run mv "$dest" "$BACKUP_DIR/$dest_rel"
  fi

  # Make sure the parent folder exists (e.g. ~/.config)
  run mkdir -p "$(dirname "$dest")"

  say "Linking $dest_rel -> $src_rel"
  run ln -s "$src" "$dest"
  linked=$((linked + 1))
done

echo
say "Done. Linked: $linked, skipped: $skipped"
if [[ -d "$BACKUP_DIR" ]]; then
  say "Old files were saved in: $BACKUP_DIR"
fi
say "Restart your terminal (or run 'source ~/.bashrc' / 'source ~/.zshrc') to apply changes."
