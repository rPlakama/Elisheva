{
  config,
  lib,
  pkgs,
  ...
}:

let
  featureCall = config.features;
  rpcSocket = config.services.rtorrent.rpcSocket;
  peerPort = 51413; # BitTorrent peers; the SCGI endpoint is a Unix socket.
  rpcHttpPort = 9334; # Loopback HTTP/XML-RPC bridge for Sonarr and friends.
  rutorrent = 9335;
in

{

  options.features.rtorrent.enable = lib.mkEnableOption "rTorrent client";

  config = lib.mkIf featureCall.rtorrent.enable {
    features = {
      mediaPermissions.enable = true;
      preservation.system.directories = [
        "/var/lib/rtorrent"
        "/var/lib/rutorrent"
      ];
      unifiedDNS.proxyServices = {
        rtorrent.port = rpcHttpPort;
        rutorrent.port = rutorrent;
      };
    };

    services.rutorrent = {
      enable = true;
      hostName = "rutorrent";
      group = "media";
      nginx.enable = true;
      plugins = [
        "httprpc"
      ];
    };
    services.rtorrent = {
      enable = true;
      openFirewall = false;
      group = "media";
      port = peerPort;
      downloadDir = "/media/torrents";
    };

    systemd.services.nginx.serviceConfig.SupplementaryGroups = [ "media" ];

    services.nginx = {
      enable = true;
      virtualHosts = {
        "rtorrent-rpc" = {
          listen = [
            {
              addr = "127.0.0.1";
              port = rpcHttpPort;
            }
          ];
          locations."/RPC2" = {
            extraConfig = ''
              scgi_pass unix:${rpcSocket};
              include ${pkgs.nginx}/conf/scgi_params;
            '';
          };
        };
        "rutorrent" = {
          listen = [
            {
              addr = "127.0.0.1";
              port = rutorrent;
            }
          ];
        };
      };
    };
  };

}
