# nix-on-droid, not NixOS: no systemd, no root, everything runs under proot.
{ inputs, pkgs, ... }:
{
  time.timeZone = "Asia/Jerusalem";

  nix = {
    # 2.35 finds no files under proot, so activation fails (nix-on-droid#553).
    package = pkgs.nixVersions.nix_2_34;
    extraOptions = ''
      experimental-features = nix-command flakes
    '';
    # `nix-shell -p` and `nix shell nixpkgs#…` use the locked nixpkgs; there are no channels.
    nixPath = [ "nixpkgs=${inputs.nixpkgs}" ];
    registry.nixpkgs.flake = inputs.nixpkgs;
    # Prebuilt pi (home/agents.nix); compiling Rust under proot is not realistic.
    substituters = [ "https://cache.numtide.com" ];
    trustedPublicKeys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
  };

  terminal.font = "${pkgs.nerd-fonts.jetbrains-mono}/share/fonts/truetype/NerdFonts/JetBrainsMono/JetBrainsMonoNerdFontMono-Regular.ttf";
  environment.motd = null;

  environment.etcBackupExtension = ".bak";
  home-manager = {
    useGlobalPkgs = true;
    # false makes home-manager create a `nix profile` manifest, which breaks later switches.
    useUserPackages = true;
    backupFileExtension = "hm-bak";
    extraSpecialArgs = { inherit inputs; };
    config = ../../home/phone.nix;
  };

  system.stateVersion = "24.05"; # nix-on-droid's own versioning; don't change
}
