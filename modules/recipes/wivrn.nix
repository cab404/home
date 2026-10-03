{pkgs, ...}: {
  services.wivrn = {
    enable = true;
    autoStart = true;
    highPriority = true;
    openFirewall = true;
  };
  environment.systemPackages = with pkgs; [
    wivrn
    wayvr
    cage
  ];
}
