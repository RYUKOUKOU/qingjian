//! Windows 只嵌入版本信息，图标使用系统默认应用图标。

fn main() {
    embed_version_info();
}

/// 版本资源要 `rc.exe`（MSVC）编，只在 Windows 宿主上做；失败只警告，别让编译挂掉。
#[cfg(windows)]
fn embed_version_info() {
    if let Err(error) = winresource::WindowsResource::new()
        .set("FileDescription", "Qingjian Chinese Input Method Settings")
        .set("ProductName", "Qingjian")
        .compile()
    {
        println!("cargo:warning=嵌入设置程序版本信息失败: {error}");
    }
}

#[cfg(not(windows))]
fn embed_version_info() {}
