#!/usr/bin/env bash
# First-time setup of any host; safe to re-run. Usage: bootstrap.sh [host]
# A stock phone has only bash, coreutils and nix: no grep, sed or git.
set -euo pipefail

url=https://github.com/GuyLevavi/nixos-config
src=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
export NIX_CONFIG="extra-experimental-features = nix-command flakes"

say() { printf '\n==> %s\n' "$*"; }
die() {
  printf '\nerror: %s\n' "$*" >&2
  exit 1
}

# Also needed on PATH by nix itself, to read the checkout.
need_git() {
  command -v git >/dev/null && return
  say "Fetching git"
  # 24.05, because newer builds don't start under the phone's original proot.
  local git
  git=$(nix build --no-link --print-out-paths github:NixOS/nixpkgs/nixos-24.05#git^out)
  export PATH="$git/bin:$PATH"
}

sync_repo() {
  if [ -e "$1/.git" ]; then
    say "Updating $1"
    git -C "$1" pull --ff-only || die "$1 can't be fast-forwarded; sort that out, then run this again."
  else
    say "Cloning into $1"
    git clone "$url" "$1"
  fi
}

phone() {
  local repo=$HOME/nixos-config wanted proot substituters keys new installed
  need_git
  sync_repo "$repo"

  say "Evaluating the phone config (slow the first time)"
  # Read from the config, so an input bump can't leave a stale proot or key here.
  # shellcheck disable=SC2016
  wanted=$(nix eval --raw --impure "$repo#nixOnDroidConfigurations.phone.config" --apply \
    'c: "${c.environment.files.prootStatic}\n${toString c.nix.substituters}\n${toString c.nix.trustedPublicKeys}\n"')
  { read -r proot && read -r substituters && read -r keys; } <<<"$wanted"

  # The released app's proot can't run glibc 2.42+, which the config is built on.
  nix build --no-link "$proot"
  new=$(sha256sum <"$proot/bin/proot-static")
  installed=$(sha256sum </bin/proot-static)
  if [ "$new" != "$installed" ]; then
    # The app's login script moves it into place, but only when no session is open.
    cp "$proot/bin/proot-static" /bin/.proot-static.tmp
    chmod u+wx /bin/.proot-static.tmp
    mv -f /bin/.proot-static.tmp /bin/.proot-static.new
    say "Halfway: close every session so the app exits, reopen it, and run the same command again."
    return
  fi

  say "Switching"
  nix-on-droid switch --flake "$repo#phone" \
    --option extra-substituters "$substituters" \
    --option extra-trusted-public-keys "$keys"
  say "Done. Close every session and reopen the app; from now on it is 'git pull' and 'rb'."
}

pick_host() {
  local hosts=() dir
  for dir in "$src"/hosts/*/; do
    dir=$(basename "$dir")
    [ "$dir" = phone ] || hosts+=("$dir")
  done

  host=${1:-$(uname -n)}
  while [[ " ${hosts[*]} " != *" $host "* ]]; do
    [ $# -eq 0 ] || die "unknown host '$1'; pick one of: ${hosts[*]}"
    read -rp "Which host is this (${hosts[*]})? " host || die "pass the host as an argument"
  done
}

box() {
  local host user=gl repo=/etc/nixos shadow uuid hardware backup
  [ -e /etc/NIXOS ] || die "this is neither NixOS nor Nix-on-Droid."
  case $(findmnt -no FSTYPE /) in
    tmpfs | overlay) die "this is the installer. Install NixOS and boot into it first." ;;
  esac
  [ -d /sys/firmware/efi ] || die "booted in legacy BIOS mode; this config needs a UEFI install."
  pick_host "$@"

  # Without a password here, the first boot has no account that can log in: the
  # installer's own user is removed unless it has this name.
  id "$user" >/dev/null 2>&1 || sudo useradd --create-home "$user"
  shadow=$(sudo getent shadow "$user")
  if [[ $shadow != "$user:\$"* ]]; then
    say "Choose a password for $user"
    sudo passwd "$user"
  fi

  need_git
  if [ -e "$repo" ] && [ ! -e "$repo/.git" ]; then
    backup=$repo.bak-$(date +%s)
    say "Moving the old $repo to $backup"
    sudo mv "$repo" "$backup"
  fi
  sudo mkdir -p "$repo"
  sudo chown -R "$(id -u)" "$repo" # git refuses a checkout owned by someone else
  sync_repo "$repo"

  hardware=hosts/$host/hardware-configuration.nix
  uuid=$(findmnt -no UUID /)
  if [ -z "$uuid" ] || [[ $(<"$repo/$hardware") != *"$uuid"* ]]; then
    say "Generating $hardware for this machine"
    nixos-generate-config --show-hardware-config >"$repo/$hardware.tmp"
    mv "$repo/$hardware.tmp" "$repo/$hardware"
    git -C "$repo" add "$hardware"
  fi

  # boot, not switch: stopping the installer's desktop would kill this terminal.
  say "Building $host"
  sudo env PATH="$PATH" nixos-rebuild boot --install-bootloader --flake "$repo#$host"
  sudo chown -R "$user:users" "$repo"

  say "Done. Reboot and log in as $user; from now on it is 'rb'."
  if ! git -c safe.directory="$repo" -C "$repo" diff --cached --quiet; then
    echo "Then commit and push $hardware, which now describes this machine."
  fi
}

if command -v nix-on-droid >/dev/null; then
  phone
else
  box "$@"
fi
