use std::env;
use std::fs::OpenOptions;
use std::process::{Command, Stdio};

fn main() {
    let home = env::var("HOME").expect("HOME environment variable not set");
    let ram_cache = env::var("H_RAM_CACHE").unwrap_or_else(|_| "/tex/h-ram-cache".to_string());

    let user_data_dir = format!("--user-data-dir={home}/.config/BraveSoftware/Brave-Browser");
    let disk_cache_dir = format!("--disk-cache-dir={ram_cache}");
    let extensions = format!(
        "--load-extension={home}/.hwm/extensions/cloaq,{home}/.hwm/modules/bypass-paywalls-chrome-clean-master"
    );

    let enable_features = [
        "AdblockDATCache",
        "BackgroundResourceFetch",
        "BraveShredFeature",
        "ChildProcessSecurityPolicyRust:policy/rust-only",
        "DefaultANGLEVulkan",
        "DiskCacheBackendExperiment:backend/sql",
        "DsePreload2",
        "EnableDynamicRouteFetching",
        "ExtensionsManifestV2",
        "FileSystemAccessAPI",
        "ParallelDownloading",
        "PdfBrotliDecode",
        "Prerender2",
        "RustyJpegFeature",
        "SearchNavigationPrefetch",
        "SkiaGraphite",
        "StrictOriginIsolation",
        "StripImageMetadataV1",
        "V8VmFuture",
        "Vulkan",
    ]
    .join(",");

    let disable_features = ["WaylandSessionManagement"].join(",");

    let log_path = format!("{home}/null/h-navigator.output");
    let log_file = OpenOptions::new()
        .create(true)
        .write(true)
        .truncate(true)
        .open(&log_path)
        .expect("Failed to open log file");

    let log_err = log_file.try_clone().expect("Failed to clone log file handle");

    Command::new("h-navigator")
        .args([
            "--gtk-version=4",
            &user_data_dir,
            &disk_cache_dir,
            "--proxy-server=192.168.1.69:800",
            &extensions,
            "--silent-debugger-extension-api",
            "--enable-gpu-rasterization",
            "--enable-quic",
            "--enable-zero-copy",
            "--ignore-gpu-blocklist",
            "--javascript-harmony",
            &format!("--enable-features={enable_features}"),
            &format!("--disable-features={disable_features}"),
        ])
        // Forward any extra arguments (e.g., URLs passed to h_navigator_exec)
        .args(env::args().skip(1))
        .stdin(Stdio::null())
        .stdout(Stdio::from(log_file))
        .stderr(Stdio::from(log_err))
        .spawn()
        .expect("Failed to launch h-navigator");
}
