{ pkgs, ... }:
{
  power.ups = {
    enable = true;
    mode = "standalone";

    ups.keor = {
      driver = "nutdrv_qx";
      port = "auto";
      description = "Legrand Keor SPX 1000";
      directives = [
        "vendorid = 0665"
        "productid = 5161"
        # Q1 devices don't report charge or runtime; NUT estimates them from these.
        # Check `upsc keor` first, then adjust (see below).
        "default.battery.voltage.high = 27.0"
        "default.battery.voltage.low = 21.0"
        "runtimecal = 300,100,900,50"   # runtime(s)@100% load,100,runtime(s)@50% load,50
        "chargetime = 28800"
        "idleload = 10"
      ];
    };

    users.upsmon = {
      passwordFile = "/etc/nixos/secrets/upsmon";
      upsmon = "primary";
    };

    upsmon.monitor.keor = {
      system = "keor@localhost";
      powerValue = 1;
      user = "upsmon";
      passwordFile = "/etc/nixos/secrets/upsmon";
      type = "primary";
    };
  };

  services.udev.packages = [ pkgs.nut ];  # USB permissions for the driver
}
