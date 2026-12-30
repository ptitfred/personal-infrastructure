# Home Manager configuration for the desktop integration-test VM.
# Mirrors a real hyprland profile but stays VM-safe: no automation timers,
# no hardware-specific bits (virtual-machine = true skips networkmanager etc.).
{ ... }:

{
  desktop = {
    virtual-machine = true;
    mainColor = "#FF0000";
    location = { latitude = "44.0003"; longitude = "4.20001"; };
    spacing = 10;
    windowManager = "hyprland";

    mainMonitor = "eDP-1";
    externalMonitors = [ ];
  };

  home.username = "test";
  home.homeDirectory = "/home/test";
}