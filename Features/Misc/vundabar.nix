{
  config,
  lib,
  inputs,
  ...
}:
let
  featureCall = config.features;
  nv = config.core.gpu.nvidia;
  vundabarPort = 9882;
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
    };
    services.vundabar = {
      enable = true;
      port = vundabarPort;
      group = "media";
      hwTranscode = if nv then "nvenc" else "vaapi";
      libraries = [

        {
          name = "Series";
          space = "watch";
          kind = "series";
          rootPath = "/media/series";
        }

        {
          name = "Films";
          space = "watch";
          kind = "films";
          rootPath = "/media/films";
        }

        {
          name = "Novels";
          space = "read";
          kind = "novels";
          rootPath = "/media/literature/novels";
        }

        {
          name = "Manga";
          space = "read";
          kind = "manga";
          rootPath = "/media/literature/mangas/mangas";
        }
      ];

    };
  };
}
