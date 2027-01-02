{ inputs, callPackage, lib, strings, attrNames, filterAttrs, linkFarm, lua, runCommand, hyprland }:

let test-hive = import ./infra.nix;
    test-infra = (lib.mkHive test-hive).toplevel;

    tests =
      let mkNode = name: { inherit name; path = test-infra.${name}; };
          nodes = lib.nodesFromHive test-hive;
       in linkFarm test-hive.meta.description (map mkNode nodes);

    homeConfigurations = {
      test-virtual-machine = lib.mkHomeConfiguration ./virtual-machine.nix;
      test-laptop-i3       = lib.mkHomeConfiguration ./laptop-i3.nix;
      test-laptop-hyprland = lib.mkHomeConfiguration ./laptop-hyprland.nix;
    };

    integration-tests = callPackage ./integration-tests.nix {
      inherit inputs;
      cores = 2;
      memorySize = 4096;
    };

    compile-lua-file = path: "luac ${path};";
    lua-files =
      homeConfigurations.test-virtual-machine.config.programs.neovim.luaConfigFiles ++
      homeConfigurations.test-laptop-i3.config.programs.neovim.luaConfigFiles ++
      homeConfigurations.test-laptop-hyprland.config.programs.neovim.luaConfigFiles;

    neovim-config = runCommand "neovim-lua-check" { buildInputs = [ lua ]; } ''
      mkdir -p $out
      ${strings.concatMapStrings compile-lua-file lua-files}
    '';

    # Hyprland ignores configs it cannot parse at runtime (and ignored hyprlang
    # entirely under 0.57), so verify the generated Lua config with the real
    # parser at build time instead.
    hyprlandConfig = homeConfigurations.test-laptop-hyprland.config;
    hyprlandConfigHome = hyprlandConfig.xdg.configHome;
    hyprlandLuaFiles =
      filterAttrs
        (name: _: strings.hasPrefix "${hyprlandConfigHome}/hypr/" name && strings.hasSuffix ".lua" name)
        hyprlandConfig.home.file;

    hyprland-config-verify = runCommand "hyprland-config-verify" {
      nativeBuildInputs = [ hyprland ];
    } ''
      mkdir -p xdg home runtime
      chmod 700 runtime
      export XDG_CONFIG_HOME="$PWD/xdg"
      export XDG_RUNTIME_DIR="$PWD/runtime"
      export HOME="$PWD/home"
      ${strings.concatMapStringsSep "\n" (name: ''
        dest="xdg/${strings.removePrefix "${hyprlandConfigHome}/" name}"
        mkdir -p "$(dirname "$dest")"
        cp ${hyprlandConfig.home.file.${name}.source} "$dest"
      '') (attrNames hyprlandLuaFiles)}
      test -f xdg/hypr/hyprland.lua || { echo "no generated hyprland.lua found"; exit 1; }
      hyprland --verify-config -c xdg/hypr/hyprland.lua
      touch $out
    '';

in { inherit homeConfigurations integration-tests tests test-hive neovim-config hyprland-config-verify; }
