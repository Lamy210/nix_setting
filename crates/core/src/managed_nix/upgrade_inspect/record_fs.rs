//! Read-only record acquisition from a caller-verified local Unix directory.
//!
//! This is not yet invoked by a CLI or a host collector. The caller must
//! establish that the directory is on a trusted local filesystem. Ownership
//! and mode checks do not prove mount locality, absence of ACLs, or record
//! authenticity. No privilege escalation or writes are performed.

use std::fs::{File, OpenOptions};
use std::io;
use std::mem::MaybeUninit;
use std::os::fd::{AsRawFd, FromRawFd};
use std::os::unix::fs::{MetadataExt, OpenOptionsExt};
use std::path::Path;

use super::{
    observe_installation_markers, observe_ownership, observe_receipt, Observation, RecordEvidence,
    RecordSource,
};

/// An opened directory descriptor keeps subsequent lookups relative to the
/// same directory even if its pathname changes.
pub struct RecordDirectory {
    directory: File,
    owner_uid: u32,
}

/// The three filesystem observations obtained from one opened Nix directory.
#[derive(Debug, Clone)]
pub struct RecordObservations {
    pub installation_markers: Observation<bool>,
    pub receipt: RecordEvidence,
    pub installation_ownership: RecordEvidence,
}

impl RecordObservations {
    fn unavailable(error: io::Error) -> Self {
        let kind = error.kind();
        Self {
            installation_markers: Observation::Error {
                reason: if kind == io::ErrorKind::PermissionDenied {
                    super::ObservationReason::PermissionDenied
                } else {
                    super::ObservationReason::IoError
                },
            },
            receipt: observe_receipt(RecordSource::<File>::Unavailable(kind.into())),
            installation_ownership: observe_ownership(RecordSource::<File>::Unavailable(
                kind.into(),
            )),
        }
    }
}

impl RecordDirectory {
    /// Preserve failure to acquire the caller-verified root as observation
    /// errors. Only an absent child within a successfully opened root is
    /// evidence of absence; a missing root itself is not.
    pub fn collect_from_root(root: io::Result<Self>) -> RecordObservations {
        match root {
            Ok(root) => root.collect_nix_records(),
            Err(error) => RecordObservations::unavailable(error),
        }
    }

    /// Collect records relative to a caller-verified local filesystem root.
    /// The fixed child name is nix. Only a missing entry in the opened parent
    /// counts as absent; a symlink, failed open or replacement is an error.
    /// Mount locality and ACLs must be established by the caller beforehand.
    pub fn collect_nix_records(&self) -> RecordObservations {
        match self.open_child_directory(c"nix") {
            Ok(Some(nix)) => RecordObservations {
                installation_markers: nix.installation_markers(),
                receipt: nix.receipt(),
                installation_ownership: nix.ownership(),
            },
            Ok(None) => RecordObservations {
                installation_markers: Observation::Known { value: false },
                receipt: observe_receipt(RecordSource::<File>::Missing),
                installation_ownership: observe_ownership(RecordSource::<File>::Missing),
            },
            Err(error) => RecordObservations::unavailable(error),
        }
    }

    /// Open a caller-verified local directory, normally /nix.
    /// Reject symlinks and directories writable by group or other users.
    pub fn open(root: &Path) -> io::Result<Self> {
        Self::open_for_uid(root, 0)
    }

    fn open_for_uid(root: &Path, owner_uid: u32) -> io::Result<Self> {
        let directory = OpenOptions::new()
            .read(true)
            .custom_flags(libc::O_DIRECTORY | libc::O_NOFOLLOW | libc::O_NONBLOCK)
            .open(root)?;
        let metadata = directory.metadata()?;
        if !metadata.is_dir() || metadata.uid() != owner_uid || metadata.mode() & 0o022 != 0 {
            return Err(io::ErrorKind::PermissionDenied.into());
        }
        Ok(Self {
            directory,
            owner_uid,
        })
    }

    pub fn receipt(&self) -> RecordEvidence {
        observe_receipt(self.open_record(c"receipt.json"))
    }

    pub fn ownership(&self) -> RecordEvidence {
        observe_ownership(self.open_record(c"schneeforge-managed.json"))
    }

    /// Observe the same three markers as installer preflight without following
    /// symlinks. A dangling final marker counts as present, while an unsafe
    /// intermediate directory or an observation failure remains an error.
    pub fn installation_markers(&self) -> Observation<bool> {
        observe_installation_markers([
            self.stat_record(c"store").map(|_| ()),
            self.nested_var_nix_marker(),
            self.stat_record(c"receipt.json").map(|_| ()),
        ])
    }

    fn nested_var_nix_marker(&self) -> io::Result<()> {
        match self.open_child_directory(c"var")? {
            Some(var) => var.stat_record(c"nix").map(|_| ()),
            None => Err(io::ErrorKind::NotFound.into()),
        }
    }

    // Only fixed child names are used by the two observation paths.
    fn open_child_directory(&self, name: &std::ffi::CStr) -> io::Result<Option<Self>> {
        let before = match self.stat_record(name) {
            Ok(stat) => stat,
            Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(None),
            Err(error) => return Err(error),
        };
        self.check_directory(&before)?;
        // SAFETY: the directory descriptor and fixed C string are live.
        let fd = unsafe {
            libc::openat(
                self.directory.as_raw_fd(),
                name.as_ptr(),
                libc::O_RDONLY
                    | libc::O_DIRECTORY
                    | libc::O_NOFOLLOW
                    | libc::O_NONBLOCK
                    | libc::O_CLOEXEC,
            )
        };
        if fd < 0 {
            let error = io::Error::last_os_error();
            // A directory observed just above vanished: do not convert a
            // race into evidence that the installation marker is absent.
            return Err(if error.kind() == io::ErrorKind::NotFound {
                io::ErrorKind::InvalidData.into()
            } else {
                error
            });
        }
        // SAFETY: openat returned a new owned descriptor.
        let directory = unsafe { File::from_raw_fd(fd) };
        let after = stat_file(&directory)?;
        self.check_directory(&after)?;
        if before.st_dev != after.st_dev || before.st_ino != after.st_ino {
            return Err(io::ErrorKind::InvalidData.into());
        }
        Ok(Some(Self {
            directory,
            owner_uid: self.owner_uid,
        }))
    }

    fn check_directory(&self, stat: &libc::stat) -> io::Result<()> {
        if stat.st_mode & libc::S_IFMT != libc::S_IFDIR {
            return Err(io::ErrorKind::InvalidData.into());
        }
        if stat.st_uid != self.owner_uid || stat.st_mode & 0o022 != 0 {
            return Err(io::ErrorKind::PermissionDenied.into());
        }
        Ok(())
    }

    // Only fixed basenames are passed by the two public observation methods.
    fn open_record(&self, name: &std::ffi::CStr) -> RecordSource<File> {
        let before = match self.stat_record(name) {
            Ok(stat) => stat,
            Err(error) if error.kind() == io::ErrorKind::NotFound => {
                return RecordSource::Missing;
            }
            Err(error) => return RecordSource::Unavailable(error),
        };
        if let Err(error) = self.check_regular(&before) {
            return RecordSource::Unavailable(error);
        }
        // SAFETY: directory is a live descriptor; name is a NUL-terminated
        // fixed basename. No create flag is supplied, and no mode is needed.
        let fd = unsafe {
            libc::openat(
                self.directory.as_raw_fd(),
                name.as_ptr(),
                libc::O_RDONLY | libc::O_NOFOLLOW | libc::O_NONBLOCK | libc::O_CLOEXEC,
            )
        };
        if fd < 0 {
            return RecordSource::Unavailable(io::Error::last_os_error());
        }
        // SAFETY: openat returned a new owned descriptor. File closes it once.
        let file = unsafe { File::from_raw_fd(fd) };
        let after = match stat_file(&file) {
            Ok(stat) => stat,
            Err(error) => return RecordSource::Unavailable(error),
        };
        if let Err(error) = self.check_regular(&after) {
            return RecordSource::Unavailable(error);
        }
        // Reject replacement between observation and open; this is not an
        // authentication proof or a defense against privileged concurrent writes.
        if before.st_dev != after.st_dev || before.st_ino != after.st_ino {
            return RecordSource::Unavailable(io::ErrorKind::InvalidData.into());
        }
        RecordSource::Opened(file)
    }

    fn check_regular(&self, stat: &libc::stat) -> io::Result<()> {
        if stat.st_mode & libc::S_IFMT != libc::S_IFREG {
            return Err(io::ErrorKind::InvalidData.into());
        }
        if stat.st_uid != self.owner_uid || stat.st_mode & 0o022 != 0 {
            return Err(io::ErrorKind::PermissionDenied.into());
        }
        Ok(())
    }

    fn stat_record(&self, name: &std::ffi::CStr) -> io::Result<libc::stat> {
        stat_at(&self.directory, name)
    }
}

fn stat_at(directory: &File, name: &std::ffi::CStr) -> io::Result<libc::stat> {
    let mut stat = MaybeUninit::<libc::stat>::uninit();
    // SAFETY: the descriptor and C string are live, and the output buffer
    // is writable. Only a successful fstatat initializes it.
    let result = unsafe {
        libc::fstatat(
            directory.as_raw_fd(),
            name.as_ptr(),
            stat.as_mut_ptr(),
            libc::AT_SYMLINK_NOFOLLOW,
        )
    };
    if result != 0 {
        return Err(io::Error::last_os_error());
    }
    // SAFETY: fstatat succeeded and initialized the stat buffer.
    Ok(unsafe { stat.assume_init() })
}

fn stat_file(file: &File) -> io::Result<libc::stat> {
    let mut stat = MaybeUninit::<libc::stat>::uninit();
    // SAFETY: live file descriptor and writable output buffer.
    if unsafe { libc::fstat(file.as_raw_fd(), stat.as_mut_ptr()) } != 0 {
        return Err(io::Error::last_os_error());
    }
    // SAFETY: fstat succeeded.
    Ok(unsafe { stat.assume_init() })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::managed_nix::upgrade_inspect::RecordState;
    use std::fs;
    use std::os::unix::ffi::OsStrExt;
    use std::os::unix::fs::{symlink, PermissionsExt};
    use std::path::PathBuf;
    use std::sync::atomic::{AtomicU64, Ordering};

    struct Fixture(PathBuf);

    impl Fixture {
        fn new() -> Self {
            static NEXT: AtomicU64 = AtomicU64::new(0);
            let path = std::env::temp_dir().join(format!(
                "sf-record-fs-{}-{}",
                std::process::id(),
                NEXT.fetch_add(1, Ordering::Relaxed)
            ));
            fs::create_dir(&path).unwrap();
            fs::set_permissions(&path, fs::Permissions::from_mode(0o700)).unwrap();
            Self(path)
        }

        fn open(&self) -> io::Result<RecordDirectory> {
            RecordDirectory::open_for_uid(&self.0, fs::metadata(&self.0)?.uid())
        }
    }

    impl Drop for Fixture {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn regular_records_are_read_without_mutating_contents() {
        let fixture = Fixture::new();
        let receipt = fixture.0.join("receipt.json");
        let owner = fixture.0.join("schneeforge-managed.json");
        let body = br#"{"version":"2.35.4","actions":[]}"#;
        let owner_body = serde_json::to_vec(&crate::managed_nix::OwnershipRecord::new(
            "2.35.4",
            "a".repeat(64),
        ))
        .unwrap();
        fs::write(&receipt, body).unwrap();
        fs::write(&owner, &owner_body).unwrap();
        for path in [&receipt, &owner] {
            fs::set_permissions(path, fs::Permissions::from_mode(0o600)).unwrap();
        }
        let dir = fixture.open().unwrap();
        assert_eq!(dir.receipt().state, RecordState::RecordValid);
        assert_eq!(dir.ownership().state, RecordState::RecordValid);
        assert_eq!(fs::read(receipt).unwrap(), body);
        assert_eq!(fs::read(owner).unwrap(), owner_body);
    }

    #[test]
    fn missing_entry_is_distinct_from_dangling_or_live_symlink() {
        let fixture = Fixture::new();
        let dir = fixture.open().unwrap();
        assert_eq!(dir.receipt().state, RecordState::Missing);
        let path = fixture.0.join("receipt.json");
        let target = fixture.0.join("target");
        symlink(&target, &path).unwrap();
        assert_eq!(dir.receipt().state, RecordState::IoError);
        fs::write(target, br#"{"version":"2.35.4"}"#).unwrap();
        assert_eq!(dir.receipt().state, RecordState::IoError);
    }

    #[test]
    fn directory_and_fifo_are_rejected_before_read() {
        let fixture = Fixture::new();
        fs::create_dir(fixture.0.join("receipt.json")).unwrap();
        let fifo = fixture.0.join("schneeforge-managed.json");
        let name = std::ffi::CString::new(fifo.as_os_str().as_bytes()).unwrap();
        // SAFETY: name is a live NUL-terminated path inside the test directory.
        assert_eq!(unsafe { libc::mkfifo(name.as_ptr(), 0o600) }, 0);
        let dir = fixture.open().unwrap();
        assert_eq!(dir.receipt().state, RecordState::IoError);
        assert_eq!(dir.ownership().state, RecordState::IoError);
    }

    #[test]
    fn writable_or_wrong_owner_is_rejected() {
        let fixture = Fixture::new();
        let receipt = fixture.0.join("receipt.json");
        fs::write(&receipt, br#"{"version":"2.35.4"}"#).unwrap();
        fs::set_permissions(&receipt, fs::Permissions::from_mode(0o666)).unwrap();
        assert_eq!(
            fixture.open().unwrap().receipt().state,
            RecordState::PermissionDenied
        );
        let uid = fs::metadata(&fixture.0).unwrap().uid();
        assert!(RecordDirectory::open_for_uid(&fixture.0, uid ^ 1).is_err());
        fs::set_permissions(&fixture.0, fs::Permissions::from_mode(0o777)).unwrap();
        assert!(fixture.open().is_err());
    }

    #[test]
    fn directory_descriptor_keeps_lookup_bound_to_opened_directory() {
        let fixture = Fixture::new();
        let original = fixture.0.join("original");
        let moved = fixture.0.join("moved");
        fs::create_dir(&original).unwrap();
        fs::set_permissions(&original, fs::Permissions::from_mode(0o700)).unwrap();
        let uid = fs::metadata(&original).unwrap().uid();
        let dir = RecordDirectory::open_for_uid(&original, uid).unwrap();
        fs::rename(&original, &moved).unwrap();
        fs::create_dir(&original).unwrap();
        let record = original.join("receipt.json");
        fs::write(&record, br#"{"version":"2.35.4"}"#).unwrap();
        assert_eq!(dir.receipt().state, RecordState::Missing);
        let record = moved.join("receipt.json");
        fs::write(&record, br#"{"version":"2.35.4"}"#).unwrap();
        fs::set_permissions(&record, fs::Permissions::from_mode(0o600)).unwrap();
        assert_eq!(dir.receipt().state, RecordState::RecordValid);
    }

    #[test]
    fn marker_observation_preserves_absence_and_dangling_final_entries() {
        let fixture = Fixture::new();
        let dir = fixture.open().unwrap();
        assert_eq!(
            dir.installation_markers(),
            Observation::Known { value: false }
        );
        let var = fixture.0.join("var");
        fs::create_dir(&var).unwrap();
        fs::set_permissions(&var, fs::Permissions::from_mode(0o700)).unwrap();
        assert_eq!(
            dir.installation_markers(),
            Observation::Known { value: false }
        );
        for marker in ["store", "var/nix", "receipt.json"] {
            let path = fixture.0.join(marker);
            symlink(fixture.0.join("missing-target"), &path).unwrap();
            assert_eq!(
                dir.installation_markers(),
                Observation::Known { value: true }
            );
            fs::remove_file(path).unwrap();
        }
    }

    #[test]
    fn unsafe_intermediate_marker_directory_is_not_absence() {
        let fixture = Fixture::new();
        let dir = fixture.open().unwrap();
        let var = fixture.0.join("var");
        symlink(fixture.0.join("missing-target"), &var).unwrap();
        assert_eq!(
            dir.installation_markers(),
            Observation::Error {
                reason: super::super::ObservationReason::IoError,
            }
        );
        fs::remove_file(&var).unwrap();
        fs::create_dir(&var).unwrap();
        fs::set_permissions(&var, fs::Permissions::from_mode(0o777)).unwrap();
        assert_eq!(
            dir.installation_markers(),
            Observation::Error {
                reason: super::super::ObservationReason::PermissionDenied,
            }
        );
    }

    #[test]
    fn root_acquisition_failure_is_never_installation_absence() {
        let fixture = Fixture::new();
        let uid = fs::metadata(&fixture.0).unwrap().uid();
        let missing = RecordDirectory::open_for_uid(&fixture.0.join("missing"), uid);
        let wrong_owner = RecordDirectory::open_for_uid(&fixture.0, uid ^ 1);
        for (root, reason, state) in [
            (
                missing,
                super::super::ObservationReason::IoError,
                RecordState::IoError,
            ),
            (
                wrong_owner,
                super::super::ObservationReason::PermissionDenied,
                RecordState::PermissionDenied,
            ),
        ] {
            let report = RecordDirectory::collect_from_root(root);
            assert_eq!(report.installation_markers, Observation::Error { reason });
            assert_eq!(report.receipt.state, state);
            assert_eq!(report.installation_ownership.state, state);
        }

        let absent = RecordDirectory::collect_from_root(fixture.open());
        assert_eq!(
            absent.installation_markers,
            Observation::Known { value: false }
        );
        assert_eq!(absent.receipt.state, RecordState::Missing);
        assert_eq!(absent.installation_ownership.state, RecordState::Missing);
    }

    #[test]
    fn root_collection_distinguishes_absent_and_present_records() {
        let fixture = Fixture::new();
        let root = fixture.open().unwrap();
        let missing = root.collect_nix_records();
        assert_eq!(
            missing.installation_markers,
            Observation::Known { value: false }
        );
        assert_eq!(missing.receipt.state, RecordState::Missing);
        assert_eq!(missing.installation_ownership.state, RecordState::Missing);

        let nix = fixture.0.join("nix");
        fs::create_dir(&nix).unwrap();
        fs::set_permissions(&nix, fs::Permissions::from_mode(0o700)).unwrap();
        let receipt = nix.join("receipt.json");
        let body = br#"{"version":"2.35.4","actions":[]}"#;
        fs::write(&receipt, body).unwrap();
        fs::set_permissions(&receipt, fs::Permissions::from_mode(0o600)).unwrap();
        let present = root.collect_nix_records();
        assert_eq!(
            present.installation_markers,
            Observation::Known { value: true }
        );
        assert_eq!(present.receipt.state, RecordState::RecordValid);
        assert_eq!(present.installation_ownership.state, RecordState::Missing);
        assert_eq!(fs::read(receipt).unwrap(), body);
    }

    #[test]
    fn root_collection_rejects_unsafe_nix_entry() {
        let fixture = Fixture::new();
        let root = fixture.open().unwrap();
        let nix = fixture.0.join("nix");
        symlink(fixture.0.join("missing-target"), &nix).unwrap();
        let blocked = root.collect_nix_records();
        assert_eq!(
            blocked.installation_markers,
            Observation::Error {
                reason: super::super::ObservationReason::IoError,
            }
        );
        assert_eq!(blocked.receipt.state, RecordState::IoError);
        assert_eq!(blocked.installation_ownership.state, RecordState::IoError);
        fs::remove_file(&nix).unwrap();
        fs::create_dir(&nix).unwrap();
        fs::set_permissions(&nix, fs::Permissions::from_mode(0o777)).unwrap();
        let blocked = root.collect_nix_records();
        assert_eq!(
            blocked.installation_markers,
            Observation::Error {
                reason: super::super::ObservationReason::PermissionDenied,
            }
        );
        assert_eq!(blocked.receipt.state, RecordState::PermissionDenied);
        assert_eq!(
            blocked.installation_ownership.state,
            RecordState::PermissionDenied
        );
    }

    #[test]
    fn directory_symlink_is_not_followed() {
        let fixture = Fixture::new();
        let path = fixture.0.join("alias");
        symlink(&fixture.0, &path).unwrap();
        let uid = fs::metadata(&fixture.0).unwrap().uid();
        assert!(RecordDirectory::open_for_uid(&path, uid).is_err());
    }
}
