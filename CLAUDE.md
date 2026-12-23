# CLAUDE.md

Guidance for agents working in this repo. `README.md` has the setup steps, who
owns which files, and the runtime traps — read it before structural changes.

## Commands

```bash
rb              # git add -A + nixos-rebuild switch for this host
update          # nix flake update, then rb
hyprctl reload  # apply hypr/*.lua without a rebuild
sudo nixos-rebuild switch --flake /etc/nixos#gpubox --show-trace  # debug a failed rebuild
sudo nixos-rebuild switch --rollback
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
flake.nix            # inputs, mkHost, the NixOS hosts, the phone
bootstrap.sh         # first-time setup of any host; a stock phone has only bash, coreutils and nix
hosts/<machine>/     # per-machine settings; hardware-configuration.nix is generated, don't edit
hosts/phone/         # nix-on-droid (aarch64, proot): no NixOS modules apply
modules/core.nix     # every NixOS host
modules/desktop.nix  # every NixOS host: Hyprland, login, audio, fonts, podman
modules/laptop.nix   # cpubox + gpubox only
home/default.nix     # NixOS hosts' home; links the live files and workmux's skills
home/phone.nix       # the phone's home: shell.nix + agents.nix + CLI tools
home/lsp.nix         # the one language-server list, shared by zed and nvim
home/*.nix           # one file per program or group
hypr/ nvim/ tmux/    # live config, symlinked out of the store
pkgs/pi-roam/        # packaged from npm, bumped by hand
```

New user packages go in `home/programs.nix`, NVIDIA-only ones in
`hosts/gpubox/nvidia.nix`, phone ones in `home/phone.nix`.

## Rules

- **Phone:** `home/shell.nix` and `home/agents.nix` also run there, so no
  desktop, systemd or `/etc/nixos` assumptions in them.
- **Do not change** `system.stateVersion` or `home.stateVersion`.
- **`oldbox` must not import `modules/laptop.nix`:** it is always on, with sleep
  masked.
- **Hyprland live files:** never `git checkout`/`reset` them while Hyprland runs;
  its watcher writes a stub over the file. The literal `require("noctalia")` must
  stay in `hypr/hyprland.lua`, or Noctalia appends one through the symlink.
- **Theming belongs to Noctalia at runtime.** No Stylix, and `gtk.enable` and
  `qt.enable` stay `false`: home-manager must not write the files Noctalia does.
  Zed and nvim are synced by a script in `home/noctalia.nix`; tmux and opencode
  follow the terminal's colours.
- **Noctalia runs as the user service** in `home/noctalia.nix`; don't also enable
  the system one in `modules/desktop.nix`.
- **Gaps and bar geometry are one constant, 8,** in both `hypr/hyprland.lua` and
  `home/noctalia.nix`. Change them together.
- **Idle never suspends**, on purpose: the machines stay reachable unattended.
- **bash is the login shell**; `home/shell.nix` execs fish for interactive use.
- **`programs.neovim.sideloadInitLua` stays `true`**, or home-manager writes an
  `init.lua` over the `nvim/` symlink. Plugins come from nixpkgs only.
- **Zed settings are deep-merged** over the live file: a key removed from Nix
  lingers there.
- **SSH is Tailscale's server**, not `services.openssh`, which stays off. The
  phone only connects out, through Android's `nc` (`home/phone.nix`).
- **Pi Roam** is never started automatically: its agents run unsandboxed as you.
