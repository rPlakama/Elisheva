{
  config,
  lib,
  pkgs,
  ...
}:
let
  featureCall = config.features;
  user = config.core.user;

  mkBot =
    {
      description,
      dir,
      binary,
      path,
    }:
    {
      inherit description path;
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];

      serviceConfig = {
        ExecStart = "/home/${user}/ascending-bots/${dir}/${binary}";
        WorkingDirectory = "/home/${user}/ascending-bots/${dir}";
        User = user;
        Restart = "on-failure";
        RestartSec = "5s";
      };
    };
in
{
  options.features.bots = {
    enable = lib.mkEnableOption "Bots Configuration";
    whatsapp-bot.enable = lib.mkEnableOption "Enable WhatsApp Bot";
    oxydo-bot.enable = lib.mkEnableOption "Enable Oxydo Bot";
  };

  config = lib.mkIf featureCall.bots.enable {
    features.preservation.home.directories = [ "ascending-bots" ];

    systemd.services = lib.mkMerge [
      (lib.mkIf featureCall.bots.whatsapp-bot.enable {
        whatsapp-bot = mkBot {
          description = "WhatsApp Bot";
          dir = "whatsapp-bot";
          binary = "whatsapp-summarizer-linux-amd64";
          path = with pkgs; [
            ffmpeg
            imagemagick
            libwebp
          ];
        };
      })

      (lib.mkIf featureCall.bots.oxydo-bot.enable {
        oxydo-bot = mkBot {
          description = "Oxydo Bot";
          dir = "oxydo-bot";
          binary = "oxydo-bot";
          path = with pkgs; [
            ffmpeg
            libwebp
          ];
        };
      })
    ];
  };
}
