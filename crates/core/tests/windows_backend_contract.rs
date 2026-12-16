use schneeforge_core::execution::{
    build_wsl_argv, strip_wsl_distro_args, validate_backend_info, validate_wsl_repo_path,
    BackendInfo, BACKEND_PROTOCOL_VERSION,
};

fn valid_backend() -> BackendInfo {
    BackendInfo {
        protocol_version: BACKEND_PROTOCOL_VERSION,
        app_version: "0.2.0-rc.7".into(),
        os: "linux".into(),
        arch: "x86_64".into(),
    }
}

#[test]
fn helper_requires_protocol_and_app_version_match() {
    let valid = valid_backend();
    assert!(validate_backend_info(&valid, "0.2.0-rc.7").is_ok());

    let mut protocol_mismatch = valid.clone();
    protocol_mismatch.protocol_version += 1;
    assert!(validate_backend_info(&protocol_mismatch, "0.2.0-rc.7").is_err());

    let mut app_mismatch = valid;
    app_mismatch.app_version = "0.2.0-rc.6".into();
    assert!(validate_backend_info(&app_mismatch, "0.2.0-rc.7").is_err());
}

#[test]
fn helper_requires_linux_and_supported_architecture() {
    let mut windows = valid_backend();
    windows.os = "windows".into();
    assert!(validate_backend_info(&windows, "0.2.0-rc.7").is_err());

    let mut unsupported_arch = valid_backend();
    unsupported_arch.arch = "riscv64".into();
    assert!(validate_backend_info(&unsupported_arch, "0.2.0-rc.7").is_err());

    let mut arm = valid_backend();
    arm.arch = "aarch64".into();
    assert!(validate_backend_info(&arm, "0.2.0-rc.7").is_ok());
}

#[test]
fn backend_info_is_machine_readable_json() {
    let json = serde_json::to_string(&valid_backend()).unwrap();
    let parsed: BackendInfo = serde_json::from_str(&json).unwrap();
    assert_eq!(parsed, valid_backend());
    assert!(serde_json::from_str::<BackendInfo>(r#"{"protocol_version":1}"#).is_err());
}

#[test]
fn repo_accepts_absolute_linux_path_only() {
    assert!(validate_wsl_repo_path("/home/alice/nix_setting").is_ok());
    assert!(validate_wsl_repo_path("/home/alice/My Project").is_ok());
    assert!(validate_wsl_repo_path(" /home/alice/nix_setting").is_err());
    assert!(validate_wsl_repo_path(r"C:\src\nix_setting").is_err());
    assert!(validate_wsl_repo_path(r"\\server\share").is_err());
    assert!(validate_wsl_repo_path("relative/path").is_err());
    assert!(validate_wsl_repo_path("").is_err());
}

#[test]
fn wsl_argv_preserves_metacharacters_as_distinct_arguments() {
    let forwarded = vec!["apply".into(), "a b;$(x)".into()];
    assert_eq!(
        build_wsl_argv("Ubuntu Dev", &forwarded),
        vec![
            "-d",
            "Ubuntu Dev",
            "--exec",
            "schneeforge",
            "apply",
            "a b;$(x)",
        ]
    );
}

#[test]
fn launcher_only_wsl_selector_is_removed_before_forwarding() {
    let separated = vec![
        "--repo".into(),
        "/home/alice/project".into(),
        "--wsl-distro".into(),
        "Ubuntu Dev".into(),
        "apply".into(),
    ];
    assert_eq!(
        strip_wsl_distro_args(&separated).unwrap(),
        vec!["--repo", "/home/alice/project", "apply"]
    );

    let equals = vec!["apply".into(), "--wsl-distro=Debian".into()];
    assert_eq!(strip_wsl_distro_args(&equals).unwrap(), vec!["apply"]);
}

#[test]
fn malformed_wsl_selector_fails_closed() {
    assert!(strip_wsl_distro_args(&["--wsl-distro".into()]).is_err());
    assert!(strip_wsl_distro_args(&["--wsl-distro=".into(), "apply".into()]).is_err());
}

#[test]
fn selector_like_argument_after_double_dash_is_preserved() {
    let raw = vec![
        "apply".into(),
        "--".into(),
        "--wsl-distro".into(),
        "literal".into(),
    ];
    assert_eq!(strip_wsl_distro_args(&raw).unwrap(), raw);
}

#[cfg(windows)]
#[test]
fn tool_resolver_uses_windows_path_separator() {
    use schneeforge_core::tool::{ToolResolver, ToolSource};

    let dir = std::env::temp_dir().join(format!(
        "schneeforge-windows-path-contract-{}",
        std::process::id()
    ));
    let _ = std::fs::remove_dir_all(&dir);
    std::fs::create_dir_all(&dir).unwrap();
    std::fs::write(dir.join("portable-tool"), b"contract fixture").unwrap();

    let original_path = std::env::var_os("PATH");
    std::env::set_var("PATH", std::env::join_paths([&dir]).unwrap());
    let resolved = ToolResolver::with_known_paths(vec![]).resolve_tool("portable-tool");
    match original_path {
        Some(path) => std::env::set_var("PATH", path),
        None => std::env::remove_var("PATH"),
    }
    let _ = std::fs::remove_dir_all(&dir);

    assert_eq!(resolved.map(|tool| tool.source), Some(ToolSource::Path));
}

// The same contract suite is executed on the Windows native runner and the
// Unix workspace test lanes. Never mutate the parent test process environment
// or create real user state directories just to validate a dirs upgrade.
#[cfg(target_os = "linux")]
#[test]
fn dirs_linux_state_and_data_contract() {
    use std::path::PathBuf;
    use std::process::Command;

    const CASE: &str = "SCHNEEFORGE_TEST_DIRS_PATH_CASE";
    let home = PathBuf::from("/schneeforge-dirs-fixture/home");
    let state = PathBuf::from("/schneeforge-dirs-fixture/state");
    let data = PathBuf::from("/schneeforge-dirs-fixture/data");

    if let Some(case) = std::env::var_os(CASE) {
        let (expected_state, expected_data) = match case.to_str() {
            Some("absolute") => (state, data),
            Some("unset" | "empty" | "relative") => {
                (home.join(".local/state"), home.join(".local/share"))
            }
            _ => panic!("unexpected dirs contract case"),
        };
        assert_eq!(dirs::state_dir(), Some(expected_state));
        assert_eq!(dirs::data_dir(), Some(expected_data.clone()));
        let expected_cache = if schneeforge_core::managed_nix::is_root() {
            schneeforge_core::managed_nix::privileged_state_dir().join("managed-nix/cache")
        } else {
            expected_data.join("schneeforge/managed-nix")
        };
        assert_eq!(
            schneeforge_core::managed_nix::cache_path("2.35.1").unwrap(),
            expected_cache.join("2.35.1/nix-installer")
        );
        return;
    }

    for case in ["absolute", "unset", "empty", "relative"] {
        let mut child = Command::new(std::env::current_exe().unwrap());
        child
            .args(["--exact", "dirs_linux_state_and_data_contract"])
            .env(CASE, case)
            .env("HOME", &home)
            .env_remove("XDG_STATE_HOME")
            .env_remove("XDG_DATA_HOME");
        match case {
            "absolute" => {
                child
                    .env("XDG_STATE_HOME", &state)
                    .env("XDG_DATA_HOME", &data);
            }
            "empty" => {
                child.env("XDG_STATE_HOME", "").env("XDG_DATA_HOME", "");
            }
            "relative" => {
                child
                    .env("XDG_STATE_HOME", "relative-state")
                    .env("XDG_DATA_HOME", "relative-data");
            }
            _ => {}
        }
        let output = child.output().unwrap();
        assert!(
            output.status.success(),
            "dirs case {case}: {} {}",
            String::from_utf8_lossy(&output.stdout),
            String::from_utf8_lossy(&output.stderr)
        );
        assert!(
            String::from_utf8_lossy(&output.stdout).contains("1 passed"),
            "child must execute the selected contract"
        );
    }
}

#[cfg(target_os = "macos")]
#[test]
fn dirs_macos_data_fallback_contract() {
    let home = dirs::home_dir().expect("runner home directory");
    let data = home.join("Library/Application Support");
    assert_eq!(dirs::state_dir(), None);
    assert_eq!(dirs::data_dir(), Some(data.clone()));
    let expected_cache = if schneeforge_core::managed_nix::is_root() {
        schneeforge_core::managed_nix::privileged_state_dir().join("managed-nix/cache")
    } else {
        data.join("schneeforge/managed-nix")
    };
    assert_eq!(
        schneeforge_core::managed_nix::cache_path("2.35.1").unwrap(),
        expected_cache.join("2.35.1/nix-installer")
    );
}

#[cfg(windows)]
#[test]
fn dirs_windows_data_fallback_contract() {
    assert_eq!(dirs::state_dir(), None);
    let data = dirs::data_dir().expect("Windows roaming application data");
    assert!(data.is_absolute());
    assert_eq!(dirs::config_dir(), Some(data.clone()));
    assert_eq!(
        schneeforge_core::managed_nix::cache_path("2.35.1").unwrap(),
        data.join("schneeforge")
            .join("managed-nix")
            .join("2.35.1")
            .join("nix-installer")
    );
}
