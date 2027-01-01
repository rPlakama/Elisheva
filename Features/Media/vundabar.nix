{
  config,
  lib,
  inputs,
  ...
}:
let
  featureCall = config.features;
  nv = config.core.gpu.nvidia.enable;
  vundabarPort = 9882;
  vundabarExternalPort = 8098;
  libretranslatePort = 5633;
in
{
  imports = [
    inputs.vundabar.nixosModules.default
  ];

  options.features.vundabar.enable = lib.mkEnableOption "Vundabar Library System";

  config = lib.mkIf featureCall.vundabar.enable {
    features = {
      mediaPermissions.enable = true;
      preservation.system.directories = [ "/var/lib/vundabar" ];
      unifiedDNS.proxyServices.vundabar = {
        port = vundabarPort;
        description = "Typ sh twag";
      };
      cloudflareTunnel.proxyServices.vundabar-ext = {
        port = vundabarExternalPort;
        description = "Vundabar external API";
      };
    };

    services = {
      libretranslate = {
        enable = true;
        port = libretranslatePort;
        disableWebUI = true;
        updateModels = true;
        extraArgs.load-only = "zh,en,pt";
      };

      caddy.virtualHosts."http://:${toString vundabarExternalPort}" = {
        listenAddresses = [ "127.0.0.1" ];
        extraConfig = ''
          reverse_proxy unix//run/vundabar-external/http.sock {
            header_up X-Real-IP {http.request.header.CF-Connecting-IP}
            flush_interval -1
          }
        '';
      };

      vundabar = {
        enable = true;
        port = vundabarPort;
        extraGroups = [ "media" ];

        hwTranscode = if nv then "nvenc" else "vaapi";

        # Required so Vundabar's SSRF guard allow local LibreTranslate
        allowPrivateProviderEndpoints = true;

        # (vundabar-external <-> vundabar-internal <-> vundabar-server).(external acess)
        externalBridge = {
          enable = true;
          listenMode = "unix"; # recommended: keeps PrivateNetwork = true
          proxyGroup = "caddy";
          allowWrites = false;
          allowSubprocesses = true;
          allowAdmin = false;
          rateLimitRpm = 120;
          mediaRateLimitRpm = 300;
          maxConcurrentStreams = 16;
          maxStreamsPerAccount = 4;
          allowLoopback = true;
        };

        libraries = [
          {
            name = "Series";
            space = "watch";
            kind = "series";
            rootPath = "/media/series";
            autoMatchMetadata = true;
          }
          {
            name = "Films";
            space = "watch";
            kind = "films";
            rootPath = "/media/films";
            autoMatchMetadata = true;
          }
          {
            name = "Novels";
            space = "read";
            kind = "novels";
            rootPath = "/media/literature/novels";
            autoMatchMetadata = true;
          }
          {
            name = "Doujishin";
            space = "read";
            kind = "manga";
            rootPath = "/media/literature/doujishin";
          }
          {
            name = "Manga";
            space = "read";
            kind = "manga";
            rootPath = "/media/literature/mangas/mangas";
            autoMatchMetadata = true;
          }
        ];
      };
    };
  };
}
