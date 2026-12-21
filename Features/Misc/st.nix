{
  config,
  lib,
  pkgs,
  ...
}:
let
  featureCall = config.features;
  stPort = 9921;
  sillytarven = pkgs.callPackage ../../pkgs/sillytarven.nix { };
in
{
  options.features.sillytarven.enable = lib.mkEnableOption "sillytarven ";

  config = lib.mkIf featureCall.sillytarven.enable {
    features = {

      preservation.system.directories = [ "/var/lib/SillyTavern" ];
      unifiedDNS.proxyServices.sillytarven = {
        port = stPort;
        icon = "si-sillytarven";
        description = "LLM";
      };
    };
    services.sillytavern = {
      enable = true;
      group = "media";
      port = stPort;
      package = sillytarven;
      configFile = "${sillytarven}/lib/node_modules/sillytavern/default/config.yaml";
    };
    systemd.services.sillytavern.environment.SILLYTAVERN_WHITELIST = builtins.toJSON (
      featureCall.unifiedDNS.allowedIPs ++ [ "::1" ]
    );
  };
}
