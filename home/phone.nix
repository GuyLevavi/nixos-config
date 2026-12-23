# The phone's counterpart of home/default.nix: terminal tools only.
{ config, pkgs, ... }:
let
  repo = "${config.home.homeDirectory}/nixos-config";

  rb = pkgs.writeShellScriptBin "rb" ''
    set -euo pipefail
    cd ${repo}
    git add -A  # untracked files are invisible to a flake build
    nix-on-droid switch --flake "${repo}#phone" "$@"
  '';
in
{
  imports = [
    ./agents.nix
    ./shell.nix
  ];

  home.stateVersion = "25.05";

  xdg.configFile."tmux/tmux.conf".source =
    config.lib.file.mkOutOfStoreSymlink "${repo}/tmux/tmux.conf";

  programs = {
    bat.enable = true;
    eza = {
      enable = true;
      icons = "auto";
      git = true;
      extraOptions = [ "--group-directories-first" ];
    };
    ripgrep.enable = true;
    # Plain neovim: home/neovim.nix brings every language server and grammar.
    neovim = {
      enable = true;
      defaultEditor = true;
      viAlias = true;
      vimAlias = true;
      withRuby = false;
      withPython3 = false;
    };

    # Tailnet names resolve only in Android's resolver, which nix programs bypass
    # (nix-on-droid pins resolv.conf to 1.1.1.1), so Android's nc connects.
    ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings."cpubox gpubox oldbox" = {
        User = "gl";
        ProxyCommand = "/system/bin/nc %h %p";
      };
    };

    # These, and the manual below, build on the phone itself and are slow under proot.
    fish.generateCompletions = false;
    man.generateCaches = false;
  };
  manual.manpages.enable = false;

  home.packages = with pkgs; [
    rb
    tmux
    openssh
    curl
    fd
    jq
    dust
    yazi
    unzip
    # nix-on-droid's base system has none of these
    diffutils
    findutils
    gawk
    gnugrep
    gnused
    gnutar
    gzip
    ncurses
    procps
    which
  ];
}
