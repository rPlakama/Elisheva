{
  description = "Declarating... Imperative hardware...";

  inputs = {
    noctalia = {
      url = "github:noctalia-dev/noctalia-shell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    noctalia-greeter = {
      url = "github:noctalia-dev/noctalia-greeter";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    quickshell = {
      url = "git+https://git.outfoxxed.me/outfoxxed/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-craftapps = {
      url = "github:olafkfreund/nix-craftapps";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zapfast.url = "github:crmne/zapfast";
    llm-agents.url = "github:numtide/llm-agents.nix";
    helium-browser.url = "github:schembriaiden/helium-browser-nix-flake";
    llama-cpp.url = "github:ggml-org/llama.cpp";

    hjem = {
      url = "github:feel-co/hjem";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pollen.url = "github:noctalia-dev/pollen";
    pollen.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-master.url = "github:NixOS/nixpkgs/master";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/26.05"; # Latest stable

    chaotic.url = "github:chaotic-cx/nyx/nyxpkgs-unstable";
    preservation.url = "github:nix-community/preservation";

    twatch.url = "git+https://git.moontier.online/rPlakama/twatch";
    musika.url = "git+https://git.moontier.online/rPlakama/musika";
    luthesca.url = "git+https://git.moontier.online/rPlakama/Luthesca";
    vundabar.url = "git+https://git.moontier.online/rPlakama/vundabar";
    gsr-ui-nix.url = "github:rPlakama/gsr-ui-nix";
    cordial.url = "git+https://github.com/luohoa97/cordial";

    sops-nix = {
      inputs.nixpkgs.follows = "nixpkgs";
      url = "github:Mic92/sops-nix";
    };

    nix-minecraft = {
      url = "github:Infinidoge/nix-minecraft";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";

    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    gpu-unlock = {
      url = "github:Sticzu/nixos-gpu-unlock";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nvdriver = {
      url = "github:nvdriver/nvdriver";
      flake = false;
    };

    edgeglide = {
      url = "github:VIKSIT-GARG/edgeglide";
      flake = false;
    };

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      sops-nix,
      disko,
      preservation,
      chaotic,
      ...
    }:
    let
      stVersion = "26.05";
      hostNames = builtins.attrNames (
        nixpkgs.lib.filterAttrs (name: type: type == "directory") (builtins.readDir ./Hosts)
      );
      system = "x86_64-linux";

      pkgsS = import inputs.nixpkgs-stable {
        inherit system;
        config.allowUnfree = true;
      };

      pkgsM = import inputs.nixpkgs-master {
        inherit system;
        config.allowUnfree = true;
      };

      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfree = true;
      };
    in
    {
      packages.${system} = {
        hookshot =
          (import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          }).callPackage
            ./pkgs/hookshot.nix
            { };

        sillytarven =
          (import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          }).callPackage
            ./pkgs/sillytarven.nix
            { };

        strata =
          (import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          }).callPackage
            ./pkgs/strata.nix
            { };

        phoenix-discord = pkgs.callPackage ./pkgs/phoenix-discord.nix { };

        atomic-chat = pkgs.callPackage ./pkgs/atomic-chat.nix { };
        atomic-chat-nvidia = pkgs.callPackage ./pkgs/atomic-chat.nix { variant = "nvidia"; };
        atomic-chat-rocm = pkgs.callPackage ./pkgs/atomic-chat.nix { variant = "rocm"; };
      };

      nixosConfigurations = nixpkgs.lib.genAttrs hostNames (
        hostname:
        nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit inputs pkgsM pkgsS;
            hosts = self.nixosConfigurations;
          };
          modules = [
            inputs.hjem.nixosModules.default
            sops-nix.nixosModules.sops
            preservation.nixosModules.default
            ./Hosts/${hostname}
            (
              {
                lib,
                config,
                ...
              }:
              let
                user = config.core.user;
              in
              {
                options.core = {
                  host = lib.mkOption {
                    type = lib.types.str;
                    description = "Hostname option explicity";
                    default = "${hostname}";
                    readOnly = true;
                  };
                };

                config = {
                  networking.hostName = hostname;
                  system.stateVersion = stVersion;
                  sops.defaultSopsFile = ./secrets.yaml;
                  hjem.users.${user} = {
                    enable = true;
                    clobberFiles = true;
                  };
                };
              }
            )
          ];
        }
      );
    };
}
