{
  config,
  lib,
  pkgs,
  ...
}:
let
  featureCall = config.features;
  opencloudPort = 9200;
  domain = config.core.domain;

in
{
  options.features.opencloud.enable = lib.mkEnableOption "OpenCloud File Sync & Share";

  config = lib.mkIf featureCall.opencloud.enable {
    features = {
      preservation.system.directories = [
        "/var/lib/opencloud"
        "/etc/opencloud"
      ];
      unifiedDNS.proxyServices.opencloud = {
        port = opencloudPort;
        description = "OpenCloud Drive";
      };
    };

    sops.secrets."opencloud-env" = {
      owner = "opencloud";
      group = "opencloud";
    };

    services.opencloud = {
      enable = true;
      package = pkgs.opencloud;
      address = "127.0.0.1";
      port = opencloudPort;
      url = "https://opencloud.${domain}";
      environmentFile = config.sops.secrets."opencloud-env".path;
      environment = {
        PROXY_TLS = "false";
        OC_INSECURE = "false";
      };
    };
  };
}
