//! App-managed local storage and validation for per-bot H.264 MP4 avatar motion clips.
//! Clips live under `<app_data>/bot-motion/<bot_id>/<asset_id>.mp4` (or `_draft` before save).
//! Deleting one bot removes only its own directory and never affects another bot's assets.

use anyhow::{bail, ensure, Context, Result};
use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};

pub const MAX_MOTION_CLIP_BYTES: u64 = 12 * 1024 * 1024;
pub const DRAFT_OWNER: &str = "_draft";

pub const MOTION_STATES: &[&str] = &[
    "idle",
    "thinking",
    "working",
    "typing",
    "reading",
    "waiting",
    "listening",
    "speaking",
    "done",
    "error",
];

pub fn is_valid_state(state: &str) -> bool {
    MOTION_STATES.contains(&state)
}

pub fn is_valid_asset_id(id: &str) -> bool {
    (8..=64).contains(&id.len())
        && id
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_' || b == b'-')
}

pub fn is_valid_owner_id(owner: &str) -> bool {
    owner == DRAFT_OWNER
        || ((1..=128).contains(&owner.len())
            && owner
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-'))
}

fn motion_root(app_data: &Path) -> PathBuf {
    app_data.join("bot-motion")
}

fn owner_dir(app_data: &Path, owner_id: &str) -> Result<PathBuf> {
    ensure!(is_valid_owner_id(owner_id), "Invalid bot identifier");
    Ok(motion_root(app_data).join(owner_id))
}

pub fn clip_path(app_data: &Path, owner_id: &str, asset_id: &str) -> Result<PathBuf> {
    ensure!(
        is_valid_asset_id(asset_id),
        "Invalid motion clip identifier"
    );
    Ok(owner_dir(app_data, owner_id)?.join(format!("{asset_id}.mp4")))
}

/// Validate that `bytes` is a well-formed ISO-BMFF MP4 container carrying an H.264 (`avc1`/`avc3`) video track.
pub fn validate_h264_mp4(bytes: &[u8]) -> Result<()> {
    ensure!(
        !bytes.is_empty() && (bytes.len() as u64) <= MAX_MOTION_CLIP_BYTES,
        "Choose an H.264 MP4 clip up to 12 MiB."
    );
    ensure!(
        bytes.len() >= 24,
        "This file is too small to be a valid MP4 video."
    );

    let mut has_ftyp = false;
    let mut has_moov = false;
    let mut has_avc = false;
    let mut pos = 0usize;

    while pos + 8 <= bytes.len() {
        let size32 =
            u32::from_be_bytes([bytes[pos], bytes[pos + 1], bytes[pos + 2], bytes[pos + 3]]);
        let kind = &bytes[pos + 4..pos + 8];
        let (box_size, header_len) = if size32 == 1 {
            ensure!(
                pos + 16 <= bytes.len(),
                "Truncated MP4 extended box header."
            );
            let size64 = u64::from_be_bytes([
                bytes[pos + 8],
                bytes[pos + 9],
                bytes[pos + 10],
                bytes[pos + 11],
                bytes[pos + 12],
                bytes[pos + 13],
                bytes[pos + 14],
                bytes[pos + 15],
            ]);
            ensure!(
                size64 >= 16 && size64 <= (bytes.len() - pos) as u64,
                "Invalid MP4 box size."
            );
            (size64 as usize, 16usize)
        } else if size32 == 0 {
            (bytes.len() - pos, 8usize)
        } else {
            ensure!(
                (size32 as usize) >= 8 && pos + (size32 as usize) <= bytes.len(),
                "Corrupt or truncated MP4 container."
            );
            (size32 as usize, 8usize)
        };

        let body = &bytes[pos + header_len..pos + box_size];
        if kind == b"ftyp" {
            ensure!(body.len() >= 8, "Invalid MP4 file-type box.");
            let major = &body[0..4];
            let valid_brand = |b: &[u8]| {
                matches!(
                    b,
                    b"isom"
                        | b"iso2"
                        | b"iso5"
                        | b"iso6"
                        | b"mp41"
                        | b"mp42"
                        | b"avc1"
                        | b"M4V "
                        | b"qt  "
                )
            };
            let mut brand_ok = valid_brand(major);
            if !brand_ok && body.len() >= 12 {
                for chunk in body[8..].chunks_exact(4) {
                    if valid_brand(chunk) {
                        brand_ok = true;
                        break;
                    }
                }
            }
            ensure!(brand_ok, "Choose an MP4 video file (.mp4).");
            has_ftyp = true;
        } else if kind == b"moov" {
            has_moov = true;
            if contains_h264_codec(body) {
                has_avc = true;
            }
        }
        pos += box_size;
    }

    if !has_ftyp || !has_moov {
        bail!("This file is not a valid MP4 video (missing ftyp or moov atoms).");
    }
    if !has_avc {
        bail!("Choose an H.264 (AVC) MP4 video loop. Other codecs are not supported.");
    }
    Ok(())
}

/// Recursively scan ISO-BMFF container boxes inside `moov` for an `avc1` or `avc3` sample entry inside `stsd`.
fn contains_h264_codec(mut data: &[u8]) -> bool {
    while data.len() >= 8 {
        let size32 = u32::from_be_bytes([data[0], data[1], data[2], data[3]]) as usize;
        let kind = &data[4..8];
        let (box_size, header_len) = if size32 == 1 && data.len() >= 16 {
            let s64 = u64::from_be_bytes([
                data[8], data[9], data[10], data[11], data[12], data[13], data[14], data[15],
            ]) as usize;
            if s64 < 16 || s64 > data.len() {
                return false;
            }
            (s64, 16)
        } else if size32 == 0 {
            (data.len(), 8)
        } else if size32 >= 8 && size32 <= data.len() {
            (size32, 8)
        } else {
            return false;
        };

        let body = &data[header_len..box_size];
        if kind == b"stsd" {
            // FullBox: 4 bytes version/flags + 4 bytes entry_count, followed by sample entry boxes.
            if body.len() >= 16 {
                let mut entries = &body[8..];
                while entries.len() >= 8 {
                    let esize = u32::from_be_bytes([entries[0], entries[1], entries[2], entries[3]])
                        as usize;
                    let ekind = &entries[4..8];
                    if esize < 8 || esize > entries.len() {
                        break;
                    }
                    if ekind == b"avc1" || ekind == b"avc3" {
                        return true;
                    }
                    entries = &entries[esize..];
                }
            }
        } else if matches!(kind, b"trak" | b"mdia" | b"minf" | b"stbl") && contains_h264_codec(body)
        {
            return true;
        }
        data = &data[box_size..];
    }
    false
}

/// Validate and copy a local MP4 clip into app-managed storage, returning its new `asset_id` and byte length.
pub fn import_clip(app_data: &Path, owner_id: &str, source: &Path) -> Result<(String, u64)> {
    let meta = fs::metadata(source).context("Could not open the selected video file.")?;
    ensure!(meta.is_file(), "Choose a regular MP4 file.");
    ensure!(
        meta.len() > 0 && meta.len() <= MAX_MOTION_CLIP_BYTES,
        "Choose an H.264 MP4 clip up to 12 MiB."
    );
    let bytes = fs::read(source).context("Could not read the selected video file.")?;
    validate_h264_mp4(&bytes)?;

    let dir = owner_dir(app_data, owner_id)?;
    fs::create_dir_all(&dir)?;
    let asset_id = format!("clip_{}", uuid::Uuid::new_v4().simple());
    let dest = dir.join(format!("{asset_id}.mp4"));
    let tmp = dir.join(format!(".{asset_id}.tmp"));
    fs::write(&tmp, &bytes)?;
    fs::rename(&tmp, &dest)?;
    Ok((asset_id, bytes.len() as u64))
}

/// Read a stored clip's bytes for a bot (checking `<bot_id>` first, then `_draft` for unsaved previews).
pub fn read_clip(app_data: &Path, owner_id: &str, asset_id: &str) -> Result<Vec<u8>> {
    let primary = clip_path(app_data, owner_id, asset_id)?;
    let path = if primary.is_file() {
        primary
    } else if owner_id != DRAFT_OWNER {
        let draft = clip_path(app_data, DRAFT_OWNER, asset_id)?;
        ensure!(draft.is_file(), "Motion clip not found.");
        draft
    } else {
        bail!("Motion clip not found.");
    };
    let meta = fs::metadata(&path)?;
    ensure!(
        meta.is_file() && meta.len() <= MAX_MOTION_CLIP_BYTES,
        "Motion clip exceeds size limit."
    );
    fs::read(&path).context("Could not read motion clip.")
}

/// Delete staged clips that were cancelled before saving.
pub fn discard_clips(app_data: &Path, owner_id: &str, asset_ids: &[String]) -> Result<()> {
    for asset_id in asset_ids {
        if !is_valid_asset_id(asset_id) {
            continue;
        }
        if let Ok(path) = clip_path(app_data, owner_id, asset_id) {
            let _ = fs::remove_file(path);
        }
        if owner_id != DRAFT_OWNER {
            if let Ok(draft) = clip_path(app_data, DRAFT_OWNER, asset_id) {
                let _ = fs::remove_file(draft);
            }
        }
    }
    Ok(())
}

/// Materialize all media before committing profile metadata. Drafts and old
/// assets survive a failed transaction so the editor can retry or cancel.
pub fn prepare_bot_clips(app_data: &Path, bot_id: &str, kept: &[String]) -> Result<()> {
    ensure!(bot_id != DRAFT_OWNER, "Invalid bot identifier");
    let dir = owner_dir(app_data, bot_id)?;
    if !kept.is_empty() {
        fs::create_dir_all(&dir)?;
    }
    for asset_id in kept {
        let target = clip_path(app_data, bot_id, asset_id)?;
        if !target.is_file() {
            let draft = clip_path(app_data, DRAFT_OWNER, asset_id)?;
            // Both paths are in the same app-managed directory tree. Linking
            // installs complete immutable bytes atomically, without duplicating them.
            fs::hard_link(&draft, &target).context("Could not save clip. Import the MP4 again.")?;
        }
    }
    Ok(())
}

/// Called after commit while the store lock still serializes profile edits.
pub fn prune_bot_clips(app_data: &Path, bot_id: &str, asset_ids: &[String]) -> Result<()> {
    let dir = owner_dir(app_data, bot_id)?;
    let kept: HashSet<&str> = asset_ids.iter().map(String::as_str).collect();
    if dir.is_dir() {
        for entry in fs::read_dir(&dir)? {
            let entry = entry?;
            let path = entry.path();
            if let Some(stem) = path.file_stem().and_then(|s| s.to_str()) {
                if !kept.contains(stem) {
                    let _ = fs::remove_file(&path);
                }
            }
        }
        if kept.is_empty() {
            let _ = fs::remove_dir(&dir);
        }
    }
    Ok(())
}

/// Remove all motion clips owned by a deleted bot without touching any other bot's directory.
pub fn delete_bot_clips(app_data: &Path, bot_id: &str) -> Result<()> {
    if bot_id == DRAFT_OWNER || !is_valid_owner_id(bot_id) {
        return Ok(());
    }
    let dir = owner_dir(app_data, bot_id)?;
    if dir.is_dir() {
        let _ = fs::remove_dir_all(&dir);
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use tempfile::tempdir;

    fn box_bytes(kind: &[u8; 4], body: &[u8]) -> Vec<u8> {
        let mut out = Vec::with_capacity(8 + body.len());
        out.extend_from_slice(&((8 + body.len()) as u32).to_be_bytes());
        out.extend_from_slice(kind);
        out.extend_from_slice(body);
        out
    }

    fn minimal_h264_mp4() -> Vec<u8> {
        let ftyp = box_bytes(b"ftyp", b"isom\0\0\x02\0isomavc1");
        let avc1 = box_bytes(b"avc1", &[0u8; 16]);
        let mut stsd_body = vec![0u8; 4]; // version + flags
        stsd_body.extend_from_slice(&1u32.to_be_bytes()); // entry count
        stsd_body.extend_from_slice(&avc1);
        let stsd = box_bytes(b"stsd", &stsd_body);
        let stbl = box_bytes(b"stbl", &stsd);
        let minf = box_bytes(b"minf", &stbl);
        let mdia = box_bytes(b"mdia", &minf);
        let trak = box_bytes(b"trak", &mdia);
        let moov = box_bytes(b"moov", &trak);
        [ftyp, moov].concat()
    }

    #[test]
    fn validates_h264_mp4_and_rejects_broken_or_non_h264_files() {
        assert!(validate_h264_mp4(&minimal_h264_mp4()).is_ok());
        assert!(validate_h264_mp4(b"not an mp4 file at all").is_err());
        let no_avc = [
            box_bytes(b"ftyp", b"isom\0\0\x02\0isom"),
            box_bytes(b"moov", &box_bytes(b"trak", &[])),
        ]
        .concat();
        assert!(validate_h264_mp4(&no_avc).is_err());
    }

    #[test]
    fn isolates_bot_clips_across_import_cancel_sync_and_delete() {
        let dir = tempdir().unwrap();
        let src = dir.path().join("typing.mp4");
        fs::write(&src, minimal_h264_mp4()).unwrap();

        let (clip_a, _) = import_clip(dir.path(), "bot_a", &src).unwrap();
        let (clip_b, _) = import_clip(dir.path(), "bot_b", &src).unwrap();
        let (staged_cancel, _) = import_clip(dir.path(), "bot_a", &src).unwrap();

        // Cancelling discards only the staged clip, keeping clip_a intact.
        discard_clips(dir.path(), "bot_a", std::slice::from_ref(&staged_cancel)).unwrap();
        assert!(read_clip(dir.path(), "bot_a", &staged_cancel).is_err());
        assert!(read_clip(dir.path(), "bot_a", &clip_a).is_ok());

        // Deleting bot_a never affects bot_b.
        delete_bot_clips(dir.path(), "bot_a").unwrap();
        assert!(read_clip(dir.path(), "bot_a", &clip_a).is_err());
        assert!(read_clip(dir.path(), "bot_b", &clip_b).is_ok());
    }

    #[test]
    fn two_saved_profiles_keep_their_own_clips_after_rename_and_reopen() -> Result<()> {
        use crate::store::{BotProfile, Store};
        use serde_json::json;
        let dir = tempdir()?;
        let root = dir.path();
        let db = root.join("test.db");
        let store = Store::open(&db)?;
        let mut expected = Vec::new();
        for (name, shape) in [("Writer", "cloud"), ("Reader", "star")] {
            let bytes = [minimal_h264_mp4(), box_bytes(b"free", name.as_bytes())].concat();
            let source = root.join(format!("{name}.mp4"));
            fs::write(&source, &bytes)?;
            let (asset, _) = import_clip(root, DRAFT_OWNER, &source)?;
            let profile: BotProfile = serde_json::from_value(json!({"name":name,"shape":shape,
                "color":"Blue","motion":{"enabled":true,"clips":{"typing":asset}}}))?;
            let id = store.save_bot_if_current(None, root, &profile, "", None, Some(root))?;
            discard_clips(root, DRAFT_OWNER, std::slice::from_ref(&asset))?;
            expected.push((id, asset, bytes));
        }
        let writer = &expected[0].0;
        let current: BotProfile = serde_json::from_value(
            store
                .bots(root)?
                .into_iter()
                .find(|b| b["id"] == *writer)
                .unwrap()["profile"]
                .clone(),
        )?;
        let mut renamed = current.clone();
        renamed.name = "Scribe".into();
        store.save_bot_if_current(Some(writer), root, &renamed, "", Some(&current), Some(root))?;
        let mut missing = renamed.clone();
        missing
            .motion
            .clips
            .insert("typing".into(), "clip_missing".into());
        assert!(store
            .save_bot_if_current(Some(writer), root, &missing, "", Some(&renamed), Some(root))
            .is_err());
        drop(store);
        let reopened = Store::open(&db)?;
        let roster = reopened.bots(root)?;
        for (id, asset, bytes) in expected {
            let saved = roster.iter().find(|b| b["id"] == id).unwrap();
            assert_eq!(saved["profile"]["motion"]["clips"]["typing"], asset);
            assert_eq!(read_clip(root, &id, &asset)?, bytes);
        }
        assert!(roster.iter().any(|b| b["profile"]["name"] == "Scribe"));
        Ok(())
    }

    #[test]
    fn promotes_draft_clips_on_save_and_prunes_orphans() {
        let dir = tempdir().unwrap();
        let src = dir.path().join("typing.mp4");
        fs::write(&src, minimal_h264_mp4()).unwrap();

        let (draft_clip, _) = import_clip(dir.path(), DRAFT_OWNER, &src).unwrap();
        let (old_clip, _) = import_clip(dir.path(), "bot_new", &src).unwrap();
        prepare_bot_clips(dir.path(), "bot_new", std::slice::from_ref(&draft_clip)).unwrap();
        prune_bot_clips(dir.path(), "bot_new", std::slice::from_ref(&draft_clip)).unwrap();
        discard_clips(dir.path(), DRAFT_OWNER, std::slice::from_ref(&draft_clip)).unwrap();

        assert!(read_clip(dir.path(), "bot_new", &draft_clip).is_ok());
        assert!(read_clip(dir.path(), "bot_new", &old_clip).is_err());
    }
}
