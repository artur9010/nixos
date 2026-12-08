{
  pkgs,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    powertop
    fw-ectool
    lm_sensors
    ryzenadj
    ryzen-monitor-ng
  ];

  # ryzen_smu driver - required by ryzenadj / ryzen-monitor-ng, since the
  # /dev/mem fallback is blocked by CONFIG_IO_STRICT_DEVMEM
  hardware.cpu.amd.ryzen-smu.enable = true;

  # In the "performance" platform profile, amd-pmf/firmware drops the slow PPT
  # limit to 15 W once the APU skin-temperature estimate passes 43.5 C, pinning
  # all-core clocks at ~1.4 GHz. Raise slow PPT to 30 W (7840U max cTDP, same as
  # STAPM) and the skin-temp limit to 50 C while in performance mode.
  # amd-pmf re-applies its own limits on profile/AC changes, so poll the
  # profile (sysfs attributes don't emit inotify events, so no .path unit) and
  # re-apply on switch and every 60 s. Other profiles keep firmware defaults.
  systemd.services.ryzenadj-performance = {
    description = "Raise APU power limits in performance profile";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    path = [ pkgs.ryzenadj ];
    script = ''
      prev=""
      n=0
      while :; do
        cur=$(cat /sys/firmware/acpi/platform_profile)
        if [ "$cur" = performance ] && { [ "$cur" != "$prev" ] || [ "$n" -ge 12 ]; }; then
          ryzenadj --slow-limit=30000 --apu-skin-temp=50 >/dev/null || true
          n=0
        fi
        prev=$cur
        n=$((n + 1))
        sleep 5
      done
    '';
    serviceConfig = {
      Restart = "always";
      RestartSec = 5;
    };
  };

  # Ananicy
  services.ananicy = {
    enable = true;
    package = pkgs.ananicy-cpp;
    rulesProvider = pkgs.ananicy-rules-cachyos;
  };

  # scx scheduler disabled - it's performance-focused and hurts battery life
  # ananicy-cpp handles process prioritization instead
  services.scx-loader.enable = false;
}
