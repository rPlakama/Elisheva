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
    features.umbriel.settings = mkIf featureCall.umbriel.enable {
      keybinds = {
        "Ctrl+Alt+A" = {
          action = "spawn dms ipc call control-center toggle";
          repeat = false;
        };
        "Ctrl+Alt+S" = {
          action = "spawn dms ipc call sessions open";
          repeat = false;
        };
        "Ctrl+Alt+W" = {
          action = "spawn dms ipc call dash toggle wallpaper";
          repeat = false;
        };
        "Ctrl+Alt+D" = {
          action = "spawn dms ipc call wallpaper next";
          repeat = false;
        };
        "Ctrl+Alt+Q" = {
          action = "spawn dms ipc call powermenu toggle";
          repeat = false;
        };
        "Mod+Space" = {
          action = "spawn dms ipc call spotlight toggle";
          repeat = false;
        };
        "Mod+V" = {
          action = "spawn dms ipc call clipboard toggle";
          repeat = false;
        };
        "XF86MonBrightnessUp" = {
          action = "spawn dms ipc call brightness increment 5 ''";
          allow_when_locked = true;
        };
        "XF86MonBrightnessDown" = {
          action = "spawn dms ipc call brightness decrement 5 ''";
          allow_when_locked = true;
        };
      };
    };

    hjem.users.${user}.xdg.config.files =
      lib.optionalAttrs featureCall.niri.enable {
        "niri/dmsBinds.kdl".source = ./dmsBinds.kdl;
      }
      // lib.optionalAttrs featureCall.hyprland.enable {
        "hypr/dmsBinds.lua".source = ./dmsBinds.lua;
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
