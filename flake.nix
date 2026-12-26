{
  description = "euank nix dotfile flakes";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-nixos-unstable-small.url = "github:NixOS/nixpkgs/nixos-unstable-small";
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # https://github.com/NixOS/nixpkgs/pull/479716
    nixpkgs-anki-draw.url = "github:euank/nixpkgs/anki-draw-2026-01-14";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    home-manager.url = "github:nix-community/home-manager";
    ekverlay.url = "github:euank/nixek-overlay";
    nixek.url = "github:nixek-systems/pkgs";
    mvn2nix.url = "github:fzakaria/mvn2nix";
    # gradle2nix.url = "github:tadfisher/gradle2nix";
    # dwarffs.url = "github:edolstra/dwarffs";

    niri = {
      url = "github:epireyn/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    noctalia = {
      url = "github:noctalia-dev/noctalia";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Keep the upstream nixpkgs pin for Rex Rune's binary cache.
    rex-rune.url = "github:shuv1337/rex-rune/v0.23.1";

    # Magic unimportable things
    ngrok-dev.url = "path:/home/esk/nix-ngrok-dev";
    secrets.url = "path:/home/esk/dev/nix-secrets";
  };

  nixConfig = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
  };

  outputs =
    {
      self,
      nixpkgs,
      mvn2nix,
      nixek,
      ekverlay,
      ...
    }@inputs:
    let
      inherit (self) outputs;
      system = "x86_64-linux";
      ankiPkgs = inputs.nixpkgs-nixos-unstable-small.legacyPackages.${system}.extend (
        final: prev: {
          anki = final.callPackage "${
            prev.applyPatches {
              name = "anki-package-patched";
              src = inputs.nixpkgs-nixos-unstable-small + "/pkgs/by-name/an/anki";
              patches = [ ./patches/anki-meteorjson.patch ];
            }
          }/package.nix" { };
        }
      );
      pkgs = import nixpkgs {
        inherit system;
        overlays = [
          ekverlay.overlays.default
          nixek.overlay
          inputs.niri.overlays.niri
          (
            final: prev:
            {
              niri = final.niri-unstable;
              noctalia = inputs.noctalia.packages."${system}".default;
              rex-rune = inputs.rex-rune.packages."${system}".default;

              inherit (inputs.llm-agents.packages."${system}")
                claude-code
                # codex # temporary, waiting on https://github.com/numtide/llm-agents.nix/pull/12320
                happy-coder
                herdr
                herdr-app
                herdr-core
                pi
                ;

              inherit (inputs.nixpkgs-nixos-unstable-small.legacyPackages."${system}")
                waypipe
                fcitx5-mozc
                ;
              inherit (ankiPkgs) anki;

              mvn2nix = mvn2nix.defaultPackage.x86_64-linux;
              anthropic-cli = import ./pkgs/anthropic-cli.nix { pkgs = final; };
              rf = import ./pkgs/rf.nix { pkgs = final; };
              linear-cli = import ./pkgs/linear-cli.nix { pkgs = final; };
              prospero = import ./pkgs/prospero.nix { pkgs = final; };
              python3 = prev.python3.override {
                packageOverrides = import ./pkgs/python-package-overrides.nix {
                  inherit final inputs;
                };
              };
              python3Packages = final.python3.pkgs;
              llm = import ./pkgs/llm.nix {
                llmBase = final.python3.pkgs.llm;
                pkgs = final;
              };

              ankiAddons = prev.ankiAddons // {
                inherit (inputs.nixpkgs-anki-draw.legacyPackages."${system}".ankiAddons) anki-draw;
              };
            }
            // (import ./pkgs/scripts.nix { pkgs = final; })
          )
        ];
        config = {
          allowUnfree = true;
          permittedInsecurePackages = [
            # temporarily, https://github.com/NixOS/nixpkgs/issues/429268
            "libsoup-2.74.3"
          ];
        };
      };
    in
    {
      inherit pkgs;

      formatter.x86_64-linux = pkgs.nixfmt-tree;

      nixosConfigurations = {
        Enkidudu = nixpkgs.lib.nixosSystem {
          inherit pkgs system;
          specialArgs = {
            inherit inputs;
          };
          modules = [
            inputs.niri.nixosModules.niri
            ./enkidudu/configuration.nix
          ];
        };
        demerzel = nixpkgs.lib.nixosSystem {
          inherit pkgs system;
          specialArgs = {
            inherit inputs;
          };
          modules = [
            inputs.niri.nixosModules.niri
            ./demerzel/configuration.nix
          ];
        };
      };

      homeConfigurations = {
        euan = inputs.home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = { inherit inputs pkgs; };
          modules = [
            (
              { ... }:
              {
                home.username = "euan";
                home.homeDirectory = "/home/euan";
              }
            )
            ./shared/home.nix
          ];
        };
        esk = inputs.home-manager.lib.homeManagerConfiguration {
          inherit pkgs;
          extraSpecialArgs = { inherit inputs pkgs; };
          modules = [
            (
              { ... }:
              {
                home.username = "esk";
                home.homeDirectory = "/home/esk";
              }
            )
            ./shared/home.nix
            ./esk/home.nix
          ];
        };
      };

      # nix-flake-update is an update script for updating the subset of flake
      # inputs that are available publicly.
      # It filters out specific inputs that aren't always present
      nix-flake-update =
        with pkgs;
        let
          pubInputs = lib.subtractLists [
            "self"
            "ngrok-dev"
            "ngrok-dev2"
            "secrets"
          ] (lib.attrNames inputs);
        in
        pkgs.writeShellScriptBin "nix-flake-update" ''
          export PATH=$PATH:${pkgs.nix}/bin
          set -x
          nix flake update ${lib.strings.concatStringsSep " " pubInputs}
          set +x
        '';
    };
}
