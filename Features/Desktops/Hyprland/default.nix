{
  lib,
  config,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    optionalString
    ;

  featureCall = config.features;
  user = config.core.user;
  theming = featureCall.theming;
  keyboardLayout = config.core.keyboardLayout;
  outputCfg = featureCall.desktop.output;

  scaleValue = if outputCfg.scale != null then toString outputCfg.scale else "1";
  vrrValue = if outputCfg.vrr.enable then "1" else "0";
  dmsImport = optionalString featureCall.dms-shell.enable ''require("dmsBinds")'';
  noctaliaImport = optionalString featureCall.noctalia.enable ''require("noctaliaBinds")'';
in
{
  options.features.hyprland.enable = mkEnableOption "Hyprland Configuration";

  config = mkIf featureCall.hyprland.enable {
    programs.hyprland = {
      enable = true;
      xwayland.enable = true;
    };

    hjem.users.${user} = {
      packages = with pkgs; [
        xrdb
      ];

      xdg.config.files = {
        "hypr/hyprland.lua".text =
          builtins.replaceStrings
            [ "@ImportDmsShell@" "@ImportNoctalia@" ]
            [ dmsImport noctaliaImport ]
            (builtins.readFile ./hyprland.lua);

        "hypr/env.lua".text =
          builtins.replaceStrings
            [ "@cursorTheme@" "@cursorSize@" ]
            [ theming.cursorTheme (toString theming.cursorSize) ]
            (builtins.readFile ./env.lua);

        "hypr/monitors.lua".text =
          builtins.replaceStrings
            [ "@monitor@" "@scale@" "@vrr@" ]
            [ outputCfg.monitor scaleValue vrrValue ]
            (builtins.readFile ./monitors.lua);

        "hypr/input.lua".text =
          builtins.replaceStrings
            [ "@keyboardLayout@" ]
            [ keyboardLayout ]
            (builtins.readFile ./input.lua);

        "hypr/appearance.lua".source = ./appearance.lua;
        "hypr/animations.lua".source = ./animations.lua;
        "hypr/rules.lua".source = ./rules.lua;
        "hypr/binds.lua".source = ./binds.lua;
      };
    };
  };
}
