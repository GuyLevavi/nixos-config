# CLAUDE.md

Guidance for agents working in this repo. Design rationale lives in
`README.md` — read it before structural changes.

## Commands

```fish
rb              # cd /etc/nixos && git add -A && sudo nixos-rebuild switch --flake /etc/nixos#(hostname)
update          # nix flake update && rb
hyprctl reload  # apply hypr/*.lua changes without logging out or rebuilding
```

```bash
sudo nixos-rebuild switch --flake /etc/nixos#gpubox --show-trace  # debug a failed rebuild
sudo nixos-rebuild switch --rollback
sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
```

## Comments

- Explain **why**, never what. One line is the budget; two for a real trap.
- Keep only comments that prevent a plausible mistake: constraints, footguns,
  cross-file coupling, non-obvious external facts.
- No history, measurements, or alternatives considered. Git log is the archive.
- Design rationale belongs in `README.md`, not in code.
- Prefer deleting a comment over rewriting it.

## Layout

```
flake.nix                       # inputs, mkHost, the NixOS hosts, the phone
bootstrap.sh                    # first-time setup of any host, via `nix run`; on the phone only bash + coreutils + nix exist
hosts/                          # per-machine settings; hardware-configuration.nix is generated, don't edit
modules/core.nix                # boot, nix settings, locale, user (bash login shell)
modules/desktop.nix             # hyprland+uwsm, greetd, pipewire, fonts, podman, noctalia (system)
modules/laptop.nix              # power, lid, bluetooth, touchpad, firmware — cpubox + gpubox only
hosts/phone/                    # nix-on-droid (aarch64, proot): no NixOS modules apply
home/phone.nix                  # the phone's home/default.nix: shell.nix + agents.nix + CLI tools, repo at ~/nixos-config
home/default.nix                # ownership rule (Noctalia vs Nix), out-of-store symlinks for live files
home/noctalia.nix               # the shell (user service) + zed/tmux/nvim/opencode palette sync
home/shell.nix                  # bash->fish exec, starship/zoxide/atuin/fzf, git/delta/lazygit/gh
home/tmux.nix                   # workmux pkg/config, opencode + pi plugins, claude hooks; tmux.conf in tmux/
home/lsp.nix                    # shared language-server list (zed + nvim)
home/zed.nix                    # Zed editor config
home/neovim.nix                 # LazyVim bootstrap + nixpkgs plugin set + grammars; user config in nvim/
home/programs.nix               # terminal, core CLI, media tools
home/agents.nix                 # opencode 2, pi, Pi Roam — every host, so no desktop/systemd/path assumptions
home/apps.nix                   # obsidian + rclone Google Drive bisync, spotify
home/scripts.nix                # rb / update / screen-record / monitor-watch
hypr/                           # hyprland.lua + binds.lua (Lua config, 0.57+) — edited live, NOT in the nix store
nvim/                           # LazyVim lua/config + lua/plugins (live); no init.lua
tmux/                           # tmux.conf — edited live (palette.conf stays runtime)
opencode/                       # opencode.jsonc — edited live
pkgs/pi-roam/                   # Pi Roam from npm; in neither nixpkgs nor llm-agents
skills/                         # hand-rolled agent skills, symlinked into opencode + claude + pi
```

## Critical Patterns

### Desktop: Hyprland + Noctalia

`programs.hyprland` (`withUWSM = true`) + `programs.noctalia` (system) in
`modules/desktop.nix`; the Noctalia **user** service is enabled in
`home/noctalia.nix` (`systemd.enable = true`) — do not flip both on.

Geometry is one constant, 8: `gaps_out = 8` / `gaps_in = 4` in
`hypr/hyprland.lua`, mirrored by `margin_edge` / `padding` / `widget_spacing`
= 8 with `margin_ends = 0` in `home/noctalia.nix`. Change both sides together.
`margin_ends` and `padding` stack, so `margin_ends` must stay 0. Radii follow
the concentric rule (`outer = inner + gap`): windows/islands 8, workspace pills
2 (8 − 6 padding), screen corners 16.

Noctalia cannot match Hyprland's window shadows: `bar.default.shadow = true`
draws nothing under the islands and only hazes the windows below. Shadows stay
off, `contact_shadow` is a no-op.

Idle is Noctalia's (`[idle.behavior.*]`) and owns lock too; hypridle is gone.
There is deliberately no enabled suspend behavior — the machine stays reachable
unattended — with logind's lid-close suspend as the off-AC backstop.

`media` sits at the head of `end` because that lane is right-anchored: titles
grow leftward without shifting the island, unlike `start`.

`hypr/hyprland.lua` and `hypr/binds.lua` are symlinked out of the store from
`/etc/nixos/hypr/` (`home/default.nix`) — edit them and `hyprctl reload`.
Never `git checkout`/`reset` them while Hyprland runs: its config watcher
regenerates a stub over the live file. `require()` resolves in
`~/.config/hypr`, where two runtime-written modules live outside the repo:
`noctalia.lua` (theme colours) and `monitor-state.lua` (monitor-watch). Both
are `pcall`ed, and the literal `require("noctalia")` must stay in
`hyprland.lua` or Noctalia appends one through the symlink.

The same out-of-store pattern covers `nvim/`, `tmux/tmux.conf`,
`opencode/opencode.jsonc` and `skills/` (`home/default.nix`);
`~/.config/tmux/palette.conf` stays runtime-written. `programs.neovim` must
keep `sideloadInitLua = true` or home-manager writes its own `init.lua` over
the `nvim/` symlink.

### Theming: Noctalia owns it, not Nix

Palette switches write GTK/Qt/ghostty/btop/starship/Firefox files at runtime.
`gtk.enable`/`qt.enable` are `false` and Stylix is banned — home-manager must
never write those same files as read-only store symlinks. `programs.noctalia.settings`
seeds `config.toml`; the GUI's `~/.local/state/noctalia/settings.toml` overrides
per-key. btop is split: theme file runtime-owned, `btop.conf` Nix-owned with
`color_theme = "noctalia"` so the hook no-ops.

Zed/tmux/nvim/opencode have no Noctalia template. One hook script
(`noctalia-theme-sync`, `home/noctalia.nix`) rewrites the zed theme block,
`~/.config/tmux/palette.conf` (accent read from nvim's lualine normal mode via
headless nvim, so `sync_nvim` runs first; `primary` from `hypr/noctalia.lua` for
non-builtin palettes), `~/.local/state/nvim/theme.lua` (a
hand-tuned colorscheme plugin per builtin theme, from nixpkgs in
`home/neovim.nix`) and the opencode theme: a palette-derived custom theme
`~/.config/opencode/themes/noctalia.json` selected via `theme.name` in
`~/.config/opencode/cli.json` (runtime-owned; opencode 2 ignores `tui.json`). The zed/nvim theme-name map lives in one Nix table next to the script. A
`home.activation` entry re-runs it after
`zedSettingsActivation`, because `rb` re-seeds the zed block from Nix and
`started` doesn't fire on a live session. workmux's config, OpenCode status
plugin and Claude status hooks are Nix-owned in `home/tmux.nix` from the pinned
input. Claude writes `~/.claude/settings.json` at runtime, so an activation step
merges the hooks in, replacing only `workmux …` hook entries.

### Shell: bash (login) + fish (interactive)

`users.users.${username}.shell = pkgs.bash` (`modules/core.nix`) keeps POSIX
semantics for scripts/systemd/`bash -c`. `home/shell.nix` execs into fish on
interactive start unless the parent is fish (you typed it) or there is no tty
(Zed captures its env with `bash -l -i -c`; an unconditional exec eats the
command and worktrees lose their PATH). starship/zoxide/atuin/fzf use
home-manager's `enableFishIntegration`.
nushell is secondary: typed from fish, never a login shell, with the same
integrations; starship's `shell` module prints `nu` only there.

### Editors: Zed + Neovim + OpenCode

`home/lsp.nix` is the single language-server list: zed gets it via
`extraPackages`, nvim via `programs.neovim.extraPackages` (`home/neovim.nix`),
opencode 2 runs no language servers. zed's choosing
(basedpyright over pyright, nixd over nil, ruff formatter) is in its
`userSettings.languages`. Zed is the default editor (`zeditor -w`); nvim is the
terminal fallback: LazyVim with every plugin from nixpkgs (`home/neovim.nix`,
Mason off, nothing cloned) and user config in `nvim/lua/`. Its wrapper appends
`home/lsp.nix` to PATH, so a dev shell's zls/rust-analyzer win. Panels dock
right; `ctrl-b` toggles the right dock (there is no left dock for stock `ToggleLeftDock` to open). Extensions are
registry ids downloaded at runtime; removed ones are never uninstalled. With
`mutableUserSettings = true` activation deep-merges Nix over the live settings
(Nix wins per key; removed keys linger). Sign-in lives in gnome-keyring.

### Agents: opencode 2, pi, Pi Roam

`home/agents.nix` takes opencode and pi from the `llm-agents` input, so `update`
moves them with everything else; `pkgs/pi-roam` is bumped by hand. Pi Radius is
a hosted account, not a package: `pi auth login radius`, or Pi Roam's settings.
Pi Roam (`pi-roam`, port 8799) is an alpha whose agents run unsandboxed as you,
so nothing starts it.

### Adding packages

| What                            | Where                                                                                              |
| ------------------------------- | -------------------------------------------------------------------------------------------------- |
| User CLI app                    | `home.packages` in `home/programs.nix`                                                             |
| User GUI app                    | `home.packages` in `home/programs.nix` or `environment.systemPackages` in `modules/desktop.nix`    |
| System daemon / hardware driver | `modules/core.nix`, `modules/desktop.nix`, `modules/laptop.nix`, or the specific `hosts/<machine>/` |
| NVIDIA-specific                 | `hosts/gpubox/nvidia.nix` only                                                                     |

## Notes

- `home/shell.nix` and `home/agents.nix` also run on the phone: no desktop, systemd or
  `/etc/nixos` assumptions there
- `system.stateVersion` and `home.stateVersion` are `"25.05"` — **do not change**
- `cpubox` and `gpubox` import `modules/laptop.nix`; `oldbox` is an always-on
  desktop and must not (it masks sleep, and runs nouveau — see `README.md`)
- `gpubox` uses PRIME **sync** (dGPU always on, no `nvidia-offload` wrapper)
- Podman is enabled system-wide; activate per-session with
  `systemctl --user enable --now podman.socket`
- `home/apps.nix`'s rclone sync needs a one-time manual `rclone config` (remote
  `gdrive`) and a `--resync`; the unit is skipped, not failed, until then
- SSH is Tailscale's server, not `services.openssh`, which stays off; the phone
  only connects out, through Android's `nc` (`home/phone.nix`)
- `zramSwap` is on every host (gpubox has no swap device)
- The only opened port is **UDP 5353** (avahi/mDNS for driverless printing)
