{
  lib,
  config,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkOption
    mkEnableOption
    mkIf
    types
    ;
  inherit (types) str;

  featureCall = config.features;
  user = config.core.user;
  theming = featureCall.theming;
  keyboardLayout = config.core.keyboardLayout;
  hyprCfg = featureCall.hyprland;

  vrrValue = if hyprCfg.output.vrr.enable then "1" else "0";
in
{
  options.features.hyprland = {
    enable = mkEnableOption "Hyprland Configuration";

    dms-shell = {
      import = mkOption {
        type = str;
        default = "";
        description = "Additional Lua require if dms-shell is enabled";
      };
      enabled = mkEnableOption "dms-shell integration";
    };

    noctalia = {
      import = mkOption {
        type = str;
        default = "";
        description = "Additional Lua require if Noctalia is enabled";
      };
      enabled = mkEnableOption "Noctalia integration";
    };

    output = {
      monitor = mkOption {
        type = str;
        default = "eDP-1";
        description = "Primary monitor output name";
      };
      vrr.enable = mkEnableOption "Variable Refresh Rate (Adaptive Sync) on monitors that support it";
    };
  };

  config = mkIf hyprCfg.enable {
    programs.hyprland = {
      enable = true;
      xwayland.enable = true;
    };

    hjem.users.${user} = {
      packages = with pkgs; [
        libnotify
        wl-clipboard
        nautilus
        wl-mirror
        xrdb
      ];

      files = {
        ".config/hypr/hyprland.lua".text =
          builtins.replaceStrings
            [ "@ImportDmsShell@" "@ImportNoctalia@" ]
            [ hyprCfg.dms-shell.import hyprCfg.noctalia.import ]
            (builtins.readFile ./hyprland.lua);

        ".config/hypr/env.lua".text =
          builtins.replaceStrings
            [ "@cursorTheme@" "@cursorSize@" ]
            [ theming.cursorTheme (toString theming.cursorSize) ]
            (builtins.readFile ./env.lua);

        ".config/hypr/monitors.lua".text =
          builtins.replaceStrings
            [ "@monitor@" "@vrr@" ]
            [ hyprCfg.output.monitor vrrValue ]
            (builtins.readFile ./monitors.lua);

        ".config/hypr/input.lua".text =
          builtins.replaceStrings
            [ "@keyboardLayout@" ]
            [ keyboardLayout ]
            (builtins.readFile ./input.lua);

        ".config/hypr/appearance.lua".source = ./appearance.lua;
        ".config/hypr/animations.lua".source = ./animations.lua;
        ".config/hypr/rules.lua".source = ./rules.lua;
        ".config/hypr/binds.lua".source = ./binds.lua;
      };
    };
  };
}
