server_01.start()
server_01.wait_for_unit("nginx.service")

with subtest("NGinx configuration"):
  server_01.succeed("http --check-status --follow http://long.test.localhost/")
  server_01.succeed("http --check-status --follow http://long.test.localhost/example")
  server_01.succeed("http --check-status --follow http://long.test.localhost/example/")
  server_01.succeed("http --check-status --follow http://test.localhost/")
  server_01.succeed("http --check-status --follow http://test.localhost/example")
  server_01.succeed("http --check-status --follow http://test.localhost/example/")

with subtest("Lix"):
  server_01.succeed("nix --version | grep 'Lix'")
  server_01.succeed("nix --version | grep '2.95'")

  server_01.succeed("which colmena")

  # Recent version of colmena expect a configuration file event for nix-info. This is a bug.
  server_01.execute("touch hive.nix")

  server_01.succeed("RUST_LOG=info colmena nix-info 2>&1 | grep 'Nix Version: 2.95'")

with subtest("Desktop"):
  desktop_01.start()
  desktop_01.wait_for_unit("multi-user.target")

  # Home Manager activates user environments at boot through a system service.
  # Headless-safe: user services (waybar, wpaperd, ...) are only reloaded when
  # a systemd user session is actually running.
  desktop_01.wait_for_unit("home-manager-test.service")

  # The user environment is in place
  desktop_01.succeed("test -f /home/test/.config/nvim/init.lua")
  desktop_01.succeed("test -f /home/test/.config/hypr/hyprland.lua")
  desktop_01.succeed("test -f /home/test/.config/hypr/desktop.lua")

  # Desktop system bits are present
  desktop_01.succeed("test -x /run/current-system/sw/bin/hyprland")

  # Neovim loads the user configuration cleanly (headless start + immediate quit).
  # We deliberately don't open a file: the config's treesitter autocmd installs
  # parsers at runtime, which needs network and a compiler — neither is available
  # in a hermetic VM. Starting and quitting exercises config/plugin loading only.
  desktop_01.succeed(
      "sudo -u test env USER=test HOME=/home/test "
      "XDG_CONFIG_HOME=/home/test/.config XDG_DATA_HOME=/home/test/.local/share "
      "PATH=/home/test/.nix-profile/bin:/run/current-system/sw/bin "
      "nvim --headless +qa"
  )
