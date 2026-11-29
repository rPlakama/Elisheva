{
  lib,
  config,
  pkgs,
  inputs,
  ...
}:
let
  inherit (lib)
    mkOption
    mkEnableOption
    mkIf
    types
    optionalString
    ;
  inherit (types) str;

  featureCall = config.features;
  user = config.core.user;
  theming = featureCall.theming;
  keyboardLayout = config.core.keyboardLayout;

  cursorBlock = ''
    cursor {
        xcursor-theme "${theming.cursorTheme}"
        xcursor-size ${toString theming.cursorSize}
    }
  '';

  outputBlock = ''
        output "${featureCall.niri.output.monitor}" {
        ${optionalString featureCall.niri.output.vrr.enable "    variable-refresh-rate"}
    }
  '';
in
{
  options.features.niri = {
    enable = mkEnableOption "Niri Configuration";
    dms-shell = {
      import = mkOption {
        type = str;
        default = "";
        description = "Additional KDL cfg if dms-shell is enabled";
      };
      enabled = mkEnableOption "dms-shell integration";
    };

    noctalia = {
      import = mkOption {
        type = str;
        default = "";
        description = "Additional KDL if Noctalia is added";
      };
      enabled = mkEnableOption "Noctalia integration";
    };
    output = {
      monitor = mkOption {
        type = str;
        default = "eDP-1";
        description = "Monitor output name";
      };
      vrr.enable = mkEnableOption "Variable Refresh Rate (Adaptive Sync) on monitors that support it";
    };
  };

  config = mkIf featureCall.niri.enable {
    programs.niri.enable = true;

    hjem.users.${user} = {
      packages = with pkgs; [
        xwayland-satellite
        libnotify
        wl-clipboard
        wl-mirror
        inputs.luciole.packages.${pkgs.system}.default

      ];

      files.".config/niri/config.kdl".text =
        builtins.replaceStrings
          [ "@ImportDmsShell@" "@ImportNoctalia@" "@cursor@" "@keyboardLayout@" "@output@" ]
          [
            featureCall.niri.dms-shell.import
            featureCall.niri.noctalia.import
            cursorBlock
            keyboardLayout
            outputBlock
          ]
          (builtins.readFile ./config.kdl);
    };
  };
}
