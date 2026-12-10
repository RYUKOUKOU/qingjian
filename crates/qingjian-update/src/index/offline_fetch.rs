//! Windows 离线更新边界：更新索引的网络实现不参与编译。
use super::Index;
use crate::UpdateError;

pub(crate) fn fetch_index(_current_version: &str) -> Result<Index, UpdateError> {
    Err(UpdateError::Runtime(std::io::Error::other("Update checks are unavailable in the offline edition")))
}

#[test]
fn offline_update_is_unavailable() {
    assert!(matches!(fetch_index("0.4.0"), Err(UpdateError::Runtime(_))));
}
