{ config, pkgs, ... }:
{
  # Only the daemon is patched, so nothing else in the KDE stack gets rebuilt.
  # services.upower = {
  #   enable = true;
  #   package = pkgs.upower.overrideAttrs (old: {
  #     patches = (old.patches or [ ]) ++ [ ./upower-nut-backend.patch ];
  #   });
  # };

  systemd.services.upower = {
    environment.UPOWER_NUT_UPS = "keor@localhost";   # list form: "a@host1;b@host2:3493"
    serviceConfig = {
      # The upstream unit blocks IP sockets; these settings add to its allow-lists.
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" ];
      IPAddressAllow = "localhost";
    };
  };

  power.ups = {
    enable = true;
    mode = "standalone";

    # Voltronic-QS can only toggle the beeper; this adds beeper.enable/disable
    # on top of beeper.toggle and makes the driver honour alarm_control.
    package = pkgs.nut.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ./nut-qx-beeper-toggle.patch ];
    });

    ups.keor = {
      driver = "nutdrv_qx";
      port = "auto";
      description = "Legrand Keor SPX 1000";
      shutdownOrder = -1;
      directives = [
        "vendorid = 0665"
        "productid = 5161"
        # Q1 devices don't report charge or runtime; NUT estimates them from these.
        # Check `upsc keor` first, then adjust (see below).
        "default.battery.voltage.high = 27.5"
        "default.battery.voltage.low = 21.0"
        
        "runtimecal = 300,100,900,50"   # runtime(s)@100% load,100,runtime(s)@50% load,50
        "chargetime = 28800"
        "idleload = 10"

        "alarm_control = disabled"
        
      ];
    };

    users.upsmon = {
      passwordFile = "/secrets/upsmon";
      upsmon = "primary";
    };

    # upsmon treats "last seen on battery + data stale for DEADTIME" as critical.
    # After resume the driver can take a while to come back, so give it slack.
    upsmon.settings.DEADTIME = 90;

    upsmon.monitor.keor = {
      system = "keor@localhost";
      powerValue = 1;
      user = "upsmon";
      passwordFile = "/secrets/upsmon";
      type = "primary";
    };
  };

  services.udev.packages = [ pkgs.nut ];  # USB permissions for the driver

  # Suspend resets the xHCI controller and nutdrv_qx loses the USB device, so
  # its data goes stale. If we slept on battery, upsmon then sees OB + stale
  # and forces a shutdown even though mains is back. Reconnect on resume.
  systemd.services.upsdrv.serviceConfig.TimeoutStopSec = 10;  # driver ignores SIGTERM; default 90 s
  systemd.services.upsdrv-resume = let
    sleepTargets = [ "suspend.target" "hibernate.target" "hybrid-sleep.target" "suspend-then-hibernate.target" ];
  in {
    description = "Reconnect UPS driver after resume";
    after = sleepTargets;
    wantedBy = sleepTargets;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${config.systemd.package}/bin/systemctl try-restart upsdrv.service";
    };
  };
}
