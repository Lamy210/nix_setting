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
        # Desktop is an independent Cargo workspace. Keep its lockfile as
        # the vendor source of truth; only Git dependencies need extra hashes.
        cargoRoot = "apps/desktop/src-tauri";
        buildAndTestSubdir = "apps/desktop/src-tauri";
        cargoLock = {
          lockFile = ../../apps/desktop/src-tauri/Cargo.lock;
          outputHashes = {
            # fetchgit (including submodules), measured at the pinned rev.
            "fix-path-env-0.0.0" = "sha256-UygkxJZoiJlsgp8PLf1zaSVsJZx1GGdQyTXqaFv3oGk=";
          };
        };
        nativeBuildInputs = pkgs.lib.optionals pkgs.stdenv.isLinux [
          pkgs.pkg-config
        ];
        buildInputs = pkgs.lib.optionals pkgs.stdenv.isLinux linuxBuildInputs;
        cargoBuildFlags = [ "--locked" ];
        cargoTestFlags = [ "--locked" ];
        # build.rs looks for the root workspace's already built CLI. Use the
        # Nix-built CLI from the same source/lock instead of fetching again.
        preBuild = ''
          mkdir -p target/release
          install -m755 ${config.packages.schneeforge}/bin/schneeforge target/release/schneeforge
        '';
        # Unlike a Tauri DMG bundle, buildRustPackage does not guarantee the
        # suffix-free externalBin installation expected by cli_sidecar_path.
        postInstall = ''
          install -m755 ${config.packages.schneeforge}/bin/schneeforge "$out/bin/schneeforge-cli"
        '';
        meta = {
          description = "SchneeForge Desktop (Tauri 2)";
          mainProgram = "schneeforge-desktop";
        };
      };
    };
}
