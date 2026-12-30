{ inputs
, httpie
, cores
, memorySize
, testers
}:

let secret = filename: hostname: {
      "${filename}" = {
        keyFile = "/tmp/${hostname}-${filename}";
        destDir = "/var/secrets";
      };
    };

    wg-private-key = secret "wg-private-key";
in

testers.nixosTest {
  name = "personal-integration";
  nodes.server_01 = { config, pkgs, ... }: {
    # Configuration of the VM
    virtualisation = { inherit cores memorySize; };
    networking.hostName = "server-01";
    system.stateVersion = "24.05";

    # Dependencies for the testing script
    environment.systemPackages = [ httpie pkgs.colmena ];

    # Actual machine configuration
    imports = [
      # Some of our code relies on colmena options. As this machine isn't built
      # by colmena, we have to explicitly import it.
      # Fortunately it's as easy as the following:
      inputs.colmena.nixosModules.deploymentOptions

      ../nixos/services/web.nix
      inputs.ptitfred-personal-homepage.nixosModules.default

      # Root modules exposed by this repository
      ../nixos/personal-infrastructure
    ];

    # Configuration related to the tested modules:

    deployment.keys = wg-private-key config.networking.hostName;

    services.ptitfred.personal-homepage = {
      enable = true;
      domain = "long.test.localhost";
      aliases = [ "test.localhost" ];
      redirections = [
        { path = "/example";  target = "http://long.test.localhost/open-source"; }
        { path = "/example/"; target = "http://long.test.localhost/open-source"; }
      ];

      # Explicitly disable HTTPs as we can't have the ACME dance in the VM
      secure = false;

      # Disable auto updater (which requires access to github)
      autoUpdate = false;
    };

    personal-infrastructure = {
      root-ssh-keys = [ (builtins.readFile ./key.pub) ];
      tissue = {
        ip = "10.0.0.1";
      };
    };
  };

  # Desktop machine: exercises the system <-> home-manager integration path
  # (HM NixOS module + user environment activation at boot, headless-safe).
  nodes.desktop_01 = { pkgs, ... }: {
    virtualisation = { inherit cores memorySize; };
    networking.hostName = "desktop-01";
    system.stateVersion = "24.05";

    imports = [
      # System-side wiring for home-manager user environments. nixos/home-manager.nix
      # expects `inputs` as a module argument, which the test driver doesn't
      # provide — fully apply it here instead (pkgs comes from the node's own
      # arguments), leaving a plain attrset module.
      (import ../nixos/home-manager.nix { inherit inputs pkgs; })
      # Desktop system bits (programs.hyprland, kitty)
      ../nixos/hyprland.nix
    ];

    users.users.test = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
    };

    # Same module stack mkHomeConfiguration uses: posix-toolbox module +
    # the wrapped workstation module (brings the overlays the home modules
    # rely on) + the VM-specific values.
    home-manager.users.test = {
      imports = [
        inputs.ptitfred-posix-toolbox.homeManagerModules.default
        inputs.self.homeManagerModules.workstation
        # Standalone configs get their packages from the flake-level pkgs, which
        # carry the repo overlays; embedded home evaluation sees a plain nixpkgs,
        # so mirror the relevant overlays here (home/nix.nix uses
        # posix-toolbox.nix-linter, wpaperd uses pkgs.backgrounds).
        {
          nixpkgs.overlays = [
            inputs.ptitfred-posix-toolbox.overlays.linter
            (import ../pkgs/overlay.nix)
          ];
        }
        ./desktop.nix
      ];
    };
  };

  testScript = builtins.readFile ./integration-test.py;
}
