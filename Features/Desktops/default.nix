{
  config,
  lib,
  inputs,
  pkgs,
  ...
}: let
  headless = config.core.headless;
  theming = config.features.theming;
  kde = config.features.kdeDesktop.enable;
  gnome = config.features.gnomeDesktop.enable;
  niri = config.features.niri.enable;
  hasWaylandCompositor = niri || config.features.hyprland.enable || config.features.umbriel.enable;
  desktopManager = kde || gnome;
  noctaliaGreeter = config.features.noctalia.enable && !headless && !desktopManager;
in {
  imports = [ inputs.noctalia-greeter.nixosModules.default ];

  options.features.desktop.output = {
    monitor = lib.mkOption {
      type = lib.types.str;
      default = "eDP-1";
      description = "Primary monitor output name";
    };
    vrr.enable = lib.mkEnableOption "Variable Refresh Rate (Adaptive Sync) on monitors that support it";
    scale = lib.mkOption {
      type = lib.types.nullOr lib.types.float;
      default = null;
      description = "Primary monitor scale factor";
    };
  };

  config = {
    assertions = [
      {
        assertion = !(kde && gnome);
        message = "features.kdeDesktop and features.gnomeDesktop cannot be enabled at the same time";
      }
      {
        assertion = !(config.features.noctalia.enable && config.features.dms-shell.enable);
        message = "features.noctalia and features.dms-shell cannot be enabled at the same time";
      }
    ];

    hjem.users.${config.core.user}.packages = lib.mkIf hasWaylandCompositor (
      with pkgs;
      [
        libnotify
        wl-clipboard
        wl-mirror
        inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default
      ]
    );

    boot.consoleLogLevel = 0;

    services.displayManager.ly = {
      enable = !headless && !desktopManager && !noctaliaGreeter;
      settings = {
        default_input = "password";
        bigclock = true;
        hide_borders = true;
      };
    };

    services.displayManager.sddm = lib.mkIf (!headless && kde) {
      enable = true;
    };

    services.displayManager.gdm.enable = !headless && gnome;

    services.displayManager.defaultSession = lib.mkIf (kde && niri) (lib.mkForce "niri");

    services.greetd.settings = lib.mkIf noctaliaGreeter {
      terminal.vt = 1;
      default_session.user = lib.mkDefault "greeter";
    };

    services.displayManager.noctalia-greeter = lib.mkIf noctaliaGreeter {
      enable = true;
      passwordless-sync-users = [ config.core.user ];
      cursorTheme.package = theming.cursorPackage;
      settings = {
        session.default = "niri";
        user.default = config.core.user;
        cursor = {
          theme = theming.cursorTheme;
          size = theming.cursorSize;
        };
        appearance = {
          scheme = "Synced";
          password_style = "random";
          theme_mode = if theming.darkTheme then "dark" else "light";
          font_family = theming.fontFamily;
        };
      };
    };
  };
}
