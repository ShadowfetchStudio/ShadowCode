use sha2::{Digest, Sha256};
use shadowcode_core::paths::AppPaths;
use std::{ffi::OsString, fs, os::unix::fs::MetadataExt, path::Path, time::UNIX_EPOCH};

#[derive(Debug, Eq, PartialEq)]
pub(super) enum Store {
    Default,
    Named([u8; 16]),
    Ephemeral,
}

/// AppPaths::discover honors absolute XDG paths on macOS. A cache-only change
/// does not identify a new settings/history profile.
pub(super) fn custom_xdg_profile(mut value: impl FnMut(&str) -> Option<OsString>) -> bool {
    ["XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME"]
        .iter()
        .any(|key| value(key).is_some_and(|v| Path::new(&v).is_absolute()))
}

/// WKWebView ignores Tauri's data_directory. A default-profile launch must
/// retain its existing website data; a custom profile must never borrow it.
pub(super) fn for_profile(profile: Option<&AppPaths>, supports_named_stores: bool) -> Store {
    let Some(profile) = profile else {
        return Store::Default;
    };
    if !supports_named_stores {
        return Store::Ephemeral;
    }
    // The caller canonicalizes all three directories. Include their identities
    // so a recreated directory at the same path starts with fresh drafts.
    let mut hash = Sha256::new().chain_update(b"ShadowCode WK profile store v1\0");
    for dir in [&profile.config, &profile.data, &profile.state] {
        let Ok(metadata) = fs::metadata(dir) else {
            return Store::Ephemeral;
        };
        let Some(created) = metadata
            .created()
            .ok()
            .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        else {
            return Store::Ephemeral;
        };
        let path = dir.as_os_str().as_encoded_bytes();
        hash.update(metadata.ino().to_be_bytes());
        hash.update(created.as_nanos().to_be_bytes());
        hash.update((path.len() as u64).to_be_bytes());
        hash.update(path);
    }
    let digest = hash.finalize();
    let mut id = [0u8; 16];
    id.copy_from_slice(&digest[..16]);
    id[6] = (id[6] & 0x0f) | 0x80; // UUIDv8, application-defined payload
    id[8] = (id[8] & 0x3f) | 0x80;
    Store::Named(id)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn xdg_profiles_follow_native_config_data_and_state_overrides() {
        for selected in ["XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_STATE_HOME"] {
            assert!(custom_xdg_profile(
                |k| (k == selected).then(|| "/custom".into())
            ));
        }
        assert!(custom_xdg_profile(|_| Some("/custom".into())));
        assert!(!custom_xdg_profile(
            |k| (k == "XDG_CACHE_HOME").then(|| "/custom".into())
        ));
        assert!(!custom_xdg_profile(|_| Some("relative".into())));
        assert!(!custom_xdg_profile(|_| None));
    }

    #[test]
    fn only_normal_launches_use_the_default_store() {
        assert_eq!(for_profile(None, true), Store::Default);
        assert_eq!(for_profile(None, false), Store::Default);
    }

    #[test]
    fn named_stores_distinguish_mixed_roots_replacements_and_older_macos() {
        let root = std::env::temp_dir()
            .canonicalize()
            .unwrap()
            .join(shadowcode_core::id());
        let first = AppPaths::isolated(&root.join("one")).unwrap();
        let second = AppPaths::isolated(&root.join("two")).unwrap();
        let original = for_profile(Some(&first), true);
        assert!(matches!(original, Store::Named(_)));
        assert_eq!(original, for_profile(Some(&first), true));
        let variants = [
            AppPaths {
                config: second.config.clone(),
                ..first.clone()
            },
            AppPaths {
                data: second.data.clone(),
                ..first.clone()
            },
            AppPaths {
                state: second.state.clone(),
                ..first.clone()
            },
            second,
        ];
        for variant in variants {
            assert_ne!(original, for_profile(Some(&variant), true));
        }
        assert_eq!(for_profile(Some(&first), false), Store::Ephemeral);
        fs::rename(&first.data, root.join("previous-data")).unwrap();
        assert_eq!(for_profile(Some(&first), true), Store::Ephemeral);
        fs::create_dir(&first.data).unwrap();
        assert_ne!(original, for_profile(Some(&first), true));
        fs::remove_dir_all(root).unwrap();
    }
}
