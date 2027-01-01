{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  inherit (lib)
    concatMapStrings
    mkDefault
    mkIf
    mkMerge
    optional
    optionals
    ;
  inherit (config.core) gpu headless;
  inherit (gpu) intel;
  nv = gpu.nvidia;
  nvStock = nv.enable && !nv.nouveau.enable;

  blockedNvModules = [
    "nvidia"
    "nvidia_drm"
    "nvidia_modeset"
    "nvidia_uvm"
  ];

  # Pre-Gen 8: i965 only | Gen 8-11: iHD + legacy OpenCL (intel-media-sdk is EOL/CVEs)
  # Gen 12+: iHD + oneVPL (QSV) + current OpenCL
  intelModern = !intel.isLegacy;
  libvaDriver = if intelModern then "iHD" else "i965";

  intelDriverPkgs =
    with pkgs;
    optionals intelModern (
      [ intel-media-driver ]
      ++ (
        if intel.gen12Plus then
          [
            vpl-gpu-rt
            intel-compute-runtime
          ]
        else
          [ intel-compute-runtime-legacy1 ]
      )
    )
    ++ [
      intel-vaapi-driver
      libvdpau-va-gl
    ];

  intelDriverPkgs32 =
    with pkgs.pkgsi686Linux;
    optional intelModern intel-media-driver ++ [ intel-vaapi-driver ];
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
          assertion = nv.nouveau.enable -> nv.enable;
          message = "core.gpu.nvidia.nouveau.enable requires core.gpu.nvidia.enable.";
        }
        {
          assertion = !(nv.nouveau.enable && nv.gpuUnlock.enable);
          message = "core.gpu.nvidia.nouveau.enable cannot be combined with core.gpu.nvidia.gpuUnlock.enable.";
        }
      ];
    }

    (mkIf (nv.enable || intel.enable || gpu.amd) {
      hardware.graphics = {
        enable = true;
        enable32Bit = !headless;
      };
    })

    # ------------------------------------------------- NVIDIA (proprietary/open)
    (mkIf nvStock {
      services.xserver.videoDrivers = [ "nvidia" ];
      hardware = {
        graphics.extraPackages = with pkgs; [ nvidia-vaapi-driver ];
        nvidia-container-toolkit.enable = true;
        nvidia = {
          modesetting.enable = true;
          powerManagement.enable = mkDefault true;
          open = mkDefault true;
          package = mkDefault config.boot.kernelPackages.nvidiaPackages.latest;
          nvidiaSettings = true;
        };
      };
    })

    (mkIf (nvStock && nv.gpuUnlock.enable) (
      let
        upstream = inputs.gpu-unlock.nixosModules.default {
          inherit config lib pkgs;
        };
      in
      upstream
      // {
        boot = upstream.boot // {
          kernelParams = [
            "gpu_unlock.targets=${nv.gpuUnlock.targets}"
            "gpu_unlock.resume=${if nv.gpuUnlock.resume then "1" else "0"}"
          ];
        };
      }
    ))

    # ------------------------------------------------------ NVIDIA (Nouveau/NVK)
    # PengVIn (kernels 7.2-7.4) layers its own patched Nouveau/NVK via VK_DRIVER_FILES.
    (mkIf (nv.enable && nv.nouveau.enable) {
      services.xserver.videoDrivers = [ "modesetting" ];
      boot = {
        kernelModules = [ "nouveau" ];
        kernelParams = [ "nouveau.config=NvGspRm=1" ];
        blacklistedKernelModules = blockedNvModules;
        extraModprobeConfig = concatMapStrings (m: "install ${m} /bin/false\n") blockedNvModules;
      };
      hardware.enableRedistributableFirmware = mkDefault true; # Turing+ GSP firmware
      environment.systemPackages = with pkgs; [
        vulkan-tools
        libva-utils
      ];
    })

    (mkIf gpu.amd {
      hardware.amdgpu.opencl.enable = true;
    })

    (mkIf intel.enable {
      hardware.graphics = {
        extraPackages = intelDriverPkgs;
        extraPackages32 = mkIf (!headless) intelDriverPkgs32;
      };
      environment = {
        sessionVariables.LIBVA_DRIVER_NAME = libvaDriver;
        systemPackages = with pkgs; [
          intel-gpu-tools
          libva-utils
          clinfo
        ];
      };
      # sessionVariables only reach login shells
      systemd.services.jellyfin.environment = mkIf config.services.jellyfin.enable {
        LIBVA_DRIVER_NAME = libvaDriver;
      };
    })
  ];
}
