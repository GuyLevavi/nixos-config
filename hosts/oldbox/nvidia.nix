{ config, ... }:
{
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580; # last branch with Maxwell (GTX 970)
    open = false; # the open modules need Turing or newer
    modesetting.enable = true; # mandatory for Wayland
    nvidiaSettings = false; # X11-era, useless under Wayland
  };

  environment.sessionVariables = {
    LIBVA_DRIVER_NAME = "nvidia";
    NVD_BACKEND = "direct";
  };
}
