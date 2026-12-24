{ config, lib, ... }:
let
  user = config.core.user;
  headless = config.core.headless;
in
{
  security = {
    sudo-rs.enable = true;
    rtkit.enable = !headless;
  };

  networking = {
    networkmanager.enable = !headless;
    useNetworkd = headless;
    useDHCP = lib.mkIf headless (lib.mkDefault false);
  };

  users.users.${user} = {
    extraGroups = lib.optional (!headless) "networkmanager";
  };

  programs = {
    fish = {
      enable = true;
      generateCompletions = true;
    };
    zoxide = {
      enable = true;
      enableFishIntegration = true;
    };
  };
  documentation = {
    dev.enable = !headless;
    man.enable = true;
  };
  hardware = {
    enableAllFirmware = true;
    enableRedistributableFirmware = true;
  };
}
