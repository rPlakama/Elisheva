{
  config,
  lib,
  pkgs,
  ...
}:
let
  featureCall = config.features;

  mediaServicesWithPermissions = {
    jackett = {
      port = 9117;
      icon = "sh-jackett";
      description = "Torrent indexer aggregator";
    };
    sonarr = {
      port = 8989;
      icon = "si-sonarr";
      description = "TV series management";
    };
    radarr = {
      port = 7878;
      icon = "si-radarr";
      description = "Movie management";
    };
  }
  // lib.optionalAttrs featureCall.rrstack.lidarr.enable {
    lidarr = {
      port = 8686;
      icon = "sh-lidarr";
      description = "Music management";
    };
  };

  mediaNonPermissions = {
    flaresolverr = {
      port = 8191;
      icon = "si-flaresolverr";
      description = "Resolve flare";
    };

    prowlarr = {
      port = 9696;
      icon = "sh-prowlarr";
      description = "Indexer manager";
    };
  };

  allServices = mediaServicesWithPermissions // mediaNonPermissions;
in
{
  options.features.rrstack = {
    enable = lib.mkEnableOption "*-rr stack (Sonarr, Radarr, Jackett, Prowlarr)";
    lidarr.enable = lib.mkEnableOption "Lidarr music management";
  };

  config = lib.mkIf featureCall.rrstack.enable {
    features = {
      mediaPermissions.enable = true;
      preservation.system.directories = map (name: "/var/lib/${name}") (builtins.attrNames allServices);
      unifiedDNS.proxyServices = allServices;
    };
    services =
      (lib.mapAttrs (_: _: {
        enable = true;
        group = "media";
      }) mediaServicesWithPermissions)
      // (lib.mapAttrs (_: _: {
        enable = true;
      }) mediaNonPermissions);

    networking.firewall.interfaces."docker0".allowedTCPPorts = [ config.services.flaresolverr.port ];

    systemd.services.lidarr = lib.mkIf featureCall.rrstack.lidarr.enable {
      path = [ pkgs.ffmpeg-full ];
    };
  };
}
