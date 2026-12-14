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

  cursorBlock = ''
    cursor {
        xcursor-theme "${theming.cursorTheme}"
        xcursor-size ${toString theming.cursorSize}
    }
  '';

  outputBlock = ''
    output "${outputCfg.monitor}" {
    ${optionalString (outputCfg.scale != null) "    scale ${toString outputCfg.scale}"}
    ${optionalString outputCfg.vrr.enable "    variable-refresh-rate"}
    }
  '';

  dmsImport = optionalString featureCall.dms-shell.enable ''include "dmsBinds.kdl"'';
  noctaliaImport = optionalString featureCall.noctalia.enable ''include "noctaliaBinds.kdl"'';
in
{
  options.features.niri.enable = mkEnableOption "Niri Configuration";

  config = mkIf featureCall.niri.enable {
    programs.niri.enable = true;

    hjem.users.${user} = {
      packages = with pkgs; [
        xwayland-satellite
      ];

      xdg.config.files."niri/config.kdl".text =
        builtins.replaceStrings
          [ "@ImportDmsShell@" "@ImportNoctalia@" "@cursor@" "@keyboardLayout@" "@output@" ]
          [
            dmsImport
            noctaliaImport
            cursorBlock
            keyboardLayout
            outputBlock
          ]
          (builtins.readFile ./config.kdl);
    };
  };
}
