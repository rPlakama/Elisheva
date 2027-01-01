{ pkgs, ... }: {
  imports = [
    ./hardware.nix
    ../../Features
  ];

  environment.systemPackages = with pkgs; [
    smartmontools
  ];

  services.earlyoom.extraArgs = [
    "-M"
    "131072"
  ];

  core = {
    ip = "192.168.0.196";
    domain = "moontier.online";
    zram.algorithm = "zstd";
    gpu.intel = {
      enable = true;
      isLegacy = false;
    };
    cpu.intel = true;
    headless = true;
    sshRing = {
      sopsKey = "ssh-keyring/moontier";
      disablePasswordAuth = true;
      receive = [
        "Arthoplerau"
        "Centuria"
      ];
    };
  };

  services.tailscale.useRoutingFeatures = "both";

  features = {
    unifiedDNS = {
      enable = true;
      gateway = "192.168.0.1";
      tailscaleIP = "100.67.254.80";
      tailnetDomain = "tail932db6.ts.net";
    };

    cloudflareTunnel = {
      enable = true;
      tunnelID = "7b24107e-944f-4aac-9560-19bb970cd3ce";
    };

    galleryDl = {
      enable = true;
      urls = [
        {
          url = "https://mangafire.to/title/n35mk-sensou-kyoushitsu";
          lang = "en";
        }
        "https://weebcentral.com/series/01J76XYH789EJ16X8EC7NB0EVK/Centuria"
      ];
    };
    rrstack.enable = true;
    slskd.enable = true;
    homepage.enable = true;
    syncthing.enable = true;
    navidrome.enable = true;
    forgejo.enable = true;
    rtorrent.enable = true;
    sillytarven.enable = true;
    ai-tools.enable = true;
    vundabar.enable = true;
    opencloud.enable = true;
    pollenDesktop.enable = true;

    bots = {
      enable = true;
      whatsapp-bot.enable = true;
      oxydo-bot.enable = true;
    };
  };
}
