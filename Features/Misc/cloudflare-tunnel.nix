{
  config,
  lib,
  ...
}:
let
  cfg = config.features.cloudflareTunnel;

  serviceFor =
    svc:
    if builtins.isInt svc then
      "http://127.0.0.1:${toString svc}"
    else if svc.port != null then
      "http://127.0.0.1:${toString svc.port}"
    else
      svc.service;

  ingress = lib.mapAttrs' (
    name: svc:
    lib.nameValuePair "${name}.${cfg.domain}" {
      service = serviceFor svc;
    }
  ) cfg.proxyServices;
in
{
  options.features.cloudflareTunnel = {
    enable = lib.mkEnableOption "Cloudflare Tunnel (cloudflared) public exposure";

    tunnelID = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Cloudflare Tunnel UUID or name (`cloudflared tunnel list`)";
    };

    domain = lib.mkOption {
      type = lib.types.str;
      default = config.core.domain;
      description = "Base domain exposed through the tunnel";
    };

    credentialsFile = lib.mkOption {
      type = lib.types.str;
      default = config.sops.secrets."cloudflare/tunnel-credentials".path;
      defaultText = lib.literalExpression ''config.sops.secrets."cloudflare/tunnel-credentials".path'';
      description = "Path to the Cloudflare Tunnel credentials JSON (defaults to the sops-managed `cloudflare/tunnel-credentials` secret)";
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
                description = "Local service port (null if handled directly via extraConfig)";
              };
              service = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "Explicit cloudflared ingress service URL (used when port is null)";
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
      description = "Services to be exposed through the Cloudflare Tunnel (a port or an attrset with port/service/icon/description)";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.tunnelID != null && cfg.tunnelID != "";
        message = "features.cloudflareTunnel.tunnelID must be set";
      }
      {
        assertion = lib.all (svc: builtins.isInt svc || svc.port != null || svc.service != null) (
          builtins.attrValues cfg.proxyServices
        );
        message = "features.cloudflareTunnel.proxyServices entries must set either `port` or a full `service` ingress URL";
      }
    ];

    # systemd LoadCredential reads this as root before dropping to the
    # cloudflared dynamic user, so root:root 0400 is sufficient.
    sops.secrets."cloudflare/tunnel-credentials" = {
      owner = "root";
      group = "root";
      mode = "0400";
    };

    services.cloudflared = lib.mkIf (cfg.tunnelID != null) {
      enable = true;
      tunnels.${cfg.tunnelID} = {
        credentialsFile = cfg.credentialsFile;
        ingress = ingress;
        default = "http_status:404";
      };
    };
  };
}
