{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.features.lanzaboote;
in
{
  imports = [
    inputs.lanzaboote.nixosModules.lanzaboote
  ];

  options.features.lanzaboote = {
    enable = lib.mkEnableOption "UEFI Secure Boot via Lanzaboote";

    pkiBundle = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/sbctl";
      description = "Path to the sbctl PKI bundle directory.";
    };

    configurationLimit = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = 5;
      description = "Maximum number of UKI generations kept on the ESP.";
    };
  };

  config = lib.mkIf cfg.enable {
    features.preservation.system.directories = [ cfg.pkiBundle ];

    environment.systemPackages = [ pkgs.sbctl ];

    boot.loader.systemd-boot.enable = lib.mkForce false;

    boot.lanzaboote = {
      enable = true;
      inherit (cfg) pkiBundle configurationLimit;
      autoGenerateKeys.enable = true;
    };
  };
}
