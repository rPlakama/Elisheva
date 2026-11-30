{
  config,
  lib,
  ...
}:
let
  featureCall = config.features;
in
{
  options.features.coolercontrol.enable = lib.mkEnableOption "CoolerControl";

  config = lib.mkIf featureCall.coolercontrol.enable {
    programs.coolercontrol.enable = true;
  };
}
