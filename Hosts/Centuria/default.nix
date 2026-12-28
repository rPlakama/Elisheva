{ ... }: {
  imports = [
    ./hardware.nix
    ../../Features
  ];

  core = {
    keyboardLayout = "us,br";
    gpu.nvidia = {
      gpuUnlock.enable = true;
      enable = true;
    };
    cpu.amd = true;
    sshRing = {
      receive = [
        "Moontier"
        "Arthoplerau"
      ];
      sopsKey = "ssh-keyring/centuria";
    };

  };
  features = {
    virtualization.enable = true;
    sunshine.enable = true;
    ai-tools = {
      enable = true;
      externalInference.enable = true;
      localInference = {
        llama.enable = false;
      };
    };

    disko = {
      enable = true;
      primaryDrive = "/dev/nvme0n1";
      swap.enable = true;
      format.BTRFS = { };
      mode.impermanence = { };
    };

    gaming = {
      enable = true;
      gsr.enable = true;
      hookshot.enable = true;
    };
    syncthing.enable = true;
    art-toolchain.enable = true;
    benchtools.enable = true;
    coolercontrol.enable = true;

    noctalia.enable = true;
    hyprland.enable = true;
    niri.enable = true;
  };

  specialisation.nouveau.configuration =
    { lib, ... }:
    {
      core.gpu.nvidia = {
        nouveau.enable = lib.mkForce true;
        gpuUnlock.enable = lib.mkForce false;
      };
    };
}
