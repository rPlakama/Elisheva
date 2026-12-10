{ pkgs, ... }:
{

  imports = [
    ./hardware.nix
    ../../Features
  ];

  core = {
    sshRing = {
      receive = [
        "Centuria"
        "Moontier"
      ];
      sopsKey = "ssh-keyring/arthoplerau";
    };
    gpu.amd = true;
    cpu.amd = true;
    isLaptop = {
      enable = true;
      usesPPD = true;
    };
  };

  features = {
    desktop.output.vrr.enable = true;
    noctalia.enable = true;
    hyprland.enable = true;
    niri.enable = true;

    gaming = {
      enable = true;
      gsr.enable = true;
    };
    eacv2.enable = false;
    lanzaboote.enable = true;
    flatpak = {
      enable = true;
      packages = [
        "com.epicgames.launcher"
      ];
    };

    syncthing.enable = true;
    virtualization.enable = true;
    ia-tools.enable = true;
    art-toolchain.enable = true;
    benchtools.enable = true;
    bluetooth-injct.enable = true;
    umbriel.enable = true;

    disko = {
      enable = true;
      dualDrive = true;
      primaryDrive = "/dev/nvme0n1";
      secondaryDrive = "/dev/nvme1n1";
      swap.enable = true;
      format.BTRFS = { };
      mode.normal = { };
    };
  };

  environment.systemPackages = with pkgs; [
    nodejs
    python3
  ];
}
