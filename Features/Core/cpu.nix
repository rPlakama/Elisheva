{
  config,
  lib,
  modulesPath,
  ...
}:
let
  cpu = config.core.cpu;
in
{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  config = lib.mkMerge [
    {
      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";

      assertions = [
        {
          assertion = !(cpu.amd && cpu.intel);
          message = "core.cpu.amd and core.cpu.intel cannot both be enabled";
        }
      ];
    }
    (lib.mkIf cpu.amd {
      boot = {
        kernelModules = [ "kvm-amd" ];
        kernelParams = [ "amd_pstate=active" ];
      };
      hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    })

    (lib.mkIf cpu.intel {
      boot.kernelModules = [ "kvm-intel" ];
      hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
      services.thermald.enable = lib.mkDefault true;
    })
  ];
}
