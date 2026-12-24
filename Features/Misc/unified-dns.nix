{
  config,
  lib,
  ...
}:
let
  featureCall = config.features;
  piholeCfg = config.services.pihole-ftl;
  domain = config.core.domain;
  currentIP = config.core.ip;

  portOf = svc: if builtins.isInt svc then svc else svc.port;
  extraConfigOf = svc: if builtins.isInt svc then "" else svc.extraConfig;

  mkDnsRecords =
    ip: lib.mapAttrsToList (name: _: "${ip} ${name}.${domain}") featureCall.unifiedDNS.proxyServices;

  adblockLists = [
    # Core all-in-one ads, trackers & telemetry powerhouses
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/pro.plus.txt";
      description = "HaGeZi Multi PRO++ - comprehensive ads, trackers, telemetry & malware";
    }
    {
      url = "https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt";
      description = "AdGuard DNS filter (official ABP)";
    }
    {
      url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/alternates/fakenews-gambling/hosts";
      description = "StevenBlack Unified + Fakenews + Gambling";
    }
    {
      url = "https://pgl.yoyo.org/adservers/serverlist.php?hostformat=hosts&showintro=0&mimetype=plaintext";
      description = "Peter Lowe's Ad and Tracking Server List";
    }
    {
      url = "https://adaway.org/hosts.txt";
      description = "AdAway Default - mobile & web ad servers";
    }
    {
      url = "https://raw.githubusercontent.com/anudeepND/blacklist/master/adservers.txt";
      description = "AnudeepND Adservers";
    }
    {
      url = "https://hostfiles.frogeye.fr/firstparty-trackers-hosts.txt";
      description = "Frogeye First-party trackers";
    }
    {
      url = "https://v.firebog.net/hosts/Easyprivacy.txt";
      description = "Firebog EasyPrivacy - trackers";
    }
    {
      url = "https://v.firebog.net/hosts/Prigent-Ads.txt";
      description = "Firebog Prigent Ads";
    }

    # Anti-malware, phishing, scams, pop-ups & badware (excluding TIF to avoid false positives)
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/fake.txt";
      description = "HaGeZi Fake - scams, traps & fraudulent sites";
    }
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/popupads.txt";
      description = "HaGeZi Pop-Up Ads - aggressive & malicious pop-ups";
    }
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/hoster.txt";
      description = "HaGeZi Badware Hoster";
    }
    {
      url = "https://malware-filter.gitlab.io/malware-filter/urlhaus-filter-domains-online.txt";
      description = "URLhaus Online Malicious Domains";
    }
    {
      url = "https://malware-filter.gitlab.io/malware-filter/phishing-filter-domains.txt";
      description = "Phishing Domains Blocklist (OpenPhish/PhishTank)";
    }
    {
      url = "https://phishing.army/download/phishing_army_blocklist_extended.txt";
      description = "Phishing Army Extended";
    }
    {
      url = "https://raw.githubusercontent.com/DandelionSprout/adfilt/master/Alternate%20versions%20Anti-Malware%20List/AntiMalwareHosts.txt";
      description = "DandelionSprout Anti-Malware";
    }
    {
      url = "https://v.firebog.net/hosts/Prigent-Malware.txt";
      description = "Firebog Prigent Malware";
    }
    {
      url = "https://v.firebog.net/hosts/Prigent-Crypto.txt";
      description = "Firebog Prigent Cryptojacking";
    }
    {
      url = "https://raw.githubusercontent.com/PolishFiltersTeam/KADhosts/master/KADhosts.txt";
      description = "KADhosts - fraud, ad, telemetry & spam";
    }

    # Gambling
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/gambling.txt";
      description = "HaGeZi Gambling - betting & casino sites";
    }

    # Native OS, Smart TV & device telemetry
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.winoffice.txt";
      description = "HaGeZi Native - Windows & Office telemetry";
    }
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.apple.txt";
      description = "HaGeZi Native - Apple telemetry";
    }
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.samsung.txt";
      description = "HaGeZi Native - Samsung telemetry";
    }
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.amazon.txt";
      description = "HaGeZi Native - Amazon telemetry";
    }
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.xiaomi.txt";
      description = "HaGeZi Native - Xiaomi telemetry";
    }
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.lgwebos.txt";
      description = "HaGeZi Native - LG webOS telemetry";
    }
    {
      url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.tiktok.txt";
      description = "HaGeZi Native - TikTok telemetry";
    }

    # Community allowlist to minimize false positives
    {
      url = "https://raw.githubusercontent.com/anudeepND/whitelist/master/domains/whitelist.txt";
      type = "allow";
      description = "AnudeepND Whitelist - commonly whitelisted domains";
    }
  ];
in
{
  options.features.unifiedDNS = {
    enable = lib.mkEnableOption "Unified DNS and Reverse Proxy (Pi-hole + Caddy)";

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
                type = lib.types.nullOr lib.types.port;
                default = null;
                description = "Service port (null if handled directly via extraConfig)";
              };
              extraConfig = lib.mkOption {
                type = lib.types.lines;
                default = "";
                description = "Extra Caddy directives for this virtual host";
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
      description = "Services to be proxied by Caddy and registered in Pi-hole (a port or an attrset with port/icon/description)";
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

    tailnetDomain = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Tailscale MagicDNS domain (e.g. tailXXXX.ts.net) forwarded to 100.100.100.100";
    };

    allowedIPs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "192.168.1.0/24"
        "192.168.0.0/24"
        "100.64.0.0/10"
        "127.0.0.1"
      ];
      description = "Allowed IP addresses and CIDR ranges for local and Tailscale access";
    };

    accessControl = lib.mkOption {
      type = lib.types.str;
      default = ''
        @denied not remote_ip ${lib.concatStringsSep " " featureCall.unifiedDNS.allowedIPs}
        respond @denied 403
      '';
      description = "Caddy access-control block applied to every proxied virtual host";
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

    networking = {
      nameservers = [ "127.0.0.1" ];
      networkmanager.dns = "none";
      firewall = {
        trustedInterfaces = [ "tailscale0" ];
      };
    };

    services = {
      resolved.enable = lib.mkForce false;

      pihole-ftl = {
        enable = true;
        openFirewallDNS = true;
        openFirewallWebserver = true;
        queryLogDeleter = {
          enable = true;
          age = 30;
        };
        lists = adblockLists;
        settings = {
          dhcp.active = false;
          dns = {
            cnameRecords = [ ];
            domain = domain;
            domainNeeded = true;
            bogusPriv = true;
            listeningMode = "ALL";
            expandHosts = true;
            CNAMEdeepInspect = true;
            # Leave ESNI/ECH alone: stripping HTTPS records breaks some
            # payment/3-D Secure pages that rely on them.
            blockESNI = false;
            blocking = {
              active = true;
              mode = "NULL";
              edns = "TEXT";
            };
            specialDomains = {
              mozillaCanary = true;
              iCloudPrivateRelay = true;
              designatedResolver = true;
            };
            cache = {
              size = 25000;
              optimizer = 3600;
              upstreamBlockedTTL = 86400;
            };
            rateLimit = {
              count = 3000;
              interval = 60;
            };
            hosts = [
              "${featureCall.unifiedDNS.gateway} gateway"
              "${currentIP} pi-hole"
              "${currentIP} ${domain}"
              "${featureCall.unifiedDNS.tailscaleIP} ${domain}"
            ]
            ++ (mkDnsRecords currentIP)
            ++ (mkDnsRecords featureCall.unifiedDNS.tailscaleIP);
            upstreams = [
              "1.1.1.1"
              "1.0.0.1"
              "8.8.8.8"
              "8.8.4.4"
            ];
          };
          database = {
            maxDBdays = 30;
            DBinterval = 60;
            useWAL = true;
          };
          misc = lib.mkIf (featureCall.unifiedDNS.tailnetDomain != null) {
            dnsmasq_lines = [
              "server=/${featureCall.unifiedDNS.tailnetDomain}/100.100.100.100"
            ];
          };
          ntp = {
            ipv4.active = false;
            ipv6.active = false;
            sync.active = false;
          };
          webserver = {
            api = {
              cli_pw = true;
              pwhash = "";
            };
            session.timeout = 43200;
          };
        };
      };

      pihole-web = {
        enable = true;
        hostName = "pi-hole.${domain}";
        ports = [ 8081 ];
      };

      caddy = {
        enable = true;
        openFirewall = true;
        email = featureCall.unifiedDNS.email;
        virtualHosts = lib.mapAttrs' (
          name: svc:
          let
            port = portOf svc;
            svcExtra = extraConfigOf svc;
          in
          lib.nameValuePair "${name}.${domain}" {
            useACMEHost = domain;
            extraConfig = ''
              ${featureCall.unifiedDNS.accessControl}
              encode zstd gzip
              ${lib.optionalString (port != null) "reverse_proxy 127.0.0.1:${toString port}"}
              ${svcExtra}
            '';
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
        group = "caddy";
        webroot = null;
      };
    };

    features.preservation.system.directories = [ "/var/lib/pihole" ];

    features.unifiedDNS.proxyServices.pi-hole = {
      port = 8081;
      icon = "si-pihole";
      description = "Network-wide DNS ad-blocker";
    };

    systemd.services.pihole-ftl-gravity = {
      description = "Update Pi-hole FTL Gravity Blocklists";
      after = [
        "network-online.target"
        "pihole-ftl.service"
      ];
      requires = [
        "network-online.target"
        "pihole-ftl.service"
      ];
      serviceConfig = {
        Type = "oneshot";
        User = piholeCfg.user;
        Group = piholeCfg.group;
        ExecStart = "${lib.getExe piholeCfg.piholePackage} -g";
        Nice = 15;
        IOSchedulingClass = "idle";
        CPUWeight = 20;
        IOWeight = 10;
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
        DevicePolicy = "closed";
        ProtectSystem = "strict";
        ProtectHome = "read-only";
        ProtectControlGroups = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ReadWritePaths = [
          piholeCfg.configDirectory
          piholeCfg.stateDirectory
          piholeCfg.logDirectory
        ];
        RestrictAddressFamilies = "AF_UNIX AF_INET AF_INET6 AF_NETLINK";
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        MemoryDenyWriteExecute = true;
        LockPersonality = true;
      };
    };

    systemd.timers.pihole-ftl-gravity = {
      description = "Daily Pi-hole FTL Gravity Update";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*-*-* 04:00:00";
        RandomizedDelaySec = "30m";
        Persistent = true;
      };
    };
  };
}
