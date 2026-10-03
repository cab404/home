{ config, pkgs, lib, prelude, ... }: with prelude; let __findFile = prelude.__findFile; in {

  home-manager.users.${config._.user}.imports = [
    ./home.nix
  ];

  imports = [
    ../graphical.nix
  ];

  environment.homeBinInPath = true; # ..?

  environment.defaultPackages = (with pkgs; [

    libsForQt5.qtstyleplugins

    wl-clipboard
    wayland-utils
    mesa-demos
    vulkan-tools

    maliit-keyboard

    smartmontools
    iomelt

    # ffffffffucking nix!
    # quodlibet-full

  ]) ++ (with pkgs.kdePackages; [
    # I have no clue, why akonadi can't find its plugins with a basic packaging,
    # but merkuro manages to launch it correctly. Something to take a look in nixpkgs.
    merkuro
    akonadi-calendar-tools
    akonadi
    kontact
    kclock

    filelight
    kcharselect

    kdenetwork-filesharing

    partitionmanager
    kpmcore

    krdc
    krdp

  ]);

  programs.kdeconnect.enable = true;

  environment.systemPackages = with pkgs.kdePackages; [
    krohnkite
    kcontacts
    merkuro
    plasma-disks
    krfb
    krdc
    krdp
    krecorder
    skanpage
  ];

  users.groups.sambashare = { };
  users.users."${config._.user}".extraGroups = [ "sambashare" ];

  services.samba = on // {
    openFirewall = true;
    nsswins = true;
    usershares = on // {
      group = "sambashare";
    };
    settings = {
      global = {
        "server string" = "%s (Samba, NixOS)";
        "map to guest" = "bad user";
        "server role" = "standalone server";
        "usershare max shares" = 10000;
        "usershare allow guests" = "yes";
      };
    };
  };

  services.samba-wsdd = on // {
    discovery = true;
    openFirewall = true;
  };

  xdg.portal.enable = true;
  xdg.portal.config = {
      common = {
          default = [
              "kde"
          ];
          "org.freedesktop.impl.portal.Settings" = "kde;gnome";
      };
  };

  services.desktopManager.plasma6 = on;
  environment.plasma6.excludePackages = [ pkgs.kdePackages.kwin-x11 ];
  services.displayManager = on // {
    sddm = on // {
      wayland = on;
    };
    autoLogin = on // { user = config._.user; };
    # defaultSession = "plasmawayland";
  };

}
