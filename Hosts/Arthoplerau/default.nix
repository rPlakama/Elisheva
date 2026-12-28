{ inputs, pkgs, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;

in
{

  imports = [

    ./hardware.nix
    ../../Features
  ];

  services.radicale = {
    enable = true;
    settings.auth.type = "none";
  };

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
    desktop.output = {
      vrr.enable = true;
      scale = 1.25;
    };
    noctalia.enable = true;
    hyprland.enable = true;
    niri.enable = true;

    gaming = {
      enable = true;
      gsr.enable = true;
    };

    syncthing.enable = true;
    virtualization.enable = true;

    ai-tools = {
      enable = true;
      externalInference.enable = true;
    };

    benchtools.enable = true;
    # radicle.enable = true;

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
    inputs.cordial.packages.${system}.default

  ];
}
