{
  config,
  lib,
  pkgs,
  ...
}:
let
  featureCall = config.features;
  cfg = featureCall.eacv2;

  isAMD = config.core.cpu.amd or false;
  isIntel = !isAMD;

  kver = cfg.kernel.modDirVersion;
  shortVer = lib.head (lib.splitString "-" cfg.kernel.version);

  # Unpack prebuilt Arch/CachyOS .pkg.tar.zst without touching signatures
  unpackArchPkg =
    {
      pname,
      filename,
      hash,
    }:
    pkgs.stdenvNoCC.mkDerivation {
      inherit pname;
      version = "prebuilt";
      src = pkgs.fetchurl {
        url = "${cfg.mirror}/${filename}";
        inherit hash;
      };
      nativeBuildInputs = [ pkgs.zstd ];
      dontUnpack = true;
      dontConfigure = true;
      dontBuild = true;
      dontStrip = true;
      dontPatchELF = true;
      dontFixup = true;
      installPhase = ''
        mkdir -p "$out"
        tar --zstd -xf "$src" -C "$out"
      '';
    };

  rawKernelPkg = unpackArchPkg {
    pname = "linux-cachyos-eac-raw";
    filename = "linux-cachyos-eac-${cfg.kernel.version}-x86_64.pkg.tar.zst";
    inherit (cfg.kernel) hash;
  };

  sdbootPkg = unpackArchPkg {
    pname = "systemd-boot-cachyos-signed";
    inherit (cfg.sdboot) filename hash;
  };

  signingKeyPkg = unpackArchPkg {
    pname = "cachyos-eac-signing-key";
    inherit (cfg.signingKey) filename hash;
  };

  nvidiaModPkg = lib.optional cfg.nvidia.enable (unpackArchPkg {
    pname = "linux-cachyos-eac-nvidia-${cfg.nvidia.variant}";
    filename = "linux-cachyos-eac-nvidia-${cfg.nvidia.variant}-${cfg.kernel.version}-x86_64.pkg.tar.zst";
    inherit (cfg.nvidia) hash;
  });

  extraModPkgs = map (
    mod:
    unpackArchPkg {
      pname = "linux-cachyos-eac-${mod.name}";
      filename = "linux-cachyos-eac-${mod.name}-${cfg.kernel.version}-x86_64.pkg.tar.zst";
      inherit (mod) hash;
    }
  ) cfg.extraPreSignedModules;

  allExtraMods = nvidiaModPkg ++ extraModPkgs;

  # NixOS-compatible binary kernel derivation with merged pre-signed modules
  eacKernel = pkgs.stdenvNoCC.mkDerivation {
    pname = "linux-cachyos-eac";
    version = shortVer;
    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    dontPatchELF = true;
    dontFixup = true;

    nativeBuildInputs = [ pkgs.kmod ];

    installPhase = ''
      mkdir -p "$out/lib/modules/${kver}"

      # Preserve untouched PE-signed vmlinuz as bzImage for NixOS
      cp --preserve=all "${rawKernelPkg}/usr/lib/modules/${kver}/vmlinuz" "$out/bzImage"

      # Copy in-tree signed modules
      cp -a "${rawKernelPkg}/usr/lib/modules/${kver}/." "$out/lib/modules/${kver}/"
      chmod -R u+w "$out/lib/modules/${kver}"

      # Merge pre-signed out-of-tree modules (NVIDIA, ZFS, r8125, etc.)
      ${lib.concatMapStringsSep "\n" (mod: ''
        if [ -d "${mod}/usr/lib/modules/${kver}" ]; then
          cp -a "${mod}/usr/lib/modules/${kver}/." "$out/lib/modules/${kver}/"
        fi
      '') allExtraMods}

      # Regenerate module index files only (never modifies .ko.zst signatures)
      depmod -b "$out" "${kver}"
    '';

    passthru = {
      modDirVersion = kver;
      version = shortVer;
      features = {
        efiBootStub = true;
        iwConfig = true;
        netfilterRPFilter = true;
      };
    };
  };

  eacKernelPackages = pkgs.linuxPackagesFor eacKernel;

  eacCaCert = "${signingKeyPkg}/usr/share/cachyos-eac/cachyos-eac-ca.crt";
  eacSdbootEfi = "${sdbootPkg}/usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed";

  eacRequiredParams = [
    "lockdown=integrity"
    "lsm=landlock,lockdown,yama,integrity,bpf"
    "iommu.passthrough=0"
    "module.sig_enforce=1"
    "sysctl.kernel.kexec_load_disabled=1"
  ]
  ++ lib.optional isIntel "intel_iommu=on";

  # Helper: one-time enrollment of CachyOS EAC CA + UEFI boot entry
  eacEnroll = pkgs.writeShellApplication {
    name = "eac-enroll";
    runtimeInputs = with pkgs; [
      coreutils
      efibootmgr
      gnugrep
      gnused
      openssl
      sbctl
      util-linux
    ];
    text = ''
      if [ "$(id -u)" -ne 0 ]; then
        echo "Run as root: sudo eac-enroll" >&2
        exit 1
      fi

      ESP="${cfg.espPath}"
      PKI="${cfg.pkiBundle}"
      CA="${eacCaCert}"

      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT

      # 1. Check if CachyOS EAC CA is already enrolled in UEFI db
      openssl x509 -in "$CA" -outform DER -out "$tmp/eac.der"
      enrolled=0
      if sbctl --disable-landlock --quiet export-enrolled-keys --dir "$tmp/keys" 2>/dev/null; then
        for der in "$tmp"/keys/DB/*.der; do
          [ -f "$der" ] || continue
          if cmp -s "$der" "$tmp/eac.der"; then
            enrolled=1
            break
          fi
        done
      fi

      if [ "$enrolled" -eq 1 ]; then
        echo "[ OK ] CachyOS EAC CA is already enrolled in UEFI db."
      else
        mkdir -p "$PKI/keys/custom/db"
        cp -f "$CA" "$PKI/keys/custom/db/cachyos-eac-ca.crt"
        echo "==> Enrolling CachyOS EAC CA into UEFI db (keeping existing lanzaboote keys)..."
        sbctl enroll-keys --append --partial db --custom --ignore-immutable
        echo "[ OK ] Enrolled CachyOS EAC CA."
      fi

      # 2. Ensure persistent UEFI entry exists (without altering default BootOrder)
      esp_src=$(findmnt -no SOURCE "$ESP")
      partuuid=$(lsblk -no PARTUUID "$esp_src")
      existing=$(efibootmgr | grep -iF "$partuuid" | grep -iF '\EFI\cachyos-eac\systemd-bootx64.efi' || true)

      if [ -n "$existing" ]; then
        echo "[ OK ] UEFI entry 'CachyOS EAC' already exists."
      else
        disk="/dev/$(lsblk -no PKNAME "$esp_src")"
        part=$(lsblk -no PARTN "$esp_src")
        efibootmgr --create-only \
          --disk "$disk" \
          --part "$part" \
          --label "CachyOS EAC" \
          --loader '\EFI\cachyos-eac\systemd-bootx64.efi'
        echo "[ OK ] Created UEFI entry 'CachyOS EAC' (default BootOrder unchanged)."
      fi
    '';
  };

  # Helper: one-shot reboot into CachyOS-signed systemd-boot + EAC specialisation
  eacBoot = pkgs.writeShellApplication {
    name = "eac-boot";
    runtimeInputs = with pkgs; [
      efibootmgr
      gnugrep
      gnused
      systemd
      util-linux
    ];
    text = ''
      if [ "$(id -u)" -ne 0 ]; then
        echo "Run as root: sudo eac-boot" >&2
        exit 1
      fi

      ESP="${cfg.espPath}"
      ENTRY="cachyos-eac.conf"

      if [ ! -f "$ESP/loader/entries/$ENTRY" ]; then
        echo "Error: $ESP/loader/entries/$ENTRY missing. Run nixos-rebuild switch first." >&2
        exit 1
      fi

      esp_src=$(findmnt -no SOURCE "$ESP")
      partuuid=$(lsblk -no PARTUUID "$esp_src")
      num=$(efibootmgr | grep -iF "$partuuid" | grep -iF '\EFI\cachyos-eac\systemd-bootx64.efi' \
        | sed -n 's/^Boot\([0-9A-F]\{4\}\)\*\? CachyOS EAC\t.*/\1/p' | head -n1 || true)

      if [ -z "$num" ]; then
        echo "Error: UEFI entry 'CachyOS EAC' not found. Run: sudo eac-enroll" >&2
        exit 1
      fi

      bootctl set-oneshot "$ENTRY"
      efibootmgr --quiet --bootnext "$num"

      if ! systemctl reboot; then
        bootctl set-oneshot "" || true
        efibootmgr --quiet --delete-bootnext || true
        echo "Error: reboot failed; cleared BootNext and LoaderEntryOneShot." >&2
        exit 1
      fi
    '';
  };

  # Helper: verify all 8 EAC Linux v2 checks (mirrors CachyOS eac-status)
  eacStatus = pkgs.writeShellApplication {
    name = "eac-status";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      gnugrep
      gnused
      gzip
      openssl
      sbctl
      sbsigntools
      tpm2-tools
    ];
    text = ''
      if [ "$(id -u)" -ne 0 ]; then
        echo "Run as root: sudo eac-status" >&2
        exit 1
      fi

      ESP="${cfg.espPath}"
      CA="${eacCaCert}"
      failed=0

      ok()   { echo "[ OK ] $*"; }
      fail() { echo "[FAIL] $*"; failed=$((failed + 1)); }

      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      openssl x509 -in "$CA" -outform DER -out "$tmp/eac.der"

      sb_out=$(sbctl status)
      grep -q 'Secure Boot:.*Enabled' <<< "$sb_out" && ok "Secure Boot enabled" || fail "Secure Boot disabled"
      grep -q 'Setup Mode:.*Disabled' <<< "$sb_out" && ok "Setup Mode disabled" || fail "Firmware in Setup Mode"

      if [ "$(cat /sys/class/tpm/tpm0/tpm_version_major 2>/dev/null || echo 0)" = "2" ] && [ -d /sys/class/tpm/tpm0/pcr-sha256 ]; then
        ok "TPM 2.0 + SHA-256 PCR bank active"
      else
        fail "TPM 2.0 or SHA-256 PCR bank missing"
      fi

      for bin in "$ESP/EFI/cachyos-eac/systemd-bootx64.efi" "$ESP/EFI/cachyos-eac/vmlinuz"; do
        if [ -f "$bin" ] && sbverify --cert "$CA" "$bin" >/dev/null 2>&1; then
          sigs=$(sbverify --list "$bin" 2>/dev/null | grep -c '^signature' || echo 0)
          [ "$sigs" -eq 1 ] && ok "$bin signed cleanly by CachyOS" || fail "$bin has $sigs signatures (expected 1)"
        else
          fail "$bin missing or not signed by CachyOS"
        fi
      done

      if [[ "$(uname -r)" != *-cachyos-eac ]]; then
        echo "Note: running $(uname -r). Reboot with 'sudo eac-boot' to verify live kernel checks."
        exit $((failed > 0))
      fi

      grep -q '\[integrity\]' /sys/kernel/security/lockdown && ok "Lockdown: integrity" || fail "Lockdown not integrity"
      grep -q 'bpf' /sys/kernel/security/lsm && ok "BPF LSM active" || fail "BPF LSM inactive"
      [ "$(cat /sys/module/module/parameters/sig_enforce)" = "Y" ] && ok "Module sig_enforce=1" || fail "Module sig_enforce off"
      [ "$(cat /proc/sys/kernel/kexec_load_disabled)" = "1" ] && ok "kexec disabled" || fail "kexec enabled"
      [ -r /sys/kernel/btf/vmlinux ] && ok "BTF available" || fail "BTF missing"
      grep -qx -e DMA -e DMA-FQ /sys/kernel/iommu_groups/*/type 2>/dev/null && ok "IOMMU DMA active" || fail "IOMMU disabled or passthrough"

      verified=0
      tpm2_eventlog /sys/kernel/security/tpm0/binary_bios_measurements > "$tmp/ev" 2>/dev/null || true
      while read -r data; do
        [ "''${#data}" -gt 32 ] || continue
        echo "''${data:32}" | tr a-f A-F | basenc --base16 -d > "$tmp/auth.der" 2>/dev/null || continue
        if cmp -s "$tmp/auth.der" "$tmp/eac.der"; then
          verified=1
          break
        fi
      done < <(awk '/EventNum:/ {f=0} /EV_EFI_VARIABLE_AUTHORITY/ {f=1} f && /VariableData:/ {print $2; f=0}' "$tmp/ev" | tr -d '"')

      if [ "$verified" -eq 1 ]; then
        ok "TPM PCR 7 verified boot via CachyOS EAC CA"
      else
        fail "TPM PCR 7 did not record CachyOS EAC CA (on MSI boards set Secure Boot Preset -> Maximum Security)"
      fi

      exit $((failed > 0))
    '';
  };

  # Helper: print latest filenames & SRI hashes from the CachyOS mirror
  eacFetchPins = pkgs.writeShellApplication {
    name = "eac-fetch-pins";
    runtimeInputs = with pkgs; [
      curl
      gnugrep
      gnused
      nix
    ];
    text = ''
      MIRROR="${cfg.mirror}"
      echo "==> Fetching index from $MIRROR ..."
      idx=$(curl -fsSL "$MIRROR/")

      latest() {
        grep -oE "href=\"$1-[^\"]+\\.pkg\\.tar\\.zst\"" <<< "$idx" \
          | sed -E 's/^href="|"$//g' | sort -V | tail -n1
      }

      sri() {
        local f="$1"
        local raw
        raw=$(nix-prefetch-url --quiet "$MIRROR/$f")
        nix hash convert --hash-algo sha256 --to sri "$raw"
      }

      for pat in \
        'linux-cachyos-eac-[0-9]' \
        'linux-cachyos-eac-nvidia-open-[0-9]' \
        'systemd-boot-cachyos-signed-[0-9]' \
        'cachyos-eac-signing-key-[0-9]'; do
        pkg=$(latest "$pat")
        if [ -n "$pkg" ]; then
          echo "$pkg"
          echo "  hash = \"$(sri "$pkg")\";"
        fi
      done
    '';
  };
in
{
  options.features.eacv2 = {
    enable = lib.mkEnableOption "Easy Anti-Cheat Linux v2 (CachyOS signed kernel specialisation)";

    _isSpecialisation = lib.mkOption {
      type = lib.types.bool;
      default = false;
      internal = true;
      description = "Internal recursion guard set inside specialisation.eac";
    };

    espPath = lib.mkOption {
      type = lib.types.str;
      default = "/boot";
      description = "Mount point of the EFI System Partition";
    };

    pkiBundle = lib.mkOption {
      type = lib.types.str;
      default = lib.attrByPath [ "boot" "lanzaboote" "pkiBundle" ] "/var/lib/sbctl" config;
      description = "Path to sbctl/lanzaboote PKI bundle directory";
    };

    mirror = lib.mkOption {
      type = lib.types.str;
      default = "https://mirror.cachyos.org/repo/x86_64/cachyos";
      description = "CachyOS repository mirror URL";
    };

    kernel = {
      version = lib.mkOption {
        type = lib.types.str;
        default = "7.3.5-2";
        description = "CachyOS linux-cachyos-eac package version (pkgver-pkgrel)";
      };
      modDirVersion = lib.mkOption {
        type = lib.types.str;
        default = "${cfg.kernel.version}-cachyos-eac";
        description = "Module directory name under /usr/lib/modules/";
      };
      hash = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "SRI sha256 hash of linux-cachyos-eac-<version>-x86_64.pkg.tar.zst";
      };
    };

    sdboot = {
      filename = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Exact filename of systemd-boot-cachyos-signed .pkg.tar.zst";
      };
      hash = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "SRI sha256 hash of systemd-boot-cachyos-signed";
      };
    };

    signingKey = {
      filename = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Exact filename of cachyos-eac-signing-key .pkg.tar.zst";
      };
      hash = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "SRI sha256 hash of cachyos-eac-signing-key";
      };
    };

    nvidia = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = config.core.gpu.nvidia or false;
        description = "Bundle pre-signed CachyOS NVIDIA kernel modules in the EAC specialisation";
      };
      variant = lib.mkOption {
        type = lib.types.enum [
          "open"
          "580xx"
        ];
        default = "open";
        description = "NVIDIA module package variant ('open' for Turing/RTX 20+, '580xx' for older)";
      };
      hash = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "SRI sha256 hash of linux-cachyos-eac-nvidia-<variant>";
      };
      userspacePackage = lib.mkOption {
        type = lib.types.nullOr lib.types.package;
        default = null;
        description = "NVIDIA userspace package (built against standard pkgs.linuxPackages) matching the CachyOS module version";
      };
    };

    extraPreSignedModules = lib.mkOption {
      type = lib.types.listOf (
        lib.types.submodule {
          options = {
            name = lib.mkOption {
              type = lib.types.str;
              description = "Module suffix (e.g. 'zfs' or 'r8125')";
            };
            hash = lib.mkOption {
              type = lib.types.str;
              description = "SRI sha256 hash of linux-cachyos-eac-<name>";
            };
          };
        }
      );
      default = [ ];
      description = "Additional pre-signed CachyOS module packages to merge";
    };

    extraKernelParams = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional kernel parameters appended to the EAC specialisation";
    };

    extraSpecialisationConfig = lib.mkOption {
      type = lib.types.attrs;
      default = { };
      description = "Extra NixOS overrides applied only inside specialisation.eac";
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        assertions = [
          {
            assertion = cfg.kernel.hash != "";
            message = "features.eacv2.kernel.hash must be set (run eac-fetch-pins to get current hashes)";
          }
          {
            assertion = cfg.sdboot.filename != "" && cfg.sdboot.hash != "";
            message = "features.eacv2.sdboot.filename and hash must be set";
          }
          {
            assertion = cfg.signingKey.filename != "" && cfg.signingKey.hash != "";
            message = "features.eacv2.signingKey.filename and hash must be set";
          }
          {
            assertion = !cfg.nvidia.enable || (cfg.nvidia.hash != "" && cfg.nvidia.userspacePackage != null);
            message = "features.eacv2.nvidia.hash and userspacePackage must be set when NVIDIA is enabled";
          }
        ];

        environment.systemPackages = [
          eacEnroll
          eacBoot
          eacStatus
          eacFetchPins
        ];
      }

      # Base system only: define specialisation.eac + sync untouched CachyOS binaries to ESP
      (lib.mkIf (!cfg._isSpecialisation) {
        specialisation.eac.configuration = lib.mkMerge [
          {
            features.eacv2._isSpecialisation = true;

            boot.kernelPackages = lib.mkForce eacKernelPackages;
            # Never compile unsigned out-of-tree modules against the binary EAC kernel
            boot.extraModulePackages = lib.mkForce [ ];

            security.protectKernelImage = lib.mkForce true;

            # Append last so EAC requirements override any base-profile flags
            boot.kernelParams = lib.mkAfter (eacRequiredParams ++ cfg.extraKernelParams);
          }
          (lib.mkIf cfg.nvidia.enable {
            hardware.nvidia.package = lib.mkForce cfg.nvidia.userspacePackage;
          })
          cfg.extraSpecialisationConfig
        ];

        system.activationScripts.eacv2Esp =
          let
            eacToplevel = config.specialisation.eac.configuration.system.build.toplevel;
          in
          {
            deps = [ "specialfs" ];
            text = ''
              ESP="${cfg.espPath}"
              EAC_DIR="$ESP/EFI/cachyos-eac"
              ENTRY="$ESP/loader/entries/cachyos-eac.conf"

              mkdir -p "$EAC_DIR" "$ESP/loader/entries"

              # Copy untouched CachyOS-signed systemd-boot & vmlinuz (never re-sign)
              if ! cmp -s "${eacSdbootEfi}" "$EAC_DIR/systemd-bootx64.efi" 2>/dev/null; then
                install -m 0644 "${eacSdbootEfi}" "$EAC_DIR/systemd-bootx64.efi"
              fi
              if ! cmp -s "${eacKernel}/bzImage" "$EAC_DIR/vmlinuz" 2>/dev/null; then
                install -m 0644 "${eacKernel}/bzImage" "$EAC_DIR/vmlinuz"
              fi

              # Copy NixOS-generated stage-1 initrd for specialisation.eac
              install -m 0644 "${eacToplevel}/initrd" "$EAC_DIR/initrd"
              if [ -x "${eacToplevel}/append-initrd-secrets" ]; then
                "${eacToplevel}/append-initrd-secrets" "$EAC_DIR/initrd"
              fi

              # Write Type #1 loader entry pointing directly to specialisation.eac stage-2
              kparams=$(cat "${eacToplevel}/kernel-params")
              cat > "$ENTRY" <<EOF
              title   NixOS (EAC v2 - CachyOS ${cfg.kernel.version})
              linux   /EFI/cachyos-eac/vmlinuz
              initrd  /EFI/cachyos-eac/initrd
              options init=${eacToplevel}/init $kparams
              EOF
            '';
          };
      })
    ]
  );
}
