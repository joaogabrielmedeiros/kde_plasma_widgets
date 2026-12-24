# Changelog

All notable changes to **Modern SysMonitor** are documented in this file.

## [2.0.0] - 2026-12-24

### Added
- **Multi-Vendor GPU Support (NVIDIA, AMD, and Intel)**:
  - **NVIDIA**: Multi-GPU detection via `/usr/bin/nvidia-smi` with strict timeout and sanitized environment.
  - **AMD (`amdgpu` / `radeon`)**: Native read-only `/sys/class/drm` support for GPU utilization (`gpu_busy_percent`), dedicated VRAM + APU GTT fallback, `hwmon` temperature (`edge`/`junction`), and PCI model name lookup via local `pci.ids`.
  - **Intel (`i915` / `xe`)**: Native read-only `/sys/class/drm` support using hardware RC6 / `gtidle` residency delta calculation (no root or `intel_gpu_top` required), frequency scaling fallback, Intel Arc discrete VRAM/LMEM support, on-die temperature fallback for integrated GPUs, and `Shared RAM (iGPU)` indicator when unified memory is used.
  - Hybrid multi-GPU selection by vendor (`Auto`, `NVIDIA`, `AMD`, `Intel`) and GPU index.
- **Native KDE Plasma 6 Configuration Dialog**:
  - Working header Settings button triggering `Plasmoid.internalAction("configure")`.
  - **General tab**: Update interval (1–60s), temperature unit (°C / °F), toggle individual cards (Network, CPU, RAM, GPU, VRAM), GPU vendor selector, GPU index, and network interface filter.
  - **Appearance tab**: Custom widget title, accent color presets + native `ColorDialog` picker, glassmorphic background opacity slider, and border corner radius.
- **Compact Representation**: Clean panel icon when dragged onto a Plasma panel.
- **Multi-Driver CPU Temperature**: Priority detection across `coretemp`, `k10temp`, `zenpower`, `cpu_thermal`, `x86_pkg_temp`, and `acpitz`.

### Security
- **Eliminated `/tmp/sysmonitor_state.json`**: Completely removed temporary file writes (eliminating symlink attacks CWE-59/CWE-377, JSON poisoning, and multi-instance race conditions). All CPU, Network, and Intel RC6 deltas are now computed strictly in memory using `time.monotonic()`.
- **Hardened Command Execution (CWE-78 / CWE-426)**: Strict `file://` URL validation, POSIX single-quote escaping, `--` end-of-options separator, and isolated `/usr/bin/python3 -I` execution blocking `PYTHONPATH` and working-directory module hijacking. Zero user configuration values are interpolated into shell commands.
- **Local DoS & Hang Protection**: Added `1.5s` timeout on `nvidia-smi`, clean subprocess environment (`LC_ALL=C`, `PATH=/usr/bin:/bin`), QML concurrency lock (`isFetching`), and an `8s` watchdog timer.

### Fixed
- Fixed off-by-one array bounds check in `/proc/net/dev` (`len(stats) >= 9`).
- Clamped negative network deltas on interface reset/counter wrap and guarded against `NaN`/`Infinity`.
- Removed duplicate fetch trigger at widget startup.

## [1.1.0] - 2026-06-17

- Initial glassmorphic Cyberpunk Plasma 6 widget with Network, CPU, RAM, NVIDIA GPU, and VRAM cards.
