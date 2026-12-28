# Modern SysMonitor

[![Version](https://img.shields.io/badge/version-3.0.0-00f0ff?style=flat-square)](https://github.com/joaogabrielmedeiros/kde_plasma_widgets/releases/tag/v3.0.0)
[![KDE Plasma](https://img.shields.io/badge/KDE%20Plasma-6.0%2B-1d99f3?style=flat-square)](https://kde.org/plasma-desktop/)
[![GPUs](https://img.shields.io/badge/GPU-NVIDIA%20%7C%20AMD%20%7C%20Intel-00ff9d?style=flat-square)](#gpu-compatibility-matrix)
[![License](https://img.shields.io/badge/license-GPL--2.0--or--later-blue?style=flat-square)](LICENSE)

A sleek, theme-aware glassmorphic system monitor widget (plasmoid) for **KDE Plasma 6** featuring real-time Network, CPU, RAM/Swap, GPU, VRAM, Disk I/O, and Battery telemetry with responsive layouts and inline panel metrics.

![Modern SysMonitor Preview](monitor.png)

> **Release v3.0.0:** Major architectural and visual upgrade introducing **responsive layouts (Vertical, 2-Column Grid, Horizontal HUD)**, **inline Plasma panel metrics**, **Disk & I/O + Battery + Swap + Per-Core CPU equalizer**, **true-scale thermal bars**, **4 themes + Plasma accent sync**, **visual alerts**, **auto-discovered settings**, and full **`i18n` (EN / PT-BR)**. Previous releases remain preserved at tags [`v2.0.0`](https://github.com/joaogabrielmedeiros/kde_plasma_widgets/tree/v2.0.0) and [`v1.1.0`](https://github.com/joaogabrielmedeiros/kde_plasma_widgets/tree/v1.1.0).

---

## What's New in v3.0.0

- **Responsive Multi-Layout & Card Reordering**: Automatically adapts between Vertical, 2-Column Grid, and Horizontal HUD Bar layouts based on widget size (or lock any mode), and reorder cards freely in **Settings -> Layout & Cards**.
- **Live Inline Panel Metrics**: Dragging the widget onto a Plasma panel shows live `CPU / RAM / GPU / Download` telemetry inline with a detailed hover tooltip.
- **Disk & I/O + Battery + Swap + Per-Core CPU**:
  - **Disk**: Partition space, live Read/Write I/O wave, and NVMe/SATA temperature.
  - **Battery**: Laptop charge, wattage, and time remaining (automatically hidden on desktops and ignores peripheral device batteries).
  - **CPU**: Average clock speed (`GHz`) and clickable per-core equalizer.
  - **RAM**: Compact Swap / ZRAM bar inside the RAM card.
  - **GPU**: Power draw (`W`) and fan speed (`%` / `RPM`) when exposed by the hardware.
- **True-Scale Thermal Gradient & Visual Alerts**: Temperature bars now map accurately across the full 0–100°C scale, with pulsing thermal/low-battery alerts.
- **Themes, Plasma Accent & Meter Styles**: Choose between **Cyberpunk Glass**, **OLED Pure Black**, **Minimal Flat**, and **Light Frosted Glass**, follow Plasma's system accent color, and switch between **Segmented LED Bars** and **Smooth Wave History Charts**.
- **Auto-Discovery & `i18n`**: Settings automatically detect local network interfaces, GPUs, and mounted disk partitions; full `i18n` support with English and Brazilian Portuguese (`pt_BR`).

See [CHANGELOG.md](CHANGELOG.md) for the complete version history.

---

## GPU Compatibility Matrix

| Vendor | Kernel / Driver | Utilization | Temperature | VRAM | Power & Fan | Extra Tools Required |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **NVIDIA** | Proprietary / Open Kernel | `nvidia-smi` | `nvidia-smi` | Dedicated VRAM | `nvidia-smi` (if supported) | `nvidia-smi` |
| **AMD** | `amdgpu`, `radeon` | `gpu_busy_percent` | `hwmon` (`edge`/`junction`) | Dedicated VRAM / APU GTT | `hwmon` (`power1_*`, `pwm1`/`fan1`) | None (kernel sysfs) |
| **Intel (Arc dGPU)** | `i915`, `xe` | RC6 / `gtidle` delta + freq fallback | Card `hwmon` | Dedicated VRAM / LMEM | `hwmon` (if exposed) | None (kernel sysfs) |
| **Intel (UHD / Iris Xe iGPU)** | `i915`, `xe` | RC6 / `gtidle` delta + freq fallback | Card `hwmon` or CPU die | Shared RAM indicator | `hwmon` (if exposed) | None (kernel sysfs) |

---

## Requirements

- **KDE Plasma**: Version **6.0** or higher.
- **Python 3**: Standard library only (no `pip` packages required).
- **Optional (NVIDIA only)**: `nvidia-smi` (included with NVIDIA drivers).
- **Optional (AMD/Intel model names)**: `hwdata` / `pci.ids` (pre-installed on most Linux distributions).

---

## Installation

### Option 1: Install `.plasmoid` Package
Download `org.kde.plasma.sysmonitor.modern-3.0.0.plasmoid` from the Releases page and run:

```bash
kpackagetool6 --type Plasma/Applet --install org.kde.plasma.sysmonitor.modern-3.0.0.plasmoid
```

*Upgrading from v2.0.0 or v1.1:*
```bash
kpackagetool6 --type Plasma/Applet --upgrade org.kde.plasma.sysmonitor.modern-3.0.0.plasmoid
```

### Option 2: Install from Source
```bash
git clone https://github.com/joaogabrielmedeiros/kde_plasma_widgets.git
cd kde_plasma_widgets
python3 scripts/compile-mo.py
kpackagetool6 --type Plasma/Applet --install .
```

*Upgrading an existing installation from source:*
```bash
git pull
python3 scripts/compile-mo.py
kpackagetool6 --type Plasma/Applet --upgrade .
```

### Option 3: Developer Symlink
```bash
python3 scripts/compile-mo.py
ln -s "$PWD" ~/.local/share/plasma/plasmoids/org.kde.plasma.sysmonitor.modern
```

---

## Configuration

Click the **Configure** gear button in the top-right corner of the widget (or right-click -> *Configure Modern SysMonitor...*):

- **General**: Update interval (`1s`–`60s`), `°C`/`°F`, `Bytes/s` vs `Bits/s`, Panel compact mode, Swap & Per-Core CPU toggles, auto-discovered GPU / Network Interface / Disk Mount selectors, and thermal alert thresholds.
- **Appearance**: Custom title, uptime subtitle, Theme presets (`Cyberpunk Glass`, `OLED Pure Black`, `Minimal Flat`, `Light Frosted Glass`), Follow Plasma accent color, custom color picker, meter style (`Segmented` / `Wave`), background opacity, and corner radius.
- **Layout & Cards**: Layout mode (`Auto`, `Vertical`, `Grid 2 Columns`, `Horizontal HUD`), per-card visibility toggles, and card display ordering.

---

## Security & Privacy Architecture

- **Zero Temporary Files**: Completely stateless collector — never creates or writes files in `/tmp` or anywhere on disk. All CPU, Network, Disk I/O, and Intel RC6 deltas are computed strictly in memory using `time.monotonic()`.
- **Isolated Python Execution**: Invokes `/usr/bin/python3 -I -- <posix-quoted-path>` (and static `--no-pci-lookup` once GPU names are cached) so `PYTHONPATH`, user site-packages, and working-directory modules cannot hijack execution.
- **No Shell Interpolation of User Settings**: User configuration values are never passed to shell commands; all filtering happens inside QML.
- **Subprocess Guardrails**: `nvidia-smi` runs with a strict `1.5s` timeout, `stdin=DEVNULL`, and a sanitized environment (`LC_ALL=C`, `PATH=/usr/bin:/bin`), paired with a QML concurrency lock and `8s` watchdog timer.
- **100% Local & Private**: No telemetry, no analytics, and no external network requests.

---

## Testing & Packaging

```bash
# Run unit tests
python3 -m unittest discover -s tests -v

# Compile translations, run tests, and build .plasmoid package
bash scripts/build-plasmoid.sh
```

---

## License

Licensed under **GPL-2.0-or-later**. See [LICENSE](LICENSE) for full details.
