{
  config,
  inputs,
  username,
  ...
}:
let
  # Live files: symlinked to the working tree, so edits need no rebuild. Targets
  # must be absolute strings — a path literal would copy into the store instead.
  live = path: config.lib.file.mkOutOfStoreSymlink "/etc/nixos/${path}";

  # From the same pinned revision as the workmux CLI, so the two never skew.
  workmuxSkills =
    prefix:
    builtins.listToAttrs (map (name: {
      name = "${prefix}/${name}";
      value.source = "${inputs.workmux}/skills/${name}";
    }) [
      "coordinator"
      "merge"
      "workmux"
      "worktree"
    ]);
in
{
  imports = [
    ./agents.nix
    ./noctalia.nix
    ./programs.nix
    ./shell.nix
    ./tmux.nix
    ./zed.nix
    ./neovim.nix
    ./apps.nix
    ./scripts.nix
  ];

  home = {
    inherit username;
    homeDirectory = "/home/${username}";
    stateVersion = "25.05";
  };

  # Noctalia rewrites GTK/Qt/terminal/Firefox colours at runtime, so no Stylix
  # and gtk/qt stay disabled (README "Who owns what"); the cursor is ours.
  gtk.enable = false;
  qt.enable = false;

  xdg = {
    configFile = {
      "hypr/hyprland.lua".source = live "hypr/hyprland.lua";
      "hypr/binds.lua".source = live "hypr/binds.lua";
      "nvim".source = live "nvim";
      "tmux/tmux.conf".source = live "tmux/tmux.conf";
    } // workmuxSkills "opencode/skills";

    userDirs = {
      enable = true;
      createDirectories = true;
      setSessionVariables = true; # keep pre-25.05 behaviour (export XDG_*_DIR)
    };
  };

  home.file = workmuxSkills ".claude/skills" // workmuxSkills ".pi/agent/skills";
}
