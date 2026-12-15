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
    };

    # minecraft-server.enable = true;
    library = {
      enable = true;
      suwayomi.enable = true;
      kavita.enable = true;
      ao3instance.enable = true;
      luthesca.enable = true;
    };
    galleryDl = {
      enable = true;
      urls = [ "https://weebcentral.com/series/01J76XYH789EJ16X8EC7NB0EVK/Centuria" ];
    };
    rrstack.enable = true;
    slskd.enable = true;
    homepage.enable = true;
    syncthing.enable = true;
    jellyfin.enable = true;
    navidrome.enable = true;
    forgejo.enable = true;
    rtorrent.enable = true;

    ai-tools = {
      enable = true;
      localInference.llama.enable = true;
    };

    bots = {
      enable = true;
      whatsapp-bot.enable = true;
      oxydo-bot.enable = true;
    };
  };
}
