{
  config,
  pkgs,
  pollen,
  lib,
  ...
}:
let
  packages = pollen.packages.${pkgs.stdenv.hostPlatform.system};
  featureCall = config.features;
in
{
  options.features.pollenDesktop.enable = lib.mkEnableOption "Pollen, Desktop Enviroment";

  config = lib.mkIf featureCall.pollenDesktop.enable {

    programs.umbriel = {
      enable = true;
      package = packages.umbriel;
      portalPackage = packages.xdg-desktop-portal-umbriel;
    };

    environment.systemPackages = [
      packages.pollen-session
      packages.pollen-desktop
      packages.pollen-settings
      packages.pollen-greeter
      packages.luciole
      packages.pollen-calc
    ];

    services.displayManager.sessionPackages = [ packages.pollen-session ];
    systemd.packages = [ packages.pollen-session ];

    xdg.portal = {
      configPackages = [ packages.pollen-session ];
      extraPortals = [
        packages.pollen-desktop
        packages.luciole
      ];
    };
  };
}
