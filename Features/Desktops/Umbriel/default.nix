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
    ;

  featureCall = config.features;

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
    })
  ];
}
