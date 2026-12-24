{
  config,
  lib,
  pkgs,
  ...
}:
let
  headless = config.core.headless;
  isLaptop = config.core.isLaptop.enable;
in
{
  config = lib.mkMerge [
    {
      boot = {
        kernelModules = [
          "tcp_bbr"
          "nf_conntrack"
        ];
        kernelParams = [ "transparent_hugepage=madvise" ];

        kernel.sysctl = {
          "vm.stat_interval" = 10;
          "vm.compaction_proactiveness" = 0;
          "kernel.nmi_watchdog" = 0;

          "fs.inotify.max_user_watches" = 524288;
          "fs.inotify.max_user_instances" = 1024;
          "fs.inotify.max_queued_events" = 32768;

          "net.core.default_qdisc" = "fq";
          "net.ipv4.tcp_congestion_control" = "bbr";
          "net.ipv4.tcp_fastopen" = 3;
          "net.ipv4.tcp_mtu_probing" = 1;
          "net.ipv4.tcp_slow_start_after_idle" = 0;
          "net.ipv4.tcp_notsent_lowat" = 16384;
          "net.core.rmem_max" = 33554432;
          "net.core.wmem_max" = 33554432;
          "net.ipv4.tcp_rmem" = "4096 87380 33554432";
          "net.ipv4.tcp_wmem" = "4096 65536 33554432";
          "net.core.somaxconn" = 8192;
          "net.core.netdev_max_backlog" = 16384;
          "net.ipv4.tcp_max_syn_backlog" = 8192;
          "net.ipv4.tcp_tw_reuse" = 1;
          "net.ipv4.tcp_fin_timeout" = 15;
        };
      };

      networking.nftables.enable = lib.mkDefault true;

      services = {
        bpftune.enable = lib.mkDefault true;
        earlyoom = {
          enable = lib.mkDefault true;
          freeMemThreshold = lib.mkDefault (if headless then 2 else 5);
          freeSwapThreshold = lib.mkDefault 10;
        };
      };

      systemd = {
        coredump.enable = lib.mkDefault false;
        tmpfiles.rules = [
          "w /sys/kernel/mm/transparent_hugepage/defrag - - - - defer+madvise"
          "w /sys/kernel/mm/lru_gen/min_ttl_ms - - - - 1000"
        ];
      };
    }

    (lib.mkIf (!headless) {
      boot.kernel.sysctl."vm.max_map_count" = 2147483642;

      services = {
        scx-loader = {
          enable = true;
          config = {
            default_sched = "scx_lavd";
            default_mode = "Auto";
          };
        };

        ananicy = {
          enable = true;
          package = pkgs.ananicy-cpp;
          rulesProvider = pkgs.ananicy-rules-cachyos;
        };
      };
    })

    (lib.mkIf headless {
      boot.kernel.sysctl = {
        "kernel.sched_autogroup_enabled" = 0;
        "net.ipv4.ip_local_port_range" = "10240 65535";
      };

      powerManagement.cpuFreqGovernor = lib.mkDefault "performance";
    })

    (lib.mkIf (!isLaptop) {
      services.irqbalance.enable = lib.mkDefault true;

      boot.kernel.sysctl = {
        "net.core.netdev_budget" = 600;
        "net.core.netdev_budget_usecs" = 8000;
        "net.netfilter.nf_conntrack_max" = 262144;
      };
    })
  ];
}
