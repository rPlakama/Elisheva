{
  config,
  pkgs,
  inputs,
  lib,
  ...
}:

let
  user = config.core.user;
  featureCall = config.features;
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  imports = [ inputs.dms.nixosModules.dank-material-shell ];

  options.features.dms-shell.enable = mkEnableOption "DankMaterialShell";

  config = mkIf featureCall.dms-shell.enable {
    hjem.users.${user}.xdg.config.files =
      lib.optionalAttrs featureCall.niri.enable {
        "niri/dmsBinds.kdl".source = ./dmsBinds.kdl;
      }
      // lib.optionalAttrs featureCall.hyprland.enable {
        "hypr/dmsBinds.lua".source = ./dmsBinds.lua;
      }
      // lib.optionalAttrs featureCall.umbriel.enable {
        "umbriel/dmsBinds.toml".source = ./dmsBinds.toml;
      };

    programs.dms-shell = {
      enable = true;
      quickshell.package = inputs.quickshell.packages.${pkgs.stdenv.hostPlatform.system}.default;

      systemd = {
        enable = true;
        restartIfChanged = true;
      };

      enableVPN = true;
      enableDynamicTheming = true;
      enableAudioWavelength = true;
      enableCalendarEvents = true;

    };
  };
}
