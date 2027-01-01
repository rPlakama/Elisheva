{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.features.radicle;
  host = lib.toLower config.core.host;
in
{
  options.features.radicle = {
    enable = lib.mkEnableOption "Radicle peer-to-peer Git node";

    port = lib.mkOption {
      type = lib.types.port;
      default = 8776;
      description = "TCP port the Radicle node listens on.";
    };

    publicKey = lib.mkOption {
      type = lib.types.either lib.types.path lib.types.str;
      description = "SSH public key (absolute file path or string, without any trailing comment) for this host's Radicle node.";
    };

    privateKeyFile = lib.mkOption {
      type = lib.types.either lib.types.path lib.types.str;
      description = "Absolute path to the Ed25519 private key file (or systemd credential name) for this host's Radicle node.";
    };
  };

  config = lib.mkIf cfg.enable {
    nixpkgs.config.permittedInsecurePackages = [ "radicle-node-1.10.3" ];

    features.preservation.system.directories = [ "/var/lib/radicle" ];

    services.radicle = {
      enable = true;
      publicKey = cfg.publicKey;
      privateKey = cfg.privateKeyFile;

      node = {
        openFirewall = true;
        listenAddress = "0.0.0.0";
        listenPort = cfg.port;
      };

      settings.node = {
        alias = host;
        network = "main";
        peers.type = "dynamic";
        relay = "always";
        seedingPolicy = {
          default = "allow";
          scope = "all";
        };
      };
    };

    environment.systemPackages = [ pkgs.radicle-node ];
  };
}
