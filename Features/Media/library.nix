{
  lib,
  config,
  inputs,
  ...
}:
let
  featureCall = config.features;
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
    luthesca.enable = lib.mkEnableOption "Luthesca, a personal Library.";
  };
  config = lib.mkIf featureCall.library.enable (
    lib.mkMerge [
      {
        features = {
          preservation.system.directories = [ featureCall.library.downloadPath ];
        };
      }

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
    ]
  );
}
