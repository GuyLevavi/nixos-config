{
  description = "cpubox / gpubox / oldbox - Hyprland + Noctalia on NixOS; phone - nix-on-droid";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Package, global config and OpenCode plugin come from here (home/tmux.nix).
    workmux = {
      url = "github:raine/workmux";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Repackages Anthropic's official Linux .deb; not in nixpkgs.
    claude-desktop = {
      url = "github:aaddrick/claude-desktop-debian";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # opencode 2 and pi, bumped daily (home/agents.nix). No nixpkgs follows:
    # that would miss their binary cache, which the ARM hosts lean on.
    llm-agents.url = "github:numtide/llm-agents.nix";

    # master, not a release branch: only its proot runs glibc 2.42+ binaries.
    nix-on-droid = {
      url = "github:nix-community/nix-on-droid";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }@inputs:
    let
      system = "x86_64-linux";
      username = "gl";

      mkHost =
        hostName:
        nixpkgs.lib.nixosSystem {
          inherit system;
          # exposes inputs/username/hostName as module arguments
          specialArgs = { inherit inputs username hostName; };
          modules = [
            ./hosts/${hostName}
            home-manager.nixosModules.home-manager
            {
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                backupFileExtension = "hm-bak";
                extraSpecialArgs = { inherit inputs username hostName; };
                users.${username} = import ./home;
              };
            }
          ];
        };
    in
    {
      nixosConfigurations = {
        cpubox = mkHost "cpubox";
        gpubox = mkHost "gpubox";
        oldbox = mkHost "oldbox";
      };

      # `nix run github:GuyLevavi/nixos-config`. A bare script, not a package: the
      # phone can't run anything from this nixpkgs until the script replaces proot.
      apps = nixpkgs.lib.genAttrs [ system "aarch64-linux" ] (_: {
        default = {
          type = "app";
          program = "${inputs.self}/bootstrap.sh";
        };
      });

      nixOnDroidConfigurations.phone = inputs.nix-on-droid.lib.nixOnDroidConfiguration {
        pkgs = import nixpkgs {
          system = "aarch64-linux";
          config.allowUnfree = true;
          overlays = [ inputs.nix-on-droid.overlays.default ];
        };
        extraSpecialArgs = { inherit inputs; };
        modules = [ ./hosts/phone ];
      };
    };
}
