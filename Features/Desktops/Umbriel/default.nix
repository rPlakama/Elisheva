{
  inputs,
  config,
  lib,
  pkgs,
  ...
}:

let
  inherit (lib)
    mkBefore
    mkEnableOption
    mkIf
    mkMerge
    mkOption
    optionalAttrs
    ;

  tomlFormat = pkgs.formats.toml { };
  featureCall = config.features;
  user = config.core.user;
  theming = featureCall.theming;
  keyboardLayout = config.core.keyboardLayout;
  outputCfg = featureCall.desktop.output;

  wlMirrorCmd = ''spawn src=$(umbriel outputs --json | jq -r ".[] | select(.focused) | .name"); dst=$(umbriel outputs --json | jq -r --arg s "$src" ".[] | select(.name != \$s) | .name | select(test(\"^(HDMI|DP)\"))" | head -n1); if [ -n "$dst" ]; then exec wl-mirror --fullscreen-output "$dst" "$src"; else notify-send "No external display connected"; fi'';
in
{
  options.features.umbriel = {
    enable = mkEnableOption "Umbriel Configuration";
    settings = mkOption {
      type = tomlFormat.type;
      default = { };
      description = "Umbriel configuration settings serialized to TOML via hjem.";
    };
  };

  imports = [
    inputs.umbriel.nixosModules.default
  ];

  config = mkMerge [
    (mkIf featureCall.umbriel.enable {
      hjem.extraModules = [
        inputs.umbriel.hjemModules.default
      ];

      programs.umbriel.enable = true;
      programs.xwayland.enable = true;

      features.umbriel.settings = {
        # System - General
        # mod_key is omitted so Umbriel uses Super natively and Alt when nested (matching Niri)
        general = {
          show_cheatsheet = false;
          xwayland_native_resolution = true;
        };

        # Cursor & Input
        input = {
          cursor = {
            theme = theming.cursorTheme;
            size = theming.cursorSize;
            follows_focus = true;
            warp_on_open = true;
          };

          keyboard = {
            layout = keyboardLayout;
            options = "caps:swapescape";
            repeat_delay = 600;
            repeat_rate = 25;
            track_layout = "global";
            numlock_toggle = true;
          };

          touchpad = {
            tap = true;
            disable_while_typing = true;
            natural_scroll = true;
            sensitivity = 0.1;
            accel_profile = "adaptive";
            scroll_method = "two_finger";
          };

          mouse.sensitivity = -0.5;
        };

        workspaces.back_and_forth = true;

        # Appearance & Layout
        appearance = {
          prefer_no_csd = true;
          border_width = 0;
          corner_radius = 0;

          title_bar.mode = "off";

          blur = {
            enabled = true;
            client_requests = false;
            optimized = true;
            passes = 5;
            radius = 2;
            noise = 0.03;
            brightness = 1.0;
            contrast = 1.0;
            saturation = 1.6;
          };

          shadow = {
            enabled = true;
            offset_x = 0;
            offset_y = 5;
            softness = 10;
          };

          tab_bar = {
            style = "indicator";
            position = "left";
            height = 4;
            hide_when_single = true;
          };
        };

        overview.background_blur = false;

        colors = {
          backdrop = "#080808ff";
          shadow = "#00000070";
          overview.background_tint = "#080808ff";
        };

        layout = {
          mode = "scrolling";
          gap = 5;
          extent_presets = [
            0.333333
            0.666667
          ];

          struts = {
            left = 0;
            right = 0;
            top = 0;
            bottom = 0;
          };

          scrolling = {
            default_extent_fraction = 0.333333;
            center_focused = "never";
            center_underfull_strip = false;
          };
        };

        # Output
        output.${outputCfg.monitor} =
          optionalAttrs (outputCfg.scale != null) {
            scale = outputCfg.scale;
          }
          // optionalAttrs outputCfg.vrr.enable {
            vrr = "always";
          };

        # Animations (Niri 452ms * 0.8 slowdown = 362ms)
        animation = {
          enabled = true;
          duration_ms = 362;
          curve = "0.2,1.0,0.2,1.0";
        };

        # Window Rules
        window_rule = mkBefore [
          {
            blur = true;
            blur_popups = true;
          }
          {
            match.is_focused = false;
            opacity = 0.92;
          }
          {
            match = {
              app_id = "steam";
              title = "^notificationtoasts_\\d+_desktop$";
            };
            default_position = {
              x = 10;
              y = 10;
              anchor = "bottom_right";
            };
            default_focused = false;
          }
          {
            match.title = "^Picture in picture$";
            default_floating = true;
            default_floating_size_px = {
              width = 480;
              height = 270;
            };
            default_position = {
              x = 10;
              y = 10;
              anchor = "bottom_left";
            };
          }
          {
            match = {
              app_id = "helium";
              title = "^Picture-in-Picture";
            };
            default_floating = true;
            default_position = {
              x = 20;
              y = 20;
              anchor = "bottom_left";
            };
          }
        ];

        # Keybinds
        keybinds = {
          # Applications
          "Mod+Return" = {
            action = "spawn foot";
            repeat = false;
          };
          "Mod+Y" = {
            action = "spawn foot -e yazi";
            repeat = false;
          };
          "Mod+Shift+W" = {
            action = "column-toggle-tabbed";
            repeat = false;
          };
          "Ctrl+Alt+L" = "column-focus-tab-next";
          "Ctrl+Alt+H" = "column-focus-tab-previous";
          "Ctrl+Alt+Shift+L" = "column-move-tab-next";
          "Ctrl+Alt+Shift+H" = "column-move-tab-previous";
          "Mod+W" = {
            action = "window-close";
            repeat = false;
          };
          "Mod+P" = {
            action = wlMirrorCmd;
            repeat = false;
          };

          # System Overlays
          "Mod+Tab" = {
            action = "overview-toggle";
            repeat = false;
          };

          # Workspaces
          "Mod+1" = "workspace-switch --index 1";
          "Mod+2" = "workspace-switch --index 2";
          "Mod+3" = "workspace-switch --index 3";
          "Mod+4" = "workspace-switch --index 4";
          "Mod+5" = "workspace-switch --index 5";
          "Mod+6" = "workspace-switch --index 6";
          "Mod+7" = "workspace-switch --index 7";
          "Mod+8" = "workspace-switch --index 8";
          "Mod+9" = "workspace-switch --index 9";
          "Mod+0" = "workspace-switch --index 10";

          # Navigation
          "Mod+H" = "window-focus-left";
          "Mod+J" = "window-focus-or-workspace-down";
          "Mod+K" = "window-focus-or-workspace-up";
          "Mod+L" = "window-focus-right";
          "Mod+BracketLeft" = "window-consume-or-expel-left";
          "Mod+BracketRight" = "window-consume-or-expel-right";

          # Swapping
          "Mod+Ctrl+H" = "window-swap-left";
          "Mod+Ctrl+J" = "window-move-down";
          "Mod+Ctrl+K" = "window-move-up";
          "Mod+Ctrl+L" = "window-swap-right";

          # Moving
          "Mod+Shift+H" = "column-move-left";
          "Mod+Shift+J" = "column-move-to-workspace-next";
          "Mod+Shift+K" = "column-move-to-workspace-previous";
          "Mod+Shift+L" = "column-move-right";

          # Layout & Sizing
          "Mod+C" = "column-center";
          "Mod+Shift+C" = "window-center";
          "Mod+F" = {
            action = "window-toggle-maximize";
            repeat = false;
          };
          "Mod+Shift+F" = {
            action = "window-toggle-fullscreen";
            repeat = false;
          };
          "Mod+Q" = "window-modify-secondary-extent +0.25";
          "Mod+E" = "window-modify-secondary-extent -0.25";
          "Mod+R" = "window-cycle-primary-extent-back";
          "Mod+Shift+R" = "window-cycle-primary-extent";

          # Hardware & Media
          "XF86AudioRaiseVolume" = {
            action = "spawn wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+";
            allow_when_locked = true;
          };
          "XF86AudioLowerVolume" = {
            action = "spawn wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%-";
            allow_when_locked = true;
          };
          "XF86AudioMute" = {
            action = "spawn wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
            allow_when_locked = true;
            repeat = false;
          };

          "Ctrl+Alt+M" = {
            action = "spawn echo run-shortcut:toggleMute | nc -U -w1 $XDG_RUNTIME_DIR/vesktop.sock";
            repeat = false;
          };
          "Ctrl+Alt+K" = {
            action = "keyboard-layout-next";
            repeat = false;
          };
        };
      };

      hjem.users.${user}.programs.umbriel = {
        enable = true;
        settings = featureCall.umbriel.settings;
      };
    })
  ];
}
