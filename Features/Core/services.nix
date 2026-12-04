{
  config,
  lib,
  ...
}:
let
  headless = config.core.headless;
  usesPPD = config.core.isLaptop.usesPPD;
  isLaptop = config.core.isLaptop.enable;
  keyLayout = config.core.keyboardLayout;
in
{

  services = {
    upower.enable = lib.mkDefault isLaptop;
    power-profiles-daemon.enable = usesPPD;
    devmon.enable = !headless;
    udisks2.enable = !headless;
    resolved.enable = true;
    gvfs.enable = !headless;
    fwupd.enable = !headless;

    xserver.xkb.layout = lib.mkIf (!headless) keyLayout;

    kmscon = {
      enable = !headless;
      config.hwaccel = true;
      useXkbConfig = true;
    };

    pipewire = lib.mkIf (!headless) {
      enable = true;
      alsa = {
        enable = true;
        support32Bit = true;
      };
      pulse.enable = true;
    };
    tailscale = {
      enable = true;
      openFirewall = true;
      extraSetFlags = lib.optional (!headless && !config.features.unifiedDNS.enable) "--accept-dns=true";
    };
    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = true;
        PermitRootLogin = "no";
      };
    };

    journald.settings.Journal = {
      SystemMaxUse = "200M";
      RuntimeMaxUse = "64M";
      Compress = true;
    };

    logind.settings.Login = lib.mkIf headless {
      HandleLidSwitch = "ignore";
      HandleLidSwitchDocked = "ignore";
      HandleLidSwitchExternalPower = "ignore";
    };
  };

  features.preservation.system.directories = lib.mkIf (!headless) [
    "/var/lib/fwupd"
  ];
}
