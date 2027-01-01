{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  inherit (lib)
    mkOption
    mkIf
    types
    concatStringsSep
    optionals
    ;
  inherit (types) bool str listOf;

  user = config.core.user;
  headless = config.core.headless;
  featureCall = config.features;
  system = pkgs.stdenv.hostPlatform.system;
in
{
  options.features.graphicalPkgs = {
    enable = mkOption {
      type = bool;
      default = !headless;
      description = "Graphical Packages";
    };
    foot.theme = mkOption {
      type = listOf str;
      default = [ ];
      description = "Import themes for Foot";
      example = "include=path";
    };
  };

  config = mkIf featureCall.graphicalPkgs.enable {

    features.preservation.home.directories = [ "OpenCloud" ];

    hjem.users.${user} = {
      packages =
        with pkgs;
        [
          inputs.helium-browser.packages.${system}.default
          inputs.musika.packages.${system}.default
          qbittorrent
          (pkgs.callPackage ../../pkgs/phoenix-discord.nix { })
          telegram-desktop
          foot
          mpv
          ripdrag
          obsidian
          kdePackages.okular
          localsend
          pavucontrol
          opencloud-desktop
        ]
        ++ optionals (config.core.isLaptop.enable) [
          moonlight-qt
        ];

      xdg.config.files."foot/foot.ini".text = ''
        [main]
        dpi-aware=false
        font=${featureCall.theming.monoFont}:size=${toString featureCall.theming.monoFontSize}
      ''
      + "\n"
      + (concatStringsSep "\n" featureCall.graphicalPkgs.foot.theme);
    };
  };
}
