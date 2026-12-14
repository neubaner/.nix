{
  description = "My NixOS Setup";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";

    nixpkgs-unstable.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

    nixos-wsl = {
      url = "github:nix-community/NixOS-WSL";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    jujutsu = {
      url = "github:jj-vcs/jj/v0.48.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    catppuccin = {
      url = "github:catppuccin/nix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      ...
    }@inputs:
    let
      overlays = [
        # The jj overlay does not select the required rust toolchain to build jj
        # inputs.jujutsu.overlays.default
        (final: prev: {
          jujutsu = inputs.jujutsu.packages.${final.stdenv.hostPlatform.system}.default;
        })
        (import ./overlays/iosevka.nix)
        (
          final: prev:
          let
            unstable = import inputs.nixpkgs-unstable {
              inherit (prev.stdenv.hostPlatform) system;
              inherit (prev) config;
            };
          in
          {
            inherit (unstable) opencode godot claude-code;
          }
        )
      ];
      mkHost = import ./lib/mkHost.nix { inherit overlays inputs nixpkgs; };
    in
    {
      packages.x86_64-linux.hyperv-home-vhdx =
        (self.nixosConfigurations.hyperv-home.extendModules {
          modules = [ ./hosts/hyperv-home-image.nix ];
        }).config.system.build.vhdx;

      nixosConfigurations.work = mkHost "wsl-work" {
        system = "x86_64-linux";
        user = "neubaner";
        hmProfile = "work";
        wsl = true;
      };

      nixosConfigurations.home = mkHost "wsl-home" {
        system = "x86_64-linux";
        user = "neubaner";
        userProfile = "gamedev";
        wsl = true;
      };

      nixosConfigurations.hyperv-home = mkHost "hyperv-home" {
        system = "x86_64-linux";
        user = "neubaner";
        userProfile = "gamedev";
      };
    };
}
