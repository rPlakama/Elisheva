{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.features.galleryDl;
  user = config.core.user;
  downloadPath = "/media/literature/mangas/mangas";

  galleryDlConfig = {
    extractor = {
      base-directory = downloadPath;
      archive = "${downloadPath}/.archive.sqlite3";
      rate = "1.5M";

      sleep = "2.0-4.5";
      sleep-request = "0.5-2.0";
      sleep-extractor = "1.0-3.0";
      sleep-chapter = "05.0-10.0";
      sleep-gallery = "15.0-35.0";

      user-agent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36";
      headers = {
        Accept = "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7";
        Accept-Language = "pt-BR,pt;q=0.9,en-US;q=0.8,en;q=0.7";
        Accept-Encoding = "gzip, deflate, br";
        "sec-ch-ua" = "\"Chromium\";v=\"124\", \"Google Chrome\";v=\"124\", \"Not-A.Brand\";v=\"99\"";
        "sec-ch-ua-mobile" = "?0";
        "sec-ch-ua-platform" = "\"Windows\"";
        "sec-fetch-dest" = "document";
        "sec-fetch-mode" = "navigate";
        "sec-fetch-site" = "none";
        "sec-fetch-user" = "?1";
        "upgrade-insecure-requests" = "1";
        "priority" = "u=0, i";
        DNT = "1";
      };
      postprocessors = [
        {
          name = "zip";
          extension = "cbz"; # Better accepted by Kavita
          mode = "after";
        }
      ];
      mangafire = {
        lang = "pt-br";
      };
      weebcentral = {
        directory = [
          "{manga}"
          "Chapter {chapter:>03}{chapter_minor}"
        ];
        filename = "{page:>03}.{extension}";
      };
    };
    downloader = {
      retries = 5;
      timeout = 10.0;
      rate = "1.5M";
      retry-codes = [
        429
        503
        403
        520
      ];
    };
  };
  urlEntryType = lib.types.either lib.types.str (
    lib.types.submodule {
      options = {
        url = lib.mkOption {
          type = lib.types.str;
          description = "Manga URL to download";
        };
        lang = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          description = "Optional language override for this URL (e.g. \"en\", \"pt-br\")";
        };
      };
    }
  );
in
{
  options.features.galleryDl = {
    enable = lib.mkEnableOption "gallery-dl manga downloader (Direct connection with stealth/slow intervals)";
    urls = lib.mkOption {
      type = lib.types.listOf urlEntryType;
      default = [ ];
      description = "List of manga URLs (or { url, lang } attrsets) to download daily";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      gallery-dl
    ];

    hjem.users.${user}.xdg.config.files."gallery-dl/config.json".text = builtins.toJSON galleryDlConfig;

    systemd.services.gallery-dl = {
      description = "gallery-dl Manga Downloader (Stealth Mode)";
      path = with pkgs; [
        p7zip
        zip
      ];
      serviceConfig = {
        Type = "oneshot";
        User = user;
        ExecStart = pkgs.writeShellScript "gallery-dl-run" ''
          status=0
          ${lib.concatMapStringsSep "\n" (
            entry:
            let
              url = if builtins.isString entry then entry else entry.url;
              lang = if builtins.isString entry then null else entry.lang;
              langArgs = lib.optionalString (
                lang != null
              ) " -o extractor.mangafire.lang=${lib.escapeShellArg lang} -o extractor.lang=${lib.escapeShellArg lang}";
            in
            "${pkgs.gallery-dl}/bin/gallery-dl --config /home/${user}/.config/gallery-dl/config.json${langArgs} ${lib.escapeShellArg url} || status=1"
          ) cfg.urls}
          exit $status
        '';
        StandardOutput = "journal";
        StandardError = "journal";
      };
    };

    systemd.timers.gallery-dl = {
      description = "Once a day";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "00:00";
        Persistent = true;
      };
    };
  };
}
