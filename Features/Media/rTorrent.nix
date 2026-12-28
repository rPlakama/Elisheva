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

  rpcBridgeDir = pkgs.writeTextDir "index.php" ''
    <?php
    $body = file_get_contents('php://input');
    $headers =
      "CONTENT_LENGTH\0" . strlen($body) . "\0" .
      "SCGI\0" . "1\0" .
      "REQUEST_METHOD\0" . ($_SERVER['REQUEST_METHOD'] ?? 'POST') . "\0" .
      "REQUEST_URI\0" . ($_SERVER['REQUEST_URI'] ?? '/RPC2') . "\0";
    if (!empty($_SERVER['CONTENT_TYPE'])) {
      $headers .= "CONTENT_TYPE\0" . $_SERVER['CONTENT_TYPE'] . "\0";
    }
    $packet = strlen($headers) . ":" . $headers . "," . $body;

    $sock = @stream_socket_client('unix://${rpcSocket}', $errno, $errstr, 5);
    if (!$sock) {
      http_response_code(502);
      header('Content-Type: text/plain');
      echo "SCGI connect failed: $errstr ($errno)\n";
      exit;
    }

    $len = strlen($packet);
    $written = 0;
    while ($written < $len) {
      $n = fwrite($sock, substr($packet, $written));
      if ($n === false || $n === 0) {
        http_response_code(502);
        fclose($sock);
        exit;
      }
      $written += $n;
    }

    $response = stream_get_contents($sock);
    fclose($sock);

    $sep = strpos($response, "\r\n\r\n");
    if ($sep === false) {
      http_response_code(502);
      exit;
    }

    $rawHeaders = substr($response, 0, $sep);
    $rawBody = substr($response, $sep + 4);
    foreach (explode("\r\n", $rawHeaders) as $line) {
      if ($line === "" || stripos($line, 'Content-Length:') === 0) continue;
      if (stripos($line, 'Status:') === 0) {
        $code = (int) trim(substr($line, 7));
        if ($code > 0) http_response_code($code);
      } else {
        header($line, true);
      }
    }
    echo $rawBody;
  '';

  rpcHandler = ''
    handle /RPC2 {
      root * ${rpcBridgeDir}
      rewrite * /index.php
      php_fastcgi unix/${config.services.phpfpm.pools.rutorrent.socket}
    }
  '';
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
        rtorrent = {
          description = "rTorrent XML-RPC endpoint";
          extraConfig = rpcHandler;
        };
        rutorrent = {
          description = "rTorrent web UI";
          extraConfig = ''
            root * ${config.services.rutorrent.dataDir}
            @deniedPaths path /conf /conf/* /share /share/* /logs /logs/*
            respond @deniedPaths 403
            php_fastcgi unix/${config.services.phpfpm.pools.rutorrent.socket} {
              index off
            }
            file_server
          '';
        };
      };
    };

    services.rutorrent = {
      enable = true;
      hostName = "rutorrent";
      group = "media";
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

    services.phpfpm.pools.rutorrent = {
      user = config.services.rutorrent.user;
      group = config.services.rtorrent.group;
      settings = {
        "listen.owner" = config.services.caddy.user;
        "listen.group" = config.services.caddy.group;
      }
      // config.services.rutorrent.poolSettings;
    };

    services.caddy = {
      enable = true;
      virtualHosts."http://:${toString rpcHttpPort}" = {
        listenAddresses = [ "127.0.0.1" ];
        extraConfig = rpcHandler;
      };
    };
  };

}
