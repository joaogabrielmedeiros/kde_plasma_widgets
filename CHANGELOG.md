# Changelog

All notable changes to **Modern SysMonitor** are documented in this file.

## [3.0.0] - 2026-12-28

### Added
- **Responsive Multi-Layout Engine**: Automatically adapts between **Vertical (1 Column)**, **Grid (2 Columns)**, and **Horizontal (HUD Bar)** based on widget dimensions, or lets users force any layout mode in **Settings -> Layout & Cards**.
- **Card Reordering & Management**: New **Layout & Cards** settings tab with visibility toggles, Move Up / Move Down reordering, and one-click reset.
- **Inline Panel Telemetry (`compactRepresentation`)**: When placed in a Plasma panel, displays live compact readouts (`CPU & RAM`, `CPU, RAM & Download`, `CPU & GPU`, or `Icon only`) with a rich multi-line hover tooltip.
- **New Hardware Telemetry Cards & Metrics**:
  - **Disk & I/O Card**: Mounted filesystem usage (with bind-mount deduplication), live Read/Write block I/O speeds + wave chart, and NVMe/SATA `hwmon` temperature.
  - **Battery Card**: Automatic laptop battery detection (skipping peripheral device batteries such as wireless mice), charging state, power draw (`W`), and estimated time remaining; automatically hidden on desktops.
  - **CPU Enhancements**: Live average frequency (`GHz`) in card header and interactive **Per-Core Equalizer** (toggleable via settings or by clicking the CPU card).
  - **RAM Swap / ZRAM**: Compact Swap/ZRAM usage bar and header badge inside the RAM card.
  - **GPU Power & Fan**: Displays GPU wattage (`W`) and fan speed (`%` or `RPM`) when reported by NVIDIA, AMD, or Intel drivers.
  - **Network Units & Peak**: Switch between `Bytes/s` (`KB/s`, `MB/s`) and `Bits/s` (`Kbps`, `Mbps`), with rolling window download peak readout.
- **Themes, Plasma Accent & Meter Styles**:
  - 4 theme presets: **Cyberpunk Glass (Dark)**, **OLED Pure Black**, **Minimal Flat**, and **Light Frosted Glass**.
  - Option to **follow Plasma's system accent color** (`Kirigami.Theme.highlightColor`).
  - Choice of **Segmented LED Bars** or **Smooth Wave History Charts** for CPU, RAM, GPU, and VRAM.
- **Visual Alerts**: Configurable thermal alert thresholds for CPU/GPU and low-battery warnings with pulsing alert borders and dynamic segment coloring.
- **Interactive Header Controls**: Pause/Resume live updates, one-click launch of **KDE Plasma System Monitor**, optional system uptime subtitle, and Settings trigger.
- **Auto-Discovery in Settings**: Automatically detects local network interfaces, GPUs, and mounted disk partitions to populate dropdowns in **Settings -> General**.
- **Full Internationalization (`i18n`)**: Unified English source strings across widget & settings with compiled **Brazilian Portuguese (`pt_BR`)** translation catalog (`translate/pt_BR.po`).
- **Modular QML Components, Unit Tests & Build Script**: Extracted reusable components under `contents/ui/components/`, added `tests/test_data.py`, `scripts/compile-mo.py`, and `scripts/build-plasmoid.sh`.

### Improved
- **True-Scale Thermal Gradient (`ThermalBar.qml`)**: Fixed thermal bars so the full color spectrum maps accurately to temperature (cool accent around 40°C, amber around 70°C, crimson/magenta at 85°C+) instead of stretching the hot end into cool readings.
- **PCI Lookup Optimization**: Caches resolved AMD/Intel GPU names in QML and passes `--no-pci-lookup` on subsequent ticks, avoiding repeated scans of `pci.ids`.
- **CPU Thermal Label Priority**: Prioritizes `Package id 0`, `Tctl`, and `Tdie` labels on Intel (`coretemp`) and AMD (`k10temp`/`zenpower`) sensors.
- **Standardized Card Proportions & Scrollable Container**: Symmetric 26px network wave charts, consistent 20-segment bars, and `Flickable` overflow handling when resized compactly.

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
