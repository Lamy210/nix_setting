// Resolve test utilities before replacing the child's PATH. Nix sandboxes do
// not provide /usr/bin or /bin (except /bin/sh). Never include fixture paths.
pub fn resolver_shell() -> (std::path::PathBuf, std::ffi::OsString) {
    let mut dirs = Vec::new();
    let mut bash = None;
    for name in ["bash", "sed", "tr", "dirname", "basename", "readlink"] {
        let executable = std::path::PathBuf::from(
            schneeforge_core::which(name).unwrap_or_else(|| panic!("missing test utility: {name}")),
        );
        assert!(executable.is_absolute(), "test utility must be absolute");
        let dir = executable
            .parent()
            .expect("test utility parent")
            .to_path_buf();
        if !dirs.contains(&dir) {
            dirs.push(dir);
        }
        if name == "bash" {
            bash = Some(executable);
        }
    }
    (
        bash.expect("bash test executable"),
        std::env::join_paths(dirs).expect("test utility PATH"),
    )
}
