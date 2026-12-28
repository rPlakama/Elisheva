{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    mkOption
    mkEnableOption
    types
    ;
  inherit (types)
    str
    bool
    int
    enum
    ;

  strOpt =
    default: desc:
    mkOption {
      type = str;
      inherit default;
      description = desc;
    };
in
{
  config.boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;

  options.core = {
    # Generic
    user = strOpt "rplakama" "The primary user";
    ip = strOpt "" "IP";
    headless = mkEnableOption "Is the host a headless device?";
    keyboardLayout = lib.mkOption {
      type = str;
      default = "br";
      description = "Keyboard layout";
    };

    # Laptop stuff

    isLaptop = {
      enable = mkEnableOption "Whether this host is a laptop (enables battery-aware features)";
      usesPPD = mkEnableOption "PPD daemon";
    };

    # gpu
    gpu = {
      amd = mkEnableOption "AMD GPU (RADV/amdgpu)";
      nvidia = {
        enable = mkEnableOption "Nvidia GPU";
        nouveau.enable = mkEnableOption "Open-source Nouveau + Mesa NVK stack instead of proprietary/open NVIDIA modules";
        gpuUnlock = {
          enable = mkEnableOption "Zagitta/gpu-unlock 2.0 via Sticzu/nixos-gpu-unlock (unlocks Tensor Core throughput on RTX 20/30/40 in early initrd)";
          targets = strOpt "all" "PCI targets passed to gpu_unlock.targets (\"all\" or comma-separated PCI BDFs like \"0000:01:00.0\")";
          resume = mkEnableOption "Re-apply gpu_unlock after suspend-to-RAM resume (gpu_unlock.resume=1)";
        };
      };
      intel = {
        enable = mkEnableOption "Intel GPU (i915/Xe)";
        isLegacy = mkEnableOption "Intel GPU legacy drivers (i965 VA-API stack instead of iHD/oneVPL)";
        gen12Plus = mkEnableOption "Intel iGPU is Gen 12 (Tiger Lake / Alder Lake) or newer. Leave false for Gen 8-11 such as Kaby Lake.";
      };
    };
    # Cpu
    cpu = {
      amd = mkEnableOption "AMD CPU (amd_pstate)";
      intel = mkEnableOption "Intel CPU (intel_pstate)";
    };

    # Git
    git.email = strOpt "rPlakama@proton.me" "git cfg email";
    git.user = strOpt "rplakama" "git cfg user";

    domain = strOpt "" "Domain";
    # Zram
    zram = {
      enable = mkOption {
        type = bool;
        default = true;
        description = "Enable zram swap (compressed RAM swap)";
      };
      algorithm = mkOption {
        type = enum [
          "lzo"
          "lzo-rle"
          "lz4"
          "lz4hc"
          "zstd"
          "deflate"
          "842"
        ];
        default = "lz4";
        description = "Compression algorithm for zram";
      };

      size = mkOption {
        type = int;
        default = if config.core.headless then 4048 else 8192;
        description = "Fixed zram size in MiB (default 4048 on headless, 8192 on desktop)";
      };
      priority = mkOption {
        type = int;
        default = 100;
        description = "Priority of zram swap devices (higher = used first, ensures zram is preferred over disk swap)";
      };

      swappiness = mkOption {
        type = int;
        default = 180;
        description = "vm.swappiness value (180 aggressively prefers zram over page cache eviction)";
      };
    };
  };
}
