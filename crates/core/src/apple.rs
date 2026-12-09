//! Apple-specific selection model. No filesystem, subprocess or global mutations.
//! A selected candidate is not native readiness; a later collector must verify it.

use std::path::{Path, PathBuf};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AppleCandidate {
    pub developer_dir: PathBuf,
    pub build: String,
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct ApplePin {
    pub developer_dir: Option<PathBuf>,
    pub build: Option<String>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum AppleSelection {
    Unsupported,
    Unknown,
    Missing,
    Mismatch,
    Ambiguous,
    Candidate(AppleCandidate),
}

fn valid_build(value: &str) -> bool {
    !value.is_empty()
        && value.len() <= 64
        && value.bytes().all(|byte| byte.is_ascii_alphanumeric())
}

fn valid_path(path: &Path) -> bool {
    path.is_absolute()
        && !path.components().any(|part| {
            matches!(
                part,
                std::path::Component::ParentDir | std::path::Component::CurDir
            )
        })
}

fn valid_pin(pin: &ApplePin) -> bool {
    pin.developer_dir.as_deref().is_none_or(valid_path)
        && pin.build.as_deref().is_none_or(valid_build)
}

fn matches_pin(candidate: &AppleCandidate, pin: &ApplePin) -> bool {
    pin.developer_dir
        .as_ref()
        .is_none_or(|path| path == &candidate.developer_dir)
        && pin
            .build
            .as_ref()
            .is_none_or(|build| build == &candidate.build)
}

fn conflicting<T: PartialEq>(left: Option<&T>, right: Option<&T>) -> bool {
    matches!((left, right), (Some(a), Some(b)) if a != b)
}

/// Select among supplied observations, without asserting their authenticity.
/// The caller must canonicalize and verify native tool/SDK identities before
/// executing any command. Explicit selections never fall back to host default.
pub fn select_apple_candidate(
    os: &str,
    arch: &str,
    project: &ApplePin,
    invocation: &ApplePin,
    host_default: Option<&Path>,
    candidates: &[AppleCandidate],
) -> AppleSelection {
    if os != "macos" || arch != "aarch64" {
        return AppleSelection::Unsupported;
    }
    if !valid_pin(project) || !valid_pin(invocation) {
        return AppleSelection::Mismatch;
    }
    if conflicting(
        project.developer_dir.as_ref(),
        invocation.developer_dir.as_ref(),
    ) || conflicting(project.build.as_ref(), invocation.build.as_ref())
    {
        return AppleSelection::Mismatch;
    }
    if candidates.iter().any(|candidate| {
        !valid_path(&candidate.developer_dir) || !valid_build(&candidate.build)
    }) {
        return AppleSelection::Unknown;
    }
    let explicit = project.developer_dir.is_some()
        || project.build.is_some()
        || invocation.developer_dir.is_some()
        || invocation.build.is_some();
    let default = if explicit {
        None
    } else {
        match host_default {
            Some(path) if valid_path(path) => Some(path),
            _ => return AppleSelection::Unknown,
        }
    };

    let mut matches = candidates.iter().filter(|candidate| {
        matches_pin(candidate, project)
            && matches_pin(candidate, invocation)
            && default.is_none_or(|path| path == candidate.developer_dir.as_path())
    });
    match (matches.next(), matches.next()) {
        (Some(_), Some(_)) => AppleSelection::Ambiguous,
        (Some(candidate), None) => AppleSelection::Candidate(candidate.clone()),
        (None, _) if explicit => {
            let paths_match = candidates.iter().any(|candidate| {
                project
                    .developer_dir
                    .as_ref()
                    .is_none_or(|path| path == &candidate.developer_dir)
                    && invocation
                        .developer_dir
                        .as_ref()
                        .is_none_or(|path| path == &candidate.developer_dir)
            });
            let has_path = project.developer_dir.is_some() || invocation.developer_dir.is_some();
            let has_build = project.build.is_some() || invocation.build.is_some();
            if has_path && has_build && paths_match {
                AppleSelection::Mismatch
            } else {
                AppleSelection::Missing
            }
        }
        (None, _) => AppleSelection::Missing,
    }
}

#[cfg(all(test, unix))]
mod tests {
    use super::*;

    fn candidate(name: &str, build: &str) -> AppleCandidate {
        AppleCandidate {
            developer_dir: PathBuf::from(format!("/Applications/{name}.app/Contents/Developer")),
            build: build.to_owned(),
        }
    }

    fn build_pin(build: &str) -> ApplePin {
        ApplePin {
            build: Some(build.to_owned()),
            ..ApplePin::default()
        }
    }

    #[test]
    fn explicit_missing_does_not_fall_back() {
        let installed = candidate("Xcode", "17A1");
        assert_eq!(
            select_apple_candidate(
                "macos",
                "aarch64",
                &build_pin("17B2"),
                &ApplePin::default(),
                Some(&installed.developer_dir),
                std::slice::from_ref(&installed),
            ),
            AppleSelection::Missing
        );
    }

    #[test]
    fn explicit_conflicts_do_not_choose_precedence() {
        let installed = candidate("Xcode", "17A1");
        assert_eq!(
            select_apple_candidate(
                "macos",
                "aarch64",
                &build_pin("17A1"),
                &build_pin("17B2"),
                None,
                &[installed],
            ),
            AppleSelection::Mismatch
        );
    }

    #[test]
    fn explicit_path_and_build_must_match_same_candidate() {
        let first = candidate("Xcode", "17A1");
        let second = candidate("Xcode-Beta", "17B2");
        let path_pin = ApplePin {
            developer_dir: Some(first.developer_dir.clone()),
            ..ApplePin::default()
        };
        assert_eq!(
            select_apple_candidate(
                "macos",
                "aarch64",
                &path_pin,
                &build_pin("17B2"),
                None,
                &[first, second],
            ),
            AppleSelection::Mismatch
        );
    }

    #[test]
    fn duplicate_build_without_path_is_ambiguous() {
        let candidates = [candidate("Xcode", "17A1"), candidate("Xcode-2", "17A1")];
        assert_eq!(
            select_apple_candidate(
                "macos",
                "aarch64",
                &build_pin("17A1"),
                &ApplePin::default(),
                None,
                &candidates,
            ),
            AppleSelection::Ambiguous
        );
    }

    #[test]
    fn separate_projects_select_separate_candidates() {
        let candidates = [candidate("Xcode", "17A1"), candidate("Xcode-2", "17B2")];
        for expected in &candidates {
            assert_eq!(
                select_apple_candidate(
                    "macos",
                    "aarch64",
                    &build_pin(&expected.build),
                    &ApplePin::default(),
                    Some(&candidates[0].developer_dir),
                    &candidates,
                ),
                AppleSelection::Candidate(expected.clone())
            );
        }
    }

    #[test]
    fn host_default_requires_explicit_observation() {
        let installed = candidate("Xcode", "17A1");
        let pin = ApplePin::default();
        assert_eq!(
            select_apple_candidate(
                "macos",
                "aarch64",
                &pin,
                &pin,
                None,
                std::slice::from_ref(&installed),
            ),
            AppleSelection::Unknown
        );
        assert_eq!(
            select_apple_candidate(
                "macos",
                "aarch64",
                &pin,
                &pin,
                Some(&installed.developer_dir),
                std::slice::from_ref(&installed),
            ),
            AppleSelection::Candidate(installed.clone())
        );
    }

    #[test]
    fn relative_explicit_path_is_rejected() {
        let pin = ApplePin {
            developer_dir: Some(PathBuf::from("Xcode.app/Contents/Developer")),
            ..ApplePin::default()
        };
        assert_eq!(
            select_apple_candidate("macos", "aarch64", &pin, &pin, None, &[]),
            AppleSelection::Mismatch
        );
    }

    #[test]
    fn non_native_hosts_are_unsupported() {
        let pin = ApplePin::default();
        for (os, arch) in [
            ("linux", "aarch64"),
            ("windows", "x86_64"),
            ("macos", "x86_64"),
        ] {
            assert_eq!(
                select_apple_candidate(os, arch, &pin, &pin, None, &[]),
                AppleSelection::Unsupported
            );
        }
    }
}
