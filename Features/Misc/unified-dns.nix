{
  config,
  lib,
  ...
}:
let
  featureCall = config.features;
  domain = config.core.domain;
  currentIP = config.core.ip;

  portOf = svc: if builtins.isInt svc then svc else svc.port;
in
{
  options.features.unifiedDNS = {
    enable = lib.mkEnableOption "Unified DNS and Reverse Proxy (Blocky + Nginx)";

    email = lib.mkOption {
      type = lib.types.str;
      description = "Email for ACME/Let's Encrypt notifications";
      default = config.core.git.email;
    };

    proxyServices = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.oneOf [
          lib.types.port
          (lib.types.submodule {
            options = {
              port = lib.mkOption {
                type = lib.types.port;
                description = "Service port";
              };
              icon = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "simple-icons slug shown on the homepage dashboard";
              };
              description = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "Description shown on the homepage dashboard";
              };
            };
          })
        ]
      );
      default = { };
      description = "Services to be proxied by Nginx (a port or an attrset with port/icon/description)";
    };

    gateway = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "LAN gateway/router IP for the gateway DNS record";
    };

    tailscaleIP = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Tailscale IP of this machine for DNS records";
    };

    accessControl = lib.mkOption {
      type = lib.types.str;
      default = ''
        allow 192.168.1.0/24;
        allow 192.168.0.0/24;
        allow 100.64.0.0/10;
        allow 127.0.0.1;
        deny all;
      '';
      description = "Nginx access-control block applied to every proxied virtual host";
    };
  };

  config = lib.mkIf featureCall.unifiedDNS.enable {
    assertions = [
      {
        assertion = featureCall.unifiedDNS.email != "";
        message = "features.unifiedDNS.email must be set";
      }
      {
        assertion = featureCall.unifiedDNS.gateway != "";
        message = "features.unifiedDNS.gateway must be set";
      }
      {
        assertion = featureCall.unifiedDNS.tailscaleIP != "";
        message = "features.unifiedDNS.tailscaleIP must be set";
      }
    ];

    sops.secrets."hetzner/api" = {
      owner = "acme";
      group = "acme";
      mode = "0400";
    };

    services.tailscale.extraSetFlags = [ "--accept-dns=false" ];

    networking.firewall = {
      trustedInterfaces = [ "tailscale0" ];
      allowedTCPPorts = [
        53
        80
        443
      ];
      allowedUDPPorts = [ 53 ];
    };

    services = {
      resolved.settings.Resolve = {
        DNSStubListener = "no";
        MulticastDNS = lib.mkDefault (if config.core.headless then "no" else "yes");
      };

      blocky = {
        enable = true;
        enableConfigCheck = true;
        settings = {
          ports = {
            dns = 53;
            http = "127.0.0.1:4000";
          };

          connectIPVersion = "v4";

          bootstrapDns = [
            "1.1.1.1"
            "8.8.8.8"
          ];

          upstreams = {
            init.strategy = "fast";
            strategy = "parallel_best";
            timeout = "2s";
            groups.default = [
              "1.1.1.1"
              "8.8.8.8"
            ];
          };

          caching = {
            minTime = "5m";
            maxTime = "24h";
            maxItemsCount = 10000;
            prefetching = true;
            prefetchExpires = "2h";
            prefetchThreshold = 3;
            prefetchMaxItemsCount = 2000;
            cacheTimeNegative = "1m";
          };

          customDNS = {
            customTTL = "5m";
            filterUnmappedTypes = true;
            mapping = {
              gateway = featureCall.unifiedDNS.gateway;
              "${domain}" = "${currentIP},${featureCall.unifiedDNS.tailscaleIP}";
            };
          };

          blocking = {
            denylists = {
              ads = [
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/pro.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/fake.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/popupads.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/gambling.medium.txt"
              ];
              telemetry = [
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/native.winoffice.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/native.apple.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/native.samsung.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/native.amazon.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/native.xiaomi.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/native.lgwebos.txt"
                "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/native.tiktok.txt"
              ];
            };
            clientGroupsBlock.default = [
              "ads"
              "security"
              "telemetry"
            ];
            blockType = "zeroIp";
            blockTTL = "1m";
            loading = {
              refreshPeriod = "24h";
              downloads = {
                timeout = "60s";
                attempts = 3;
                cooldown = "5s";
              };
              concurrency = 4;
              strategy = "fast";
              maxErrorsPerSource = 5;
            };
          };

          prometheus.enable = true;
          queryLog.type = "none";
          log.level = "warn";
        };
      };

      nginx = {
        enable = true;
        recommendedGzipSettings = true;
        recommendedOptimisation = true;
        recommendedProxySettings = true;
        recommendedTlsSettings = true;
        eventsConfig = ''
          worker_connections 2048;
          multi_accept on;
        '';
        appendHttpConfig = ''
          keepalive_requests 1000;
          open_file_cache max=4096 inactive=30s;
          open_file_cache_valid 60s;
          open_file_cache_min_uses 2;
          open_file_cache_errors on;
        '';
        virtualHosts = lib.mapAttrs' (
          name: svc:
          lib.nameValuePair "${name}.${domain}" {
            useACMEHost = domain;
            forceSSL = true;
            extraConfig = featureCall.unifiedDNS.accessControl;
            locations."/" = {
              proxyPass = "http://127.0.0.1:${toString (portOf svc)}";
              proxyWebsockets = true;
            };
          }
        ) featureCall.unifiedDNS.proxyServices;
      };
    };

    security.acme = {
      acceptTerms = true;
      defaults.email = featureCall.unifiedDNS.email;
      certs."${domain}" = {
        inherit domain;
        extraDomainNames = [ "*.${domain}" ];
        dnsProvider = "hetzner";
        environmentFile = config.sops.secrets."hetzner/api".path;
        dnsResolver = "1.1.1.1:53";
        group = "nginx";
        webroot = null;
      };
    };
  };
}
