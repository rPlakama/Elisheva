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

  kritaWayland = pkgs.symlinkJoin {
    name = "krita-wayland";
    paths = [ pkgs.krita ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/krita \
        --set-default QT_QPA_PLATFORM wayland
    '';
  };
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
    hjem.users.${user} = {
      packages =
        with pkgs;
        [
          inputs.helium-browser.packages.${pkgs.stdenv.hostPlatform.system}.default
          inputs.musika.packages.${pkgs.system}.default
          inputs.discord-phoenix.packages.${pkgs.system}.default
          inputs.zapfast.packages.${pkgs.system}.default
          kritaWayland
          qbittorrent
          vesktop
          telegram-desktop
          foot
          mpv
          ripdrag
          obsidian
          kdePackages.okular
          jellyfin-mpv-shim
          localsend
          pavucontrol
        ]
        ++ optionals (config.core.isLaptop.enable) [
          moonlight-qt
        ];

      files.".config/foot/foot.ini".text = ''
        [main]
        dpi-aware=false
        font=${featureCall.theming.monoFont}:size=${toString featureCall.theming.monoFontSize}
      ''
      + "\n"
      + (concatStringsSep "\n" featureCall.graphicalPkgs.foot.theme);
    };
  };
}
