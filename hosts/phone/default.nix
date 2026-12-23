# nix-on-droid, not NixOS: no systemd, no root, everything runs under proot.
{ inputs, pkgs, ... }:
{
  time.timeZone = "Asia/Jerusalem";

  nix = {
    extraOptions = ''
      experimental-features = nix-command flakes
    '';
    # `nix-shell -p` and `nix shell nixpkgs#…` use the locked nixpkgs; there are no channels.
    nixPath = [ "nixpkgs=${inputs.nixpkgs}" ];
    registry.nixpkgs.flake = inputs.nixpkgs;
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
