# nixos

Two laptops and a desktop, one repo: Hyprland + Noctalia on NixOS unstable, at `/etc/nixos`.

| host     | graphics                                     |
| -------- | -------------------------------------------- |
| `cpubox` | integrated only                              |
| `gpubox` | iGPU + NVIDIA, PRIME sync (Steam lives here) |
| `oldbox` | GTX 7xx on nouveau; desktop, always on       |

## Bootstrap

```sh
cd /etc/nixos && git add -A    # untracked files are invisible to a flake build
sudo nixos-rebuild switch --flake .#cpubox    # or .#gpubox, .#oldbox
```

Afterwards `rb` rebuilds and `update` bumps inputs first.

### oldbox

Always on: sleep is masked, user services linger, and Wake-on-LAN is armed on
every wired port. Before its first switch:

1. Install in UEFI mode (systemd-boot), then replace the placeholder:
   `nixos-generate-config --show-hardware-config > hosts/oldbox/hardware-configuration.nix`
2. In the firmware, enable Wake-on-LAN (often "Power on by PCI-E"), disable
   ErP/deep sleep, and set "restore on AC power loss" to on. Nix can't set these.
3. From another machine on the LAN: `nix run nixpkgs#wakeonlan -- <MAC>`.

It runs nouveau, not NVIDIA's driver. Most GTX 7xx cards are Kepler, whose last
driver (470) predates GBM, so Hyprland can't run on it. The exceptions are the
Maxwell 745, 750 and 750 Ti: those can use `nvidiaPackages.legacy_580` with
`open = false` for full clocks. Current drivers support neither.

## Who owns what

- **Nix**: packages, services, drivers, users, and every config file you don't
  edit at runtime.
- **Noctalia**: the theme. A palette switch (`SUPER+T`) rewrites GTK/Qt,
  ghostty, btop, starship and Firefox colours at runtime, so Stylix is banned
  and `gtk.enable`/`qt.enable` stay `false`. A hook in `home/noctalia.nix`
  syncs Zed, Neovim, tmux and OpenCode, which have no Noctalia template.
- **You**: `hypr/`, `nvim/`, `tmux/`, `opencode/`, `skills/` — symlinked out of
  the store, so edits need no rebuild (`hyprctl reload`, tmux `prefix R`).
  Neovim plugins are the exception: all come from nixpkgs, so a new one is a
  Nix change.

Zed's `settings.json` is co-owned: every `rb` deep-merges Nix over it.

## Things that will bite you

- **Never `git checkout`/`reset`/`clean` `hypr/hyprland.lua` while Hyprland
  runs** — its watcher writes a stub over the file. Restore it, then
  `hyprctl reload`.
- **Do not enable TLP.** It conflicts with power-profiles-daemon, which
  Noctalia's power widget drives.
- **Firefox theming** needs `toolkit.legacyUserProfileCustomizations.stylesheets
  = true` in `about:config`, or it fails silently.
- **Noctalia follows nixpkgs.** A bump can rename config keys (build fails) or
  IPC verbs in `hypr/binds.lua` (fails only at runtime).
- **`open = true`** in `hosts/gpubox/nvidia.nix` needs Turing or newer (the
  RTX 4060 is Ada).

Dropping Noctalia touches only `home/noctalia.nix`, `programs.noctalia` in
`modules/desktop.nix`, and the `noctalia msg` lines in `hypr/binds.lua`.
