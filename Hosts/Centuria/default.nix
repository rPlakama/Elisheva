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
      externalInference.enable = true;
      localInference = {
        llama.enable = false;
        strata.enable = true;
      };
    };

    disko = {
      enable = true;
      primaryDrive = "/dev/nvme1n1";
      swap.enable = true;
      format.BTRFS = {
        compression = "zstd:3";
      };
      mode.impermanence = { };
    };

    gaming = {
      enable = true;
      gsr.enable = true;
      hookshot.enable = true;
    };
    flatpak.enable = true;
    # qbit.enable = true;
    bluetooth-injct = {
      enable = true;
      MSIB550Board = true;
    };
    syncthing.enable = true;
    art-toolchain.enable = true;
    benchtools.enable = true;
    coolercontrol.enable = true;

    noctalia.enable = true;
    hyprland.enable = true;
    niri.enable = true;
  };
}
