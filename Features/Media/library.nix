{
  lib,
  config,
  inputs,
  ...
}:
let
  featureCall = config.features;
  kavitaPort = 3034;
  suwayomiPort = 4567;
  suwayomiDataDir = "/var/lib/suwayomi";
  ao3instanceport = 8099;
  stumpPort = 10801;
  luthescaPort = 8123;
in
{
  imports = [
    inputs.luthesca.nixosModules.default
    inputs.ao3instance.nixosModules.default
  ];

  options.features.library = {
    enable = lib.mkEnableOption "Library Master Switch";
    downloadPath = lib.mkOption {
      type = lib.types.str;
      default = "/media/literature/mangas";
      description = "Download path for library downloads";
    };
    kavita.enable = lib.mkEnableOption "Kavita self-hosted digital library";
    stump.enable = lib.mkEnableOption "Stump free and open source comics, manga and digital book server with OPDS support";
    suwayomi.enable = lib.mkEnableOption "Suwayomi-Server (Tachidesk) manga reader";
    ao3instance.enable = lib.mkEnableOption "AO3 instance";
    luthesca.enable = lib.mkEnableOption "Luthesca, a personal Library.";
  };
  config = lib.mkIf featureCall.library.enable (
    lib.mkMerge [
      {
        features = {
          preservation.system.directories = [ featureCall.library.downloadPath ];
        };
      }
      (lib.mkIf featureCall.library.stump.enable {
        features = {
          mediaPermissions = {
            enable = true;
            writableServices = [ "stump" ];
          };
          preservation.system.directories = [ "/var/lib/stump" ];
          unifiedDNS.proxyServices.stump = {
            port = stumpPort;
            icon = "sh-stump";
            description = "Comics, manga and digital book server";
          };
        };
        services.stump = {
          enable = true;
          group = "media";
          port = stumpPort;
          environment.STUMP_TRUST_PROXY_HEADERS = "true";
        };
      })
      (lib.mkIf featureCall.library.kavita.enable {
        sops.secrets."kavita/token" = {
          owner = "kavita";
        };
        features = {
          mediaPermissions.enable = true;
          preservation.system.directories = [ "/var/lib/kavita" ];
          unifiedDNS.proxyServices.kavita = {
            port = kavitaPort;
            icon = "sh-kavita";
            description = "Ebook and manga library";
          };
        };
        systemd.services.kavita.serviceConfig.SupplementaryGroups = [ "media" ];
        services.kavita = {
          enable = true;
          settings = {
            Port = kavitaPort;
            TokenKey = "@token_key@";
          };
          credentials.token_key = config.sops.secrets."kavita/token".path;
        };
      })
      (lib.mkIf featureCall.library.suwayomi.enable {
        features.mediaPermissions.containers.suwayomi-server = {
          user = "suwayomi";
          uid = 2002;
          image = "ghcr.io/suwayomi/suwayomi-server:latest";
          port = suwayomiPort;
          containerPort = suwayomiPort;
          dataDir = suwayomiDataDir;
          dataDirMode = "2770";
          volumes = [
            "${featureCall.library.downloadPath}:/home/suwayomi/.local/share/Tachidesk/downloads"
            "${suwayomiDataDir}:/home/suwayomi/.local/share/Tachidesk"
          ];
          environment = {
            FLARESOLVERR_ENABLED = "true";
            FLARESOLVERR_URL = "http://host.docker.internal:${toString config.services.flaresolverr.port}";
          };
          extraOptions = [ "--add-host=host.docker.internal:host-gateway" ];
          proxyName = "suwayomi";
          icon = "sh-suwayomi";
          description = "Manga reader (Suwayomi-Server)";
        };
      })

      (lib.mkIf featureCall.library.luthesca.enable {
        features = {
          preservation.system.directories = [ "/var/lib/luthesca" ];
          unifiedDNS.proxyServices.luthesca.port = luthescaPort;
        };

        services.luthesca = {
          enable = true;
          port = luthescaPort;
          openFirewall = false;

          settings.library = {

            Mangas = {
              type = "manga";
              path = "/media/literature/mangas/mangas";
            };

            Novels = {
              type = "novel";
              path = "/media/literature/novels";
            };
          };
        };

      })
      (lib.mkIf featureCall.library.ao3instance.enable {
        features = {
          preservation.system.directories = [ "/var/lib/ao3instance" ];
          unifiedDNS.proxyServices.ao3instance = {
            port = ao3instanceport;
            icon = "s-ao3";
            description = "ao3 instance";
          };
        };
        services.ao3instance = {
          enable = true;
          dataDir = "/var/lib/ao3instance";
          writesEnabled = true;
          port = ao3instanceport;
        };
      })
    ]
  );
}
