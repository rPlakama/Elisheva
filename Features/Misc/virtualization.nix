{
  lib,
  config,
  pkgs,
  ...
}:
let
  featureCall = config.features;
  user = config.core.user;
  hasContainers = featureCall.virtualization.containers != { };
in
{
  options.features.virtualization = {
    enable = lib.mkEnableOption "Virtualization (libvirtd + Docker)";

    containers = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      description = "OCI containers managed by Docker (schema matches virtualisation.oci-containers.containers); declaring any container enables Docker automatically";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (featureCall.virtualization.enable || hasContainers) {
      features.preservation.system.directories = [ "/var/lib/docker" ];

      environment.systemPackages = with pkgs; [
        docker-compose
      ];

      users.users.${user} = {
        group = user;
        extraGroups = [ "docker" ];
      };

      virtualisation = {
        docker = {
          enable = true;
          autoPrune.enable = true;
        };

        oci-containers = {
          backend = "docker";
          containers = featureCall.virtualization.containers;
        };
      };
    })

    (lib.mkIf featureCall.virtualization.enable {
      features.preservation.system.directories = [ "/var/lib/libvirt" ];
      virtualisation.libvirtd.enable = true;
    })
  ];
}
