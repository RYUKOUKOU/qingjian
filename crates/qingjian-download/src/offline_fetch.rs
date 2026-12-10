//! Windows 离线下载边界：不创建 HTTP 客户端、线程或工作目录。
use std::path::Path;
use crate::shared::Shared;
use crate::{DownloadError, Target};

pub(crate) fn run(_target: &Target, _downloads: &Path, _shared: &Shared) -> Result<(), DownloadError> {
    Err(DownloadError::CantStart("Downloads are unavailable in the offline edition".to_owned()))
}

pub fn fetch_small<T>(_urls: Vec<String>, _parse: impl Fn(&[u8]) -> Result<T, DownloadError>) -> Result<T, DownloadError> {
    Err(DownloadError::CantStart("Downloads are unavailable in the offline edition".to_owned()))
}

#[test]
fn offline_download_does_not_connect() {
    let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    listener.set_nonblocking(true).unwrap();
    let url = format!("http://{}/index.json", listener.local_addr().unwrap());
    let result: Result<(), DownloadError> = fetch_small(vec![url], |_| panic!("must not parse a remote response"));
    assert!(matches!(result, Err(DownloadError::CantStart(_))));
    assert_eq!(listener.accept().unwrap_err().kind(), std::io::ErrorKind::WouldBlock);
}
