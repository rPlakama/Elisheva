{
  config,
  lib,
  ...
}:
let
  cfg = config.features.forgejo;
  dnsCfg = config.features.unifiedDNS;
  host = config.core.host;
  domain = config.core.domain;
  forgejoHost = "${cfg.subdomain}.${domain}";
in
{
  options.features.forgejo = {
    enable = lib.mkEnableOption "Forgejo local Git forge";

    port = lib.mkOption {
      type = lib.types.port;
      default = 3002;
      description = "Local HTTP port Forgejo listens on (3000=qui)";
    };

    subdomain = lib.mkOption {
      type = lib.types.str;
      default = "git";
      description = "Subdomain under core.domain for Forgejo";
    };

    disableRegistration = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Disable web user registration (keep false initially to create the first admin user)";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = dnsCfg.enable;
        message = "Forgejo requires unifiedDNS for its DNS record and the reverse proxy";
      }
    ];

    features = {
      preservation.system.directories = [ "/var/lib/forgejo" ];
      unifiedDNS.proxyServices.${cfg.subdomain} = {
        port = cfg.port;
        icon = "si-forgejo";
        description = "Local Git forge";
      };
    };

    services.caddy.virtualHosts.${forgejoHost}.extraConfig = ''
      request_body {
        max_size 512MB
      }
    '';

    services.forgejo = {
      enable = true;
      database.type = "sqlite3";
      lfs.enable = true;
      settings = {
        DEFAULT.APP_NAME = "${host} Git";
        server = {
          DOMAIN = forgejoHost;
          ROOT_URL = "https://${forgejoHost}/";
          HTTP_ADDR = "127.0.0.1";
          HTTP_PORT = cfg.port;
          SSH_DOMAIN = forgejoHost;
          SSH_PORT = 22;
          DISABLE_SSH = false;
        };
        service.DISABLE_REGISTRATION = cfg.disableRegistration;
        session.COOKIE_SECURE = true;
        actions.ENABLED = false;
        federation.ENABLED = false;
        indexer.REPO_INDEXER_ENABLED = false;
        mirror.DEFAULT_INTERVAL = "8h";
        other.SHOW_FOOTER_VERSION = false;
      };
    };
  };
}
