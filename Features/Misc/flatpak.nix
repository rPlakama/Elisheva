{
  config,
  inputs,
  lib,
  ...
}:
let
  featureCall = config.features;
  cfg = featureCall.flatpak;
in
{
  imports = [
    inputs.nix-flatpak.nixosModules.nix-flatpak
  ];

  options.features.flatpak = {
    enable = lib.mkEnableOption "Declarative Flatpak via nix-flatpak";

    packages = lib.mkOption {
      type = lib.types.listOf lib.types.anything;
      default = [ ];
      description = "Additional Flatpak packages to install declaratively (app IDs or nix-flatpak package attrsets).";
    };
  };

  config = lib.mkIf cfg.enable {
    features.preservation = {
      system.directories = [ "/var/lib/flatpak" ];
      home.directories = [ ".var" ];
    };

    services.flatpak = {
      enable = true;
      uninstallUnused = true;
      update.auto = {
        enable = true;
        onCalendar = "weekly";
      };

      packages = [
        "com.epicgames.launcher"
      ]
      ++ cfg.packages;
    };
  };
}
