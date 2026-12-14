{
  inputs,
  config,
  lib,
  ...
}:

let
  inherit (lib)
    mkEnableOption
    mkIf
    mkMerge
    optional
    optionalString
    ;

  featureCall = config.features;
  user = config.core.user;
  theming = featureCall.theming;
  keyboardLayout = config.core.keyboardLayout;
  outputCfg = featureCall.desktop.output;

  includeFiles =
    optional featureCall.noctalia.enable "noctaliaBinds.toml"
    ++ optional featureCall.dms-shell.enable "dmsBinds.toml";

  includesBlock = optionalString (includeFiles != [ ]) ''
    [include]
    files = [${lib.concatMapStringsSep ", " (f: ''"${f}"'') includeFiles}]
  '';

  outputBlock = ''
    [output."${outputCfg.monitor}"]
    ${optionalString (outputCfg.scale != null) "scale = ${toString outputCfg.scale}"}
    ${optionalString outputCfg.vrr.enable ''vrr = "always"''}
  '';

in
{

  options.features.umbriel.enable = mkEnableOption "Umbriel Configuration";

  imports = [
    inputs.umbriel.nixosModules.default
  ];

  config = mkMerge [

    (mkIf (featureCall.umbriel.enable) {

      hjem.extraModules = [
        inputs.umbriel.hjemModules.default
      ];

      programs.umbriel.enable = true;
      programs.xwayland.enable = true;

      hjem.users.${user}.programs.umbriel = {
        enable = true;
        settings =
          builtins.replaceStrings
            [
              "@includes@"
              "@cursorTheme@"
              "@cursorSize@"
              "@keyboardLayout@"
              "@output@"
            ]
            [
              includesBlock
              theming.cursorTheme
              (toString theming.cursorSize)
              keyboardLayout
              outputBlock
            ]
            (builtins.readFile ./config.toml);
      };
    })
  ];
}
