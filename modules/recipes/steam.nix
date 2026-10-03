{ pkgs, ... }: {
  programs.steam = {
    enable = true;
    localNetworkGameTransfers.openFirewall = true;
    dedicatedServer.openFirewall = true;
    remotePlay.openFirewall = true;
    gamescopeSession.enable = true;

    # extest.enable = true; # how the fuck did they fucking fucked the cucking arch?
    protontricks.enable = true;

    extraPackages = with pkgs; [
      mangohud
    ];
  };
}
