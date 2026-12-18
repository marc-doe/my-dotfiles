<p align="center">
  <img src="assets/banner.svg" alt="my-dotfiles" width="100%">
</p>

<p align="center">
  <img src="https://img.shields.io/github/license/marcdoe321-ui/my-dotfiles?color=c5c0ff&labelColor=131318" alt="license">
  <img src="https://img.shields.io/github/last-commit/marcdoe321-ui/my-dotfiles?color=ebb8d0&labelColor=131318" alt="last commit">
  <img src="https://img.shields.io/github/repo-size/marcdoe321-ui/my-dotfiles?color=c5c0ff&labelColor=131318" alt="repo size">
</p>

Personal config files for my Linux desktop: the **Mango** window manager with the **Noctalia** shell, plus **fish** and **fastfetch**. Everything installs through an interactive menu, so you can pick only the parts you want.

## Screenshots

<p align="center">
  <img src="screenshots/bar.png" alt="Noctalia bar" width="100%">
</p>

<table>
  <tr>
    <td align="center" width="50%">
      <img src="screenshots/launcher.png" alt="Noctalia launcher" width="100%"><br>
      <sub>Noctalia launcher</sub>
    </td>
    <td align="center" width="50%">
      <img src="screenshots/fastfetch.png" alt="fastfetch" width="100%"><br>
      <sub>fastfetch</sub>
    </td>
  </tr>
</table>

## What's inside

| Component | What it configures | Lands in |
|---|---|---|
| **Mango** | Keybinds, monitors, layout, window rules, autostart, colors | `~/.config/mango/` |
| **Noctalia** | Bar and shell settings, avatar | `~/.local/state/noctalia/`, `~/pfp/` |
| **Fish** | Shell config, greeting, prompt, PATH | `~/.config/fish/` |
| **Fastfetch** | System info themes | `~/.config/fastfetch/` |
| **Sounds** | Custom button sound (`idk.wav`) | `~/.local/share/sounds/` |
| **Wallpaper** *(optional)* | Wallhaven wallpaper | `~/Pictures/Wallpapers/` |

## Repo layout

```
my-dotfiles/
├── install.sh          interactive installer / uninstaller
├── mango/              window manager: config.conf, noctalia.conf, cfg/
├── noctalia/           shell settings and avatar
├── fish/               fish shell config
├── fastfetch/          fastfetch themes and logos
├── sounds/             custom button sound
├── wallpapers/         wallpaper (optional)
├── assets/             README banner
└── screenshots/        screenshots used in this README
```

## Install

```bash
git clone https://github.com/marcdoe321-ui/my-dotfiles ~/my-dotfiles
cd ~/my-dotfiles
bash install.sh
```

The installer shows a menu where you can see, for each component, which files go where, whether they are new, already linked or would be backed up, and which dependencies are installed or missing. When it finishes, it shows a progress bar and a summary of what was linked and what is missing.

```
                  _     _    __ _ _
 _ __ _  _ ___ __| |___| |_ / _(_) |___ ___
| '  \ || |___/ _` / _ \  _|  _| | / -_|_-<
|_|_|_\_, |   \__,_\___/\__|_| |_|_\___/__/
      |__/
 Mango · Noctalia · fish · fastfetch

╭─ Components ──────────────────────────────────────
│ ▸ ◉ Mango        ↻ will back up
│   ◉ Noctalia     + new
│   ◉ Fish         ✓ up to date
│   ◉ Fastfetch    + new
│   ◉ Sounds       + new
│   ○ Wallpaper    + new
╰───────────────────────────────────────────────────
╭─ Mango ───────────────────────────────────────────
│ Files
│   ↻ config.conf → ~/.config/mango/config.conf  (exists, will be backed up)
│   + cfg → ~/.config/mango/cfg  (new)
│
│ Dependencies
│   ✓ mango
│   ✗ noctalia (not found)
╰───────────────────────────────────────────────────
```

| Key | Action |
|---|---|
| ↑ / ↓ | Move |
| Space | Tick / untick |
| `a` / `n` | Select all / none |
| `u` | Switch between install and uninstall mode |
| `e` | Change the username used in config paths |
| Enter | Install |
| `q` | Quit |

### Options

| Flag | What it does |
|---|---|
| `--dry-run` | Show what would happen without changing anything |
| `--all` | Skip the menu and install everything ticked by default |
| `--uninstall` | Start in uninstall mode (add `--all` to skip the menu) |
| `--user NAME` | Use another username in config paths (default: the user running the installer) |
| `--help` | Show usage |

## Uninstall

Press `u` in the menu (or run `bash install.sh --uninstall`) to switch to uninstall mode. For each ticked component the installer:

1. removes the symlink it created,
2. copies back the newest saved version from `~/.dotfiles_backup/`, if there is one,
3. leaves everything else alone. Files that aren't links to this repo are never touched, and your backups are kept.

After uninstalling you can safely delete this folder. Use `--dry-run` first to preview.

## How it works

- Files are **symlinked** from this repo into your home folder, so editing a config in `~/.config` edits the repo directly. Commit and push to save your changes.
- Anything already in the way is **moved to `~/.dotfiles_backup/<timestamp>/`** first. Nothing is deleted.
- Running the installer again is safe: links that are already correct are left alone, and old links into this repo (for example after a folder reorganisation) are replaced without making a backup.
- Keep this folder around after installing, because the symlinks point back to it.

## Dependencies

Install these with your package manager (the installer tells you which are missing):

| Needed for | Programs |
|---|---|
| Mango | `mango`, `noctalia` |
| Noctalia | `noctalia` |
| Fish | `fish`, `starship`, rustup/cargo (`~/.cargo/env.fish`), CachyOS fish config |
| Fastfetch | `fastfetch` |
| Sounds | the button plugin (install it from Noctalia; only the sound file is in this repo) |

## Notes

- A few files contain paths with my username (`/home/tehan/...`): `fish/config.fish`, `fish/fish_variables` and `noctalia/settings.toml`. When you install as a different user, the installer writes a copy of those files with the path rewritten (for example `/home/bob/...`) and links to the copy, so the repo itself is never changed. The header shows `User: ... (✎ paths /home/tehan → /home/you)`. Press `e` or use `--user NAME` to pick another name.
- Rewritten files are copies in `~/.local/share/my-dotfiles-rendered/`, so edits made there don't reach the repo. Edit the repo version and run the installer again to refresh them. Uninstalling removes the copies.
- `noctalia.conf` is generated by Noctalia, so it may change on its own. Check `git status` after changing your theme.
- My fish setup was built on CachyOS and sources its fish config. On other distros, remove that line from `fish/config.fish`.

## License

[MIT](LICENSE)
