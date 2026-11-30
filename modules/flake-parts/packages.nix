_: {
  perSystem =
    { config, pkgs, ... }:
    let
      linuxBuildInputs = with pkgs; [
        webkitgtk_4_1
        gtk3
        libayatana-appindicator
        librsvg
      ];
    in
    {
      packages.schneeforge = pkgs.rustPlatform.buildRustPackage {
        pname = "schneeforge";
        version = "0.2.0-rc.7";
        src = ../..;
        cargoLock.lockFile = ../../Cargo.lock;
        cargoBuildFlags = [ "--locked" ];
        cargoTestFlags = [ "--locked" ];
        # CLI integration tests intentionally use debug-only offline fixtures.
        # Keep the shipped binary optimized; only the check profile is debug.
        checkType = "debug";
        nativeCheckInputs = [
          config.packages.managed-git
          pkgs.coreutils
          pkgs.bash
          pkgs.gnused
        ];
        # The sandbox starts without a usable login identity or writable HOME.
        # Give only the test process an isolated state/config/cache root.
        preCheck = ''
          export HOME="$(mktemp -d)"
          export USER=schneeforge-test
          export LOGNAME="$USER"
          export XDG_STATE_HOME="$HOME/state"
          export XDG_CONFIG_HOME="$HOME/config"
          export XDG_CACHE_HOME="$HOME/cache"
        '';
        meta = {
          description = "Declarative Developer Workstation Manager";
          mainProgram = "schneeforge";
        };
      };

      packages.schneeforge-desktop = pkgs.rustPlatform.buildRustPackage {
        pname = "schneeforge-desktop";
        version = "0.2.0-rc.7";
        src = ../..;
        cargoHash = "sha256-7+VTcjt7+N0NRW0/dSj01VqYSksCXDi89wMPVo8pyn4=";
        nativeBuildInputs = pkgs.lib.optionals pkgs.stdenv.isLinux [
          pkgs.pkg-config
        ];
        buildInputs = pkgs.lib.optionals pkgs.stdenv.isLinux linuxBuildInputs;
        cargoBuildCommand = "cargo build --release --manifest-path apps/desktop/src-tauri/Cargo.toml";
        cargoCheckCommand = "cargo check --manifest-path apps/desktop/src-tauri/Cargo.toml";
        cargoTestCommand = null;
        meta = {
          description = "SchneeForge Desktop (Tauri 2)";
          mainProgram = "schneeforge-desktop";
        };
      };
    };
}
