{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.features.eacv2;
  useLanzaboote = config.features.lanzaboote.enable;
  espPath = config.boot.loader.efi.efiSysMountPoint;

  # Upstream chaotic-cx/nyx unpacks Arch's linux-cachyos-eac without running depmod.
  # When boot.extraModulePackages is empty, NixOS's aggregateModules symlinks the kernel's
  # read-only modules dir and skips depmod, causing modprobe in modules-shrunk to fail.
  # Running depmod in postInstall only generates index files (never modifies .ko.zst signatures or bzImage).
  eacKernelPkg = pkgs.linuxPackages_cachyos-eac-bin.extend (
    _final: prev: {
      kernel = prev.kernel.overrideAttrs (old: {
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.kmod ];
        postInstall = (old.postInstall or "") + ''
          chmod u+w "$out/lib/modules/${prev.kernel.modDirVersion}"
          depmod -b "$out" "${prev.kernel.modDirVersion}"
        '';
      });
    }
  );
  eacKernel = eacKernelPkg.kernel;
  eacSdbootEfi = "${pkgs.systemd-boot-cachyos-signed}/systemd-bootx64.efi.signed";
  eacEnroll = pkgs.linux_cachyos-eac-bin.enroll;

  eacStatus = pkgs.writeShellApplication {
    name = "eac-status";
    runtimeInputs = with pkgs; [
      coreutils
      efibootmgr
      gnugrep
      systemd
      sbctl
    ];
    text = ''
      echo "=== Kernel ==="
      uname -r
      echo "=== Command line ==="
      cat /proc/cmdline
      echo "=== Lockdown ==="
      cat /sys/kernel/security/lockdown 2>/dev/null || echo "unavailable"
      echo "=== LSMs ==="
      cat /sys/kernel/security/lsm 2>/dev/null || echo "unavailable"
      echo "=== kexec_load_disabled ==="
      cat /proc/sys/kernel/kexec_load_disabled 2>/dev/null || echo "unavailable"
      echo "=== Secure Boot / TPM2 ==="
      bootctl status 2>/dev/null | grep -E "Secure Boot:|TPM2 Support:|Measured|Product:|Current Entry:" || true
      echo "=== sbctl ==="
      sbctl status 2>/dev/null || true
      ${lib.optionalString useLanzaboote ''
        echo "=== CachyOS EAC UEFI boot entry & ESP files ==="
        efibootmgr -v 2>/dev/null | grep -iE "cachyos-eac|BootOrder|BootNext" || true
        ls -l "${espPath}/EFI/cachyos-eac" "${espPath}/loader/entries/cachyos-eac.conf" 2>/dev/null || true
      ''}
      echo "=== easyanticheat_eos ==="
      ls -l /usr/local/bin/easyanticheat_eos 2>/dev/null || echo "/usr/local/bin/easyanticheat_eos not installed yet"
      systemctl status easyanticheat_eos.socket easyanticheat_eos.service --no-pager 2>/dev/null || true
    '';
  };

  eacBoot = pkgs.writeShellApplication {
    name = "eac-boot";
    runtimeInputs = with pkgs; [
      coreutils
      efibootmgr
      gnugrep
      gnused
      jq
      systemd
      util-linux
    ];
    text =
      if useLanzaboote then
        ''
          if [ "$(id -u)" -ne 0 ]; then
            echo "Run as root (e.g. sudo eac-boot)." >&2
            exit 1
          fi

          if [ ! -f "${espPath}/EFI/cachyos-eac/systemd-bootx64.efi" ] || [ ! -f "${espPath}/loader/entries/cachyos-eac.conf" ]; then
            echo "CachyOS EAC boot files missing in ${espPath}. Run nixos-rebuild switch first." >&2
            exit 1
          fi

          boot_num=$(efibootmgr -v | grep -iE 'EFI\\cachyos-eac\\systemd-bootx64\.efi' | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\).*/\1/p' | head -n1 || true)
          if [ -z "$boot_num" ]; then
            esp_src=$(findmnt -n -o SOURCE "${espPath}")
            esp_disk="/dev/$(lsblk -no PKNAME "$esp_src")"
            esp_part=$(lsblk -no PARTN "$esp_src")
            echo "Registering UEFI boot entry for \EFI\cachyos-eac\systemd-bootx64.efi on $esp_disk partition $esp_part..."
            efibootmgr --create-only \
              --disk "$esp_disk" \
              --part "$esp_part" \
              --label "NixOS EAC v2 (CachyOS)" \
              --loader '\EFI\cachyos-eac\systemd-bootx64.efi' >/dev/null
            boot_num=$(efibootmgr -v | grep -iE 'EFI\\cachyos-eac\\systemd-bootx64\.efi' | sed -n 's/^Boot\([0-9A-Fa-f]\{4\}\).*/\1/p' | head -n1 || true)
          fi

          if [ -z "$boot_num" ]; then
            echo "Failed to locate or create CachyOS EAC UEFI boot entry." >&2
            exit 1
          fi

          bootctl set-oneshot cachyos-eac.conf
          efibootmgr --bootnext "$boot_num" >/dev/null
          echo "Rebooting once via Boot$boot_num (\EFI\cachyos-eac\systemd-bootx64.efi) -> cachyos-eac.conf..."
          exec systemctl reboot
        ''
      else
        ''
          entry=$(bootctl list --json=short | jq -r '
            [.[] | select(
              ((.id // "") | test("specialisation-eac"))
              or ((.options // "") | (contains("lockdown=integrity") and contains("module.sig_enforce=1")))
            )]
            | first | .id // empty
          ')
          if [ -z "$entry" ]; then
            echo "No EAC specialisation boot entry found in systemd-boot." >&2
            exit 1
          fi
          echo "Rebooting once into $entry..."
          exec systemctl reboot --boot-loader-entry="$entry"
        '';
  };
in
{
  options.features.eacv2 = {
    enable = lib.mkEnableOption "Easy Anti-Cheat Linux v2 via chaotic.cachyos-eac";

    launcher.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install native Epic Games Launcher (pkgs.epic-games-launcher from Nyx) in the EAC specialisation.";
    };

    _isSpecialisation = lib.mkOption {
      type = lib.types.bool;
      default = false;
      internal = true;
      description = "Internal flag set inside specialisation.eac so host modules can gate incompatible kernelParams (e.g. iommu=pt).";
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        # Persist /usr/local/bin so Epic's easyanticheat_eos binary survives reboots on impermanent hosts (Centuria).
        features.preservation.system.directories = [ "/usr/local/bin" ];

        environment.systemPackages = [
          pkgs.sbctl
          eacEnroll
          eacStatus
          eacBoot
        ];
      }

      # Base system only (avoid nesting specialisation inside itself)
      (lib.mkIf (!cfg._isSpecialisation) (
        lib.mkMerge [
          {
            chaotic.cachyos-eac = {
              enable = !useLanzaboote;
              service.enable = true;
            };

            specialisation.eac.configuration = lib.mkMerge [
              {
                features.eacv2._isSpecialisation = true;

                # Override Features/Core/default.nix's mkDefault linuxPackages_latest
                boot.kernelPackages = lib.mkForce eacKernelPkg;
                # Never compile/load unsigned out-of-tree modules under module.sig_enforce=1
                boot.extraModulePackages = lib.mkForce [ ];
                security.protectKernelImage = lib.mkForce true;
              }

              (lib.mkIf useLanzaboote (
                { config, ... }:
                let
                  kernelConfig = config.boot.kernelPackages.kernel.config;
                  missingOptions = builtins.filter (option: !kernelConfig.isYes option) [
                    "EFI_STUB"
                    "MODULES"
                    "MODULE_SIG"
                    "KEXEC_CORE"
                    "SECURITYFS"
                    "SECURITY_LOCKDOWN_LSM"
                    "SECURITY_LANDLOCK"
                    "SECURITY_YAMA"
                    "INTEGRITY"
                    "BPF_LSM"
                  ];
                in
                {
                  # Sort Lanzaboote's UKI for this specialisation after normal "lanza" entries so `default nixos-*` always picks base NixOS.
                  boot.lanzaboote.sortKey = lib.mkForce "z-eac";

                  boot.kernelParams = lib.mkAfter [
                    "lockdown=integrity"
                    "module.sig_enforce=1"
                    "intel_iommu=on"
                    "iommu.passthrough=0"
                    "sysctl.kernel.kexec_load_disabled=1"
                  ];
                  security.lsm = lib.mkForce [
                    "landlock"
                    "lockdown"
                    "yama"
                    "integrity"
                    "bpf"
                  ];

                  assertions = [
                    {
                      assertion = missingOptions == [ ];
                      message = "The EAC specialisation kernel must enable ${
                        lib.concatMapStringsSep ", " (option: "CONFIG_${option}") missingOptions
                      }.";
                    }
                    {
                      assertion = kernelConfig.isYes "INTEL_IOMMU" || kernelConfig.isYes "AMD_IOMMU";
                      message = "The EAC specialisation kernel must enable CONFIG_INTEL_IOMMU or CONFIG_AMD_IOMMU.";
                    }
                    {
                      assertion = kernelConfig.isEnabled "TCG_TPM";
                      message = "The EAC specialisation kernel must enable CONFIG_TCG_TPM.";
                    }
                  ];
                }
              ))

              (lib.mkIf config.core.gpu.nvidia.enable {
                # Override Features/Core/gpu.nix's .latest (linuxPackages_cachyos-eac-bin exposes pre-signed .stable/.production & .legacy_580)
                core.gpu.nvidia.gpuUnlock.enable = lib.mkForce false;
                core.gpu.nvidia.nvdriver.enable = lib.mkForce false;
                hardware.nvidia.package = lib.mkForce config.boot.kernelPackages.nvidiaPackages.stable;
                hardware.nvidia.open = lib.mkForce true;
              })

              (lib.mkIf cfg.launcher.enable {
                environment.systemPackages = [ pkgs.epic-games-launcher ];
              })
            ];
          }

          # When Lanzaboote owns /EFI/systemd/systemd-bootx64.efi, install CachyOS's untouched
          # signed systemd-boot + vmlinuz + Type #1 loader entry alongside it on the ESP.
          (lib.mkIf useLanzaboote {
            system.activationScripts.eacv2Esp =
              let
                eacToplevel = config.specialisation.eac.configuration.system.build.toplevel;
              in
              {
                deps = [ "specialfs" ];
                text = ''
                  ESP=${lib.escapeShellArg espPath}
                  EAC_DIR="$ESP/EFI/cachyos-eac"
                  ENTRY="$ESP/loader/entries/cachyos-eac.conf"

                  if [ -d "$ESP" ]; then
                    mkdir -p "$EAC_DIR" "$ESP/loader/entries"

                    if ! cmp -s ${lib.escapeShellArg eacSdbootEfi} "$EAC_DIR/systemd-bootx64.efi" 2>/dev/null; then
                      install -m 0644 ${lib.escapeShellArg eacSdbootEfi} "$EAC_DIR/systemd-bootx64.efi"
                    fi
                    if ! cmp -s "${eacKernel}/bzImage" "$EAC_DIR/vmlinuz" 2>/dev/null; then
                      install -m 0644 "${eacKernel}/bzImage" "$EAC_DIR/vmlinuz"
                    fi

                    install -m 0644 "${eacToplevel}/initrd" "$EAC_DIR/initrd"
                    if [ -x "${eacToplevel}/append-initrd-secrets" ]; then
                      "${eacToplevel}/append-initrd-secrets" "$EAC_DIR/initrd"
                    fi

                    kparams=$(cat "${eacToplevel}/kernel-params")
                    printf '%s\n' \
                      "title   NixOS (EAC v2 - CachyOS ${eacKernel.modDirVersion})" \
                      "linux   /EFI/cachyos-eac/vmlinuz" \
                      "initrd  /EFI/cachyos-eac/initrd" \
                      "options init=${eacToplevel}/init $kparams" \
                      > "$ENTRY"
                  fi
                '';
              };
          })
        ]
      ))
    ]
  );
}
