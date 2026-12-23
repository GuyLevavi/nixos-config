{
  pkgs,
  username,
  hostName,
  ...
}:
{
  boot = {
    loader = {
      systemd-boot.enable = true;
      systemd-boot.configurationLimit = 10;
      efi.canTouchEfiVariables = true;
    };
    tmp.cleanOnBoot = true; # else /tmp persists
  };

  # Compressed in-RAM swap on every box: gpubox has none and cpubox's is a
  # slow partition, so a memory spike under Steam would OOM-kill rather than stall.
  zramSwap.enable = true;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
    trusted-users = [ username ];
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };
  nixpkgs.config.allowUnfree = true;

  networking.hostName = hostName;
  networking.networkmanager.enable = true;
  time.timeZone = "Asia/Jerusalem";

  # bash as login shell (POSIX for scripts/sudo/systemd); fish is layered on
  # in home/shell.nix.
  users.users.${username} = {
    isNormalUser = true;
    description = username;
    shell = pkgs.bash;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
  };

  environment.systemPackages = with pkgs; [
    vim # the only editor root has; nvim is per-user
    wget
    pciutils
    usbutils
  ];

  programs.nano.enable = false; # on by default
  documentation.nixos.enable = false; # offline manual; man pages stay

  programs.git.enable = true; # `nixos-rebuild --flake` needs git to see the repo

  # Tailscale's own SSH server (README "SSH"): no sshd, keys or open port.
  # Set only when tailscaled starts; `tailscale up` without --ssh drops it until then.
  services.tailscale = {
    enable = true;
    extraSetFlags = [ "--ssh" ];
  };
}
