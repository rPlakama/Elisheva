{ ... }: {
  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usb_storage"
    "usbhid"
    "sd_mod"
  ];
  boot.kernelParams = [ "nvme_core.default_ps_max_latency_us=0" ];
}
