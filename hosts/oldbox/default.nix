{ username, ... }:
{
  imports = [
    ./hardware-configuration.nix
    ../../modules/core.nix
    ../../modules/desktop.nix
  ];

  # No NVIDIA driver on purpose: Kepler's last one (470) has no GBM, so Hyprland
  # can't start on it. In-tree nouveau covers every GTX 7xx (README).

  # Always on: mask sleep so no idle rule, menu or app can take it offline.
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  # User services start at boot, so a power cut doesn't leave them waiting for a login.
  users.users.${username}.linger = true;

  # Wake-on-LAN by magic packet (0x40), on any wired port. Set through
  # NetworkManager because it owns the link; the firmware must allow it too.
  networking.networkmanager.settings.connection-wake-on-lan = {
    match-device = "type:ethernet";
    "ethernet.wake-on-lan" = 64;
  };

  system.stateVersion = "25.05"; # install-time pin, never bump
}
