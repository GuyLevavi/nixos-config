# nixos

Two laptops and a desktop, one repo: Hyprland + Noctalia on NixOS unstable, at `/etc/nixos`.
Plus an Android phone on nix-on-droid, which gets the terminal half.

| host     | graphics                                     |
| -------- | -------------------------------------------- |
| `cpubox` | integrated only                              |
| `gpubox` | iGPU + NVIDIA, PRIME sync (Steam lives here) |
| `oldbox` | GTX 970; desktop, always on                  |
| `phone`  | none: terminal only, not NixOS               |

## Bootstrap

One command on any host, on a fresh NixOS install or in the Nix-on-Droid app
(for the NixOS installer, see below):

```sh
nix --extra-experimental-features 'nix-command flakes' run github:GuyLevavi/nixos-config
```

It is `bootstrap.sh`, which also runs from a clone, and is safe to run again.

**On a box** it asks which host this is and for a password for `gl`, clones to
`/etc/nixos` (keeping the old directory as a backup), regenerates
`hardware-configuration.nix` if the committed one is for another disk, and
builds. Then reboot, and commit the hardware file if it changed. The first boot removes the installer's own
user unless it is called `gl`; its home directory stays.

**In the NixOS installer** (minimal is enough, booted from the stick's `UEFI:`
entry, with network) it installs from scratch:

```sh
git clone https://github.com/GuyLevavi/nixos-config
nixos-config/bootstrap.sh oldbox
```

It asks for a password for `gl` and which disk to erase, then needs nothing
more. It never offers USB disks. If it fails after erasing, run it again and it
carries on.

**On the phone** it stops halfway: close every session so the app exits, reopen
it, and run the command again. The released app's proot breaks on glibc 2.42+,
and its replacement only takes effect on a restart. When it finishes, restart
the app once more. Inputs are bumped from a laptop; `nix-on-droid rollback`
undoes a switch.

Afterwards `rb` rebuilds, and on the boxes `update` bumps inputs first.

### oldbox

Always on: sleep is masked, user services linger, and Wake-on-LAN is armed on
every wired port. In the firmware, enable Wake-on-LAN (often "Power on by
PCI-E"), disable ErP/deep sleep, and set "restore on AC power loss" to on. Nix
can't set these. To wake it from another machine on the LAN:
`nix run nixpkgs#wakeonlan -- <MAC>`.

opencode's server starts at boot there, so the paired phone app can reconnect
without anyone logging in.

Its driver is pinned to the 580 legacy branch, the last one for the GTX 970.
Don't move it to the default driver: newer branches don't support the card.

## Who owns what

- **Nix**: packages, services, drivers, users, and every config file you don't
  edit at runtime.
- **Noctalia**: the theme. A palette switch (`SUPER+T`) rewrites GTK/Qt,
  ghostty, btop, starship and Firefox colours at runtime, so Stylix is banned
  and `gtk.enable`/`qt.enable` stay `false`. A hook in `home/noctalia.nix`
  syncs Neovim, which has no Noctalia template; tmux and OpenCode
  follow the terminal's colours.
- **You**: `hypr/`, `nvim/`, `tmux/` — symlinked out of the store, so edits need
  no rebuild (`hyprctl reload`, tmux `prefix R`). Neovim plugins are the
  exception: all come from nixpkgs, so a new one is a Nix change.

## SSH

`ssh cpubox`, `ssh gpubox` or `ssh oldbox` works from any box and the phone, on
any network. It runs over Tailscale, whose own SSH server lets in only devices
signed in to your account: no keys to copy, no sshd, no port open to the LAN or
internet. Once per device, signing in to the same account:

- **Box**: `sudo tailscale up --ssh`, then open the link it prints. Leaving out
  `--ssh` turns the SSH server off until the next boot.
- **Phone**: install the Tailscale Android app, sign in, and leave its VPN and
  "Use Tailscale DNS" on.

Then, in the [admin console](https://login.tailscale.com/admin/machines),
disable key expiry for `oldbox`, or it drops off after 180 days until someone
signs in at its keyboard. By default Tailscale asks you to confirm in a browser
every 12 hours; change `check` to `accept` in the policy's `ssh` section to stop
that.

A sleeping laptop can't be reached. The phone only connects out. Tailscale lets
your own devices past the firewall, so anything listening on all interfaces is
reachable from them too.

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
- **Never `nix profile install` on the phone.** It creates a profile manifest that
  makes later `nix-on-droid switch` runs fail; add packages to `home/phone.nix`.
