{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  inherit (lib)
    mkDefault
    mkMerge
    mkIf
    optional
    optionals
    optionalString
    ;
  gpu = config.core.gpu;
  nv = gpu.nvidia;
  intel = gpu.intel;

  # Intel generations and what each one needs:
  #   isLegacy  (pre-Gen 8, before Broadwell) : i965 only
  #   default   (Gen 8-11, Broadwell..Ice Lake, e.g. Kaby Lake i5-7600)
  #                                            : iHD + legacy compute runtime, VAAPI only
  #   gen12Plus (Tiger Lake / Alder Lake and newer)
  #                                            : iHD + oneVPL (QSV) + current compute runtime
  # intel-media-sdk (QSV for Gen 8-11) is EOL with CVEs, so it is intentionally not used.
  intelModern = !intel.isLegacy;

  intelDriverPkgs =
    with pkgs;
    (optionals intelModern [ intel-media-driver ]) # iHD, VAAPI (Broadwell+)
    ++ (optionals (intelModern && !intel.gen12Plus) [
      intel-compute-runtime-legacy1 # OpenCL for Gen 8-11, used by tone mapping
    ])
    ++ (optionals (intelModern && intel.gen12Plus) [
      vpl-gpu-rt # oneVPL runtime (QSV on Gen 12+)
      intel-compute-runtime # OpenCL for Gen 12+
    ])
    ++ [
      intel-vaapi-driver # i965, legacy and fallback driver
      libvdpau-va-gl # VDPAU via VA-API
    ];

  intelDriverPkgs32 = (optionals intelModern [ pkgs.pkgsi686Linux.intel-media-driver ]) ++ [
    pkgs.pkgsi686Linux.intel-vaapi-driver
  ];

  libvaDriver = if intel.isLegacy then "i965" else "iHD";
in
{
  imports = [
    inputs.chaotic.nixosModules.default
  ];

  config = mkMerge [
    {
      assertions = [
        {
          assertion = nv.gpuUnlock.enable -> nv.enable;
          message = "core.gpu.nvidia.gpuUnlock.enable requires core.gpu.nvidia.enable.";
        }
        {
          assertion = nv.nvdriver.enable -> nv.enable;
          message = "core.gpu.nvidia.nvdriver.enable requires core.gpu.nvidia.enable.";
        }
      ];
    }

    # ---------------------------------------------------------------- NVIDIA
    (mkIf nv.enable {
      services.xserver.videoDrivers = [ "nvidia" ];
      hardware = {
        graphics = {
          enable = true;
          extraPackages = with pkgs; [ nvidia-vaapi-driver ];
        };
        nvidia-container-toolkit.enable = true;
        nvidia = {
          modesetting.enable = true;
          powerManagement.enable = mkDefault (!nv.nvdriver.enable);
          open = mkDefault (!nv.nvdriver.enable);
          package = mkDefault (
            if nv.nvdriver.enable then
              if nv.nvdriver.package != null then
                nv.nvdriver.package
              else
                config.boot.kernelPackages.nvidiaPackages.legacy_580
            else
              config.boot.kernelPackages.nvidiaPackages.latest
          );
          nvidiaSettings = true;
        };
      };
    })

    (mkIf (nv.enable && nv.gpuUnlock.enable) (
      let
        upstream = inputs.gpu-unlock.nixosModules.default {
          inherit config lib pkgs;
        };
      in
      (removeAttrs upstream [ "boot" ])
      // {
        boot = (removeAttrs upstream.boot [ "kernelParams" ]) // {
          kernelParams = [
            "gpu_unlock.targets=${nv.gpuUnlock.targets}"
            "gpu_unlock.resume=${if nv.gpuUnlock.resume then "1" else "0"}"
          ];
        };
      }
    ))

    (mkIf (nv.enable && nv.nvdriver.enable) (
      let
        kernel = config.boot.kernelPackages.kernel;
        rustTarget =
          if pkgs.stdenv.hostPlatform.isAarch64 then
            "aarch64-unknown-none"
          else
            "x86_64-unknown-none";
        toolchainToml = (builtins.fromTOML (builtins.readFile "${inputs.nvdriver}/rust-toolchain.toml")).toolchain;
        rustBin = inputs.rust-overlay.lib.mkRustBin { } pkgs;
        rustToolchain = rustBin.fromRustupToolchain {
          channel = toolchainToml.channel;
          profile = "minimal";
          targets = [ rustTarget ];
        };

        nvdriverModule = pkgs.stdenv.mkDerivation {
          pname = "nvdriver";
          version = "0.1.0-unstable-${inputs.nvdriver.shortRev or "dirty"}";
          src = inputs.nvdriver;

          nativeBuildInputs = kernel.moduleBuildDependencies ++ [
            pkgs.python3
            pkgs.kmod
            rustToolchain
          ];

          dontStrip = true;
          hardeningDisable = [ "pic" ];

          buildPhase = ''
            runHook preBuild
            make modules \
              KERNEL_SOURCES=${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
              RUSTC=${rustToolchain}/bin/rustc
            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall
            make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
              M="$PWD/kernel-open" \
              ${lib.escapeShellArgs config.boot.kernelPackages.kernelModuleMakeFlags} \
              INSTALL_MOD_PATH="$out" INSTALL_MOD_DIR=extra DEPMOD=true modules_install
            runHook postInstall
          '';
        };

        nvdriverPreGspFirmware = pkgs.runCommand "nvdriver-pre-gsp-firmware" { } ''
          mkdir -p $out/lib/firmware/nvidia-rs
          cp -r ${nv.nvdriver.preGspFirmware}/. $out/lib/firmware/nvidia-rs/
        '';

        waitDevScript = pkgs.writeShellScript "nvdriver-wait-dev" ''
          for _ in $(${pkgs.coreutils}/bin/seq 1 60); do
            [ -c /dev/nvidia-rs-rmapi-ctl ] && exit 0
            ${pkgs.coreutils}/bin/sleep 1
          done
          exit 1
        '';
      in
      {
        boot = {
          extraModulePackages = [ nvdriverModule ];
          kernelModules = [
            "nvidia_rs"
          ]
          ++ optionals nv.nvdriver.desktopKms [
            "nvidia_rs_modeset"
            "nvidia_rs_drm"
          ];
          blacklistedKernelModules = [
            "nouveau"
            "nvidia"
            "nvidia_uvm"
            "nvidia_modeset"
            "nvidia_drm"
          ];
          extraModprobeConfig = ''
            install nvidia /bin/false
            install nvidia_drm /bin/false
            install nvidia_modeset /bin/false
            install nvidia_uvm /bin/false
            alias char-major-195-* nvidia_rs
            options nvidia_rs ${nv.nvdriver.modprobeArgs}
          ''
          + optionalString nv.nvdriver.desktopKms ''
            options nvidia_rs_drm modeset=1
          '';
        };

        hardware = {
          firmware = optional (nv.nvdriver.preGspFirmware != null) nvdriverPreGspFirmware;
          nvidia-container-toolkit.mounts = mkIf config.hardware.nvidia-container-toolkit.enable [
            {
              hostPath = "/dev/char";
              containerPath = "/dev/char";
              mountOptions = [
                "ro"
                "nosuid"
                "rbind"
              ];
            }
          ];
        };

        services.udev.extraRules = ''
          # nvdriver character devices and /dev/char/195:* symlinks for NVML/CDI
          KERNEL=="nvidia-rs-rmapi-ctl", MODE="0666", SYMLINK+="char/195:255"
          KERNEL=="nvidia-rs-uvm", MODE="0666", SYMLINK+="char/504:0"
          KERNEL=="nvidia-rs-modeset", MODE="0666", SYMLINK+="char/195:254"
          KERNEL=="nvidia-rs-rmapi-gpu[0-9]*", MODE="0666", SYMLINK+="char/195:%n"
          # Standalone DRM KMS/render nodes exposed by nvidia_rs_drm
          SUBSYSTEM=="drm", KERNEL=="card[0-9]*", DRIVERS=="nvidia_rs", MODE="0660", TAG+="uaccess"
          SUBSYSTEM=="drm", KERNEL=="renderD[0-9]*", DRIVERS=="nvidia_rs", MODE="0666", TAG+="uaccess"
        '';

        systemd.services = {
          nvdriver-devnodes = {
            description = "Bind-mount nvidia_rs character devices onto /dev/nvidia*";
            wantedBy = [ "multi-user.target" ];
            after = [
              "systemd-modules-load.service"
              "systemd-udev-trigger.service"
            ];
            before = [
              "docker.service"
              "podman.service"
              "containerd.service"
              "nvidia-container-toolkit-cdi-generator.service"
              "nvidia-persistenced.service"
              "display-manager.service"
            ];
            path = with pkgs; [
              bash
              coreutils
              util-linux
              gawk
            ];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStartPre = "${waitDevScript}";
              ExecStart = "${pkgs.bash}/bin/bash ${inputs.nvdriver}/tools/bind_dev_nodes.sh --bind";
              ExecStop = "${pkgs.bash}/bin/bash ${inputs.nvdriver}/tools/bind_dev_nodes.sh --unbind";
            };
          };

          nvidia-container-toolkit-cdi-generator = mkIf config.hardware.nvidia-container-toolkit.enable {
            after = [ "nvdriver-devnodes.service" ];
            wants = [ "nvdriver-devnodes.service" ];
          };
        };
      }
    ))

    # ---------------------------------------------------- Shared (Intel / AMD)
    (mkIf (intel.enable || gpu.amd) {
      hardware.graphics = {
        enable = true;
        enable32Bit = !config.core.headless;
      };
    })

    # ------------------------------------------------------------------- AMD
    (mkIf gpu.amd {
      hardware.amdgpu.opencl.enable = true;
    })

    # ----------------------------------------------------------------- Intel
    (mkIf intel.enable {
      hardware.graphics = {
        extraPackages = intelDriverPkgs;
        extraPackages32 = mkIf (!config.core.headless) intelDriverPkgs32;
      };

      environment = {
        sessionVariables.LIBVA_DRIVER_NAME = libvaDriver;
        systemPackages = with pkgs; [
          intel-gpu-tools # intel_gpu_top, monitor transcodes
          libva-utils # vainfo, verify VA-API profiles
          clinfo # verify OpenCL
        ];
      };

      # sessionVariables only reach login shells; the Jellyfin unit needs its own copy.
      systemd.services.jellyfin.environment = mkIf config.services.jellyfin.enable {
        LIBVA_DRIVER_NAME = libvaDriver;
      };
    })
  ];
}
