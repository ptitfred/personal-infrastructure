{ config, lib, pkgs, ... }:

let assets = import ../../assets { baseSize = config.desktop.fontSize; };
    inherit (assets.fonts) roboto toGTK;
    font = toGTK roboto;

    menu = pkgs.writeShellScript "bemenu" ''
      ${pkgs.bemenu}/bin/bemenu-run -l 20 -p '>' -i --fn '${font}' -H 15 --hf '${config.desktop.mainColor}' --tf '${config.desktop.mainColor}'
    '';

    hexa_to_rgb =
      let inherit (lib.strings) hasPrefix removePrefix;
       in c:
            if hasPrefix "#" c
            then "rgb(${removePrefix "#" c})"
            else c;

    allMonitors = [ output ] ++ externalMonitors;
    inherit (config.desktop) externalMonitors;
    output = config.desktop.mainMonitor;
in
{
  imports = [
    ./idle.nix
    ./screenlocker.nix
    ./terminal.nix
    ./waybar.nix
  ];

  options = {
    desktop.mainMonitor = lib.mkOption {
      type = lib.types.str;
    };

    desktop.externalMonitors = lib.mkOption {
      type = lib.types.listOf lib.types.str;
    };
  };

  config = lib.mkIf (config.desktop.windowManager == "hyprland") {
    # Focus the workspace with the last focused window of a given class
    # hyprctl -j clients | jq -r '. | sort_by(.focusHistoryID) | .[] | select(.class == "firefox") | .workspace.id' | head -1

    # enable Hyprland
    wayland.windowManager.hyprland.enable = true;

    home.pointerCursor = {
      enable = true;
      gtk.enable = true;
      package = pkgs.bibata-cursors;
      name = "Bibata-Modern-Classic";
      size = 28;
      # hyprcursor.enable = true;
    };

    gtk.enable = true;

    # Optional, hint Electron apps to use Wayland:
    home.sessionVariables.NIXOS_OZONE_WL = "1";

    # Hyprland 0.57 dropped hyprlang (.conf) support: a hyprland.conf is
    # silently ignored and the compositor boots with generated defaults. The
    # configuration lives in config-lua.nix, installed as
    # $XDG_CONFIG_HOME/hypr/desktop.lua and required from the generated
    # hyprland.lua. Validate changes with:
    #   hyprland --verify-config -c <generated hyprland.lua>
    wayland.windowManager.hyprland.configType = "lua";
    wayland.windowManager.hyprland.extraLuaFiles.desktop = import ./config-lua.nix {
      inherit pkgs menu;
      spacing = config.desktop.spacing;
      activeBorder = hexa_to_rgb config.desktop.mainColor;
    };

    services.wpaperd.enable = true;
    services.wpaperd.settings = lib.attrsets.genAttrs allMonitors (_:
      {
        path = pkgs.backgrounds.outPath;
        duration = "15m";
        mode = "center";
      });

    services.mako.enable = true;
    services.mako.settings = { inherit output; };
  };
}
