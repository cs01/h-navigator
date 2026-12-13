![H Navigator logo](https://www.qanonsec.com/images/i.php?/upload/2026/09/12/20260912235948-b39150bf-2s.png)

### H Navigator

H Navigator is a highly-modified, privacy-hardened service runtime and web browser for GNU Operating System / H-Linux, built on Brave Origin (nightly).

---

#### Unique Features

*   **H-Profile Interpreter (w/ legacy-fallback):** A native interpreter for profile administration, backups and restoration.
*   **Blockchain Entropy (w/ fallback-mode):** Anonymous, local key generation maximizing runtime unpredictability and cryptographic security.
*   **Smart UI bootstrap (w/ fallback-mde):** Adaptive UI detection schema.
*   **Dual-Pulse:** A zero-CPU C-based heartbeat monitor with graceful termination features, recompiled using Safe-C for improved memory efficiency.
*   **Re-engineered Rust Execution Pipeline:** Entirely rewritten execution infrastructure, implemented in Rust for improved execution efficiency and responsiveness.
*   **Bundled Terminal Console:** Native Rust-built terminal console, compiled at build time, providing access to the H-Navigator runtime service and SEXTANT.
*   **H Navigator DOS (H-DOS):** Integrated DOS-like execution environment with a bundled H-EDIT text editor.
*   **SEXTANT Integration:** Rewritten resource monitoring system with whole-process-tree capture for comprehensive runtime visibility.
*   **Image Metadata Protection:** StripImageMetadataV1 feature, enabled by default, for automatic image metadata stripping.
*   **Tamper-proof Builds:** Air-gapped, dual-SHA-512 .dsigned caching mechanism guaranteeing integrity of packages before execution during build.
*   **Tamper-proof Operations:** Air-gapped operational mechanism.
*   **Singleton Jailbreak:** Automated stale-lock removal.
*   **Hardened Flags:** Pre-configured for GNU Operating System / H-Linux proxy server usage and user-data standards.
*   **Unique Identity:** Dynamic window enforcement through the H Navigator Window Manager, rewritten in C++ and compiled using Safe-C.
*   **Tightened Integration:** Extensions and Modules compiled at build time (Cloaq+BPC).
*   **Runtime Integration:** Zenit compositor rule integration for correct opacity, shadow and background-blur handling of Brave override-redirect preview windows.

---

#### Structure

*   `INSTALL.hash`: The automated deployment and patching script source.
*   `INSTALL.hash.x.c`: The automated deployment and patching script binary source.
*   `PKGBUILD`: The configuration for building the `h-navigator` package on H-Linux.
*   `patch/`: Contains a patched launcher for syntax correction and improved system-level integration.
*   `components/`: Contains the SEXTANT monitor tool.
*   `components/src/`: Contains additional components to compile.
*   `components/bin/`: Contains necessary binary files.
*   `assets/`: Contains additional graphic components.

---

#### Dependencies

Ensure the following are installed and available on GNU Operating System / H-Linux for core functionality:

*   `GNU Operating System / H-Linux`
*   `Hash`
*   `Human Command Layer`
*   `H-Linux Environment Library`
*   `nullfsvfs-dkms`
*   `ccache`
*   `GCC + Clang`
*   `Safe-C`
*   `Rust`
*   `sh2c` (optional)
*   `adwaita-amoled-main` (optional)

---

#### Prerequisites

Also, ensure the following are installed on GNU Operating System / H-Linux for intended functionality:

*   **Logic & UI:** `xdotool`, `zenity`, `openssl`, `coreutils` 
*   **Branding:** `viu`, `figlet`
*   **Monitoring:** `procps-ng`
*   **Terminal consoles:** `cherry-terminal+` and `xterm`

---

#### Build and Installation

To build and install H Navigator and its associated components on H-Linux:

1. Open **Cherry Terminal+** and navigate to the project directory.

2. Execute the installer:
   `> $here/INSTALL`

3. Grab a coffee... ☕

---

#### Contributors

Chris McGimpsey-Jones <chrisjones.unixmen@gmail.com>

(Safe-C components and integration) Chad Smith <chadsmith.software@gmail.com>

(cloaq) www1z4rd <https://www.github.com/www1z4rd>

(bpc) magnolia1234 <https://www.gitflic.ru/user/magnolia1234>

---

#### License

H Navigator and its associated scripts are distributed under the **Mozilla Public License 2.0 (MPL 2.0)**. 

Copyright (c) 2026 Harmonious Platform Systems
