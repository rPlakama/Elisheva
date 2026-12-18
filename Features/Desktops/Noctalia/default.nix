{
  config,
  lib,
  inputs,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkEnableOption
    mkIf
    ;

  user = config.core.user;
  featureCall = config.features;
  theming = featureCall.theming;

  fontFamily = theming.fontFamily;
  barRadius = 0;
  barOpacity = 0.95;

  widgetsGroupOpacity = 0.0;
  widgetsGroupSpacing = 6.0;
  widgetsGroupRadius = 3.0;
in
{
  options.features.noctalia.enable = mkEnableOption "Enable Noctalia Desktop Shell.";

  config = mkIf featureCall.noctalia.enable {
    assertions = [
      {
        assertion = featureCall.niri.enable || featureCall.umbriel.enable || featureCall.hyprland.enable;
        message = "noctalia requires niri, umbriel, or hyprland";
      }
    ];

    nix.settings = {
      extra-substituters = [ "https://noctalia.cachix.org" ];
      extra-trusted-public-keys = [
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      ];
    };
    services.ddccontrol.enable = true;

    features.graphicalPkgs.foot.theme = [
      "include=/home/${user}/.config/foot/themes/noctalia"
    ];

    features.umbriel.settings = mkIf featureCall.umbriel.enable {
      window_rule = [
        {
          match = {
            app_id = "^foot$";
            title = "^btop-systemd-inhibit$";
          };
          default_focused = true;
          default_scrolling_extent = 0.6;
        }
      ];

      layer_rule = [
        {
          match.namespace = ''^noctalia-(bar-[^"]+|notification|dock|panel|attached-panel|osd|desktop-widget-[^"]*)$'';
          blur = true;
          blur_ignore_alpha = 0.4;
          blur_popups = true;
        }
        {
          match.namespace = "^noctalia-(notification|dock|panel|attached-panel|osd)$";
          blur_optimized = false;
        }
      ];

      keybinds = {
        "Ctrl+Alt+A" = {
          action = "spawn noctalia msg panel-toggle control-center";
          repeat = false;
        };
        "Ctrl+Alt+S" = {
          action = "spawn noctalia msg panel-toggle session";
          repeat = false;
        };
        "Ctrl+Alt+W" = {
          action = "spawn noctalia msg panel-toggle wallpaper";
          repeat = false;
        };
        "Ctrl+Alt+D" = {
          action = "spawn noctalia msg wallpaper-random";
          repeat = false;
        };
        "Ctrl+Alt+Q" = {
          action = "spawn noctalia msg power-cycle";
          repeat = false;
        };
        "Mod+Space" = {
          action = "spawn noctalia msg panel-toggle launcher";
          repeat = false;
        };
        "Mod+V" = {
          action = "spawn noctalia msg panel-toggle clipboard";
          repeat = false;
        };
        "Print" = {
          action = "spawn noctalia msg screenshot-region";
          repeat = false;
        };
        "XF86MonBrightnessUp" = {
          action = "spawn noctalia msg brightness-up";
          allow_when_locked = true;
        };
        "XF86MonBrightnessDown" = {
          action = "spawn noctalia msg brightness-down";
          allow_when_locked = true;
        };
      };
    };
    # Hjem block starts --
    hjem = {
      extraModules = [
        inputs.noctalia.hjemModules.default
      ];

      users.${user} = {
        packages = [
          inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default
          pkgs.ddcutil
        ];

        xdg.config.files =
          lib.optionalAttrs featureCall.niri.enable {
            "niri/noctaliaBinds.kdl".source = ./NoctaliaBinds.kdl;
          }
          // lib.optionalAttrs featureCall.hyprland.enable {
            "hypr/noctaliaBinds.lua".source = ./noctaliaBinds.lua;
          };

        files.".local/state/noctalia/noctalia-inhibit.fish" = {
          source = ./noctalia-inhibit.fish;
          executable = true;
        };

        programs.noctalia = {
          enable = true;
          systemd.enable = true;
          settings = {
            shell = {
              auto_sync = true;
              launch_apps_as_systemd_services = true;
              corner_radius_scale = 0.25;
              font_family = fontFamily;
              niri_overview_type_to_launch_enabled = true;
              password_style = "random";
              polkit_agent = true;
              animation.speed = 0.8;
              screen_corners.size = 13;
              panel = {
                session_placement = "floating";
                session_position = "center";
                transparency_mode = "soft";
                wallpaper_placement = "floating";
                wallpaper_position = "center";
              };
            };
            keybinds = {
              left = [ "Ctrl+h" ];
              right = [ "Ctrl+l" ];
              up = [
                "Ctrl+k"
                "Ctrl+p"
              ];
              down = [
                "Ctrl+j"
                "Ctrl+n"
              ];
            };
            theme = {
              source = "wallpaper";
              community_palette = "Cream Autumn";
              wallpaper_scheme = "m3-rainbow";
              mode = if theming.darkTheme then "dark" else "light";
              templates = {
                community_ids = [
                  "yazi"
                ];
                builtin_ids = [
                  "luciole"
                  "foot"
                  "gtk3"
                  "btop"
                  "gtk4"
                  "qt"
                ];
              };
            };
            wallpaper = {
              enabled = true;
              transition_on_startup = true;
            };
            location.auto_locate = true;
            lockscreen = {
              transition = [ "zoom" ];
              transition_duration = 500;
              blurred_desktop = false;
              blur_intensity = 0.65;
              tint_intensity = 0.0;
            };
            idle = {
              behavior = {
                lock = {
                  action = "lock";
                  enabled = true;
                  timeout = 600;
                };
                screen-off = {
                  action = "screen_off";
                  enabled = true;
                  timeout = 660;
                };
                lock-and-suspend = {
                  action = "lock_and_suspend";
                  enabled = true;
                  timeout = 900;
                };
              };
            };
            brightness.enable_ddcutil = true;
            bar.default = {
              margin_edge = 7;
              background_opacity = barOpacity;
              font_family = fontFamily;
              position = "top";
              radius = barRadius;
              margin_ends = 30;
              capsule = false;
              capsule_radius = barRadius;
              capsule_opacity = 0.0;
              start = [ "group:g5" ];
              center = [ "group:g6" ];
              end = [
                "group:g4"
                "group:g1"
              ];
              capsule_group = [
                {
                  fill = "surface_container";
                  id = "g1";
                  members = [
                    "bluetooth"
                    "battery"
                    "spacer_5"
                    "notifications"
                    "volume"
                    "network"
                  ];
                  opacity = widgetsGroupOpacity;
                  padding = widgetsGroupSpacing;
                  radius = widgetsGroupRadius;
                }
                {
                  fill = "surface_container";
                  id = "g4";
                  members = [
                    "tray"
                  ];
                  opacity = widgetsGroupOpacity;
                  padding = widgetsGroupSpacing;
                  radius = widgetsGroupRadius;
                }
                {
                  fill = "on_secondary";
                  foreground = "on_surface";
                  id = "g5";
                  members = [
                    "weather"
                    "systemd-inhibit"
                    "workspaces"
                    "keyboard_layout"
                    "privacy"
                    "taskbar"

                  ];
                  opacity = widgetsGroupOpacity;
                  padding = widgetsGroupSpacing;
                  radius = widgetsGroupRadius;
                }
                {
                  fill = "surface_container";
                  id = "g6";
                  members = [
                    "cpu"
                    "ram"
                    "audio_visualizer"
                    "clock"
                    "spacer_4"
                  ];
                  opacity = widgetsGroupOpacity;
                  padding = widgetsGroupSpacing;
                  radius = widgetsGroupRadius;
                }
              ];
            };
            control_center.shortcuts = [
              { type = "wifi"; }
              { type = "bluetooth"; }
              { type = "caffeine"; }
              { type = "notification"; }
              { type = "mic_mute"; }
              { type = "system"; }
            ];
            widget = {
              cpu.show_value = false;
              ram.show_value = false;
              audio_visualizer = {
                mirroed = false;
                width = 60;
              };

              spacer_3.type = "spacer";
              spacer_4.type = "spacer";
              spacer_5.type = "spacer";

              systemd-inhibit = {
                glyph = "eye-star";
                tooltip = "Calls a btop with systemd-inhibit";
                type = "custom_button";
                actions.left = "exec /home/${user}/.local/state/noctalia/noctalia-inhibit.fish";
              };

              launcher.glyph = "snowflake";
              workspaces = {
                hide_when_empty = true;
                show_labels = false;
                pill_scale = 0.85;
              };
              clock = {
                vertical_format = "{:%H\\n%M}";
              };
              weather = {
                show_condition = false;
                show_temperature = false;
              };
              network = {
                scale = 1.05;
                show_label = false;
              };
              volume.show_label = false;
              battery = {
                display_mode = "graphic";
                font_scale = 1.4;
                capsule_radius = barRadius;
                scale = 0.70;
                show_label = false;
                hide_when_full = false;
              };
              bluetooth = { };
              control-center = {
                glyph = "topology-star-3";
                scale = 0.9;
              };
              keyboard_layout = {
                hide_when_single_layout = true;
              };
              media = {
                art_size = 96.0;
                hide_when_no_media = true;
                max_length = 800;
                title_scroll = "on_hover";
              };
              brightness.show_label = false;
              privacy.hide_inactive = true;
              spacer_2.type = "spacer";
              taskbar = {
                inactive_opacity = 0.74;
                show_active_indicator = false;
              };
            };
          };
        };
      };
    };
  };
  # Hjem block ends
}
