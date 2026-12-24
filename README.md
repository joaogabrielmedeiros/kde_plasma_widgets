# Modern SysMonitor

[![Version](https://img.shields.io/badge/version-2.0.0-00f0ff?style=flat-square)](https://github.com/joaogabrielmedeiros/kde_plasma_widgets/releases/tag/v2.0.0)
[![KDE Plasma](https://img.shields.io/badge/KDE%20Plasma-6.0%2B-1d99f3?style=flat-square)](https://kde.org/plasma-desktop/)
[![GPUs](https://img.shields.io/badge/GPU-NVIDIA%20%7C%20AMD%20%7C%20Intel-00ff9d?style=flat-square)](#gpu-compatibility-matrix)
[![License](https://img.shields.io/badge/license-GPL--2.0--or--later-blue?style=flat-square)](LICENSE)

A sleek, glassmorphic system monitor widget (plasmoid) for **KDE Plasma 6** featuring real-time Network, CPU, RAM, GPU, and VRAM telemetry with a modern Cyberpunk design.

![Modern SysMonitor Preview](monitor.png)

> **Release v2.0.0:** This is a major update featuring full **NVIDIA, AMD & Intel GPU support**, a **native KDE Plasma 6 Settings dialog** (accessible via the header gear icon), and a **hardened stateless security architecture**. Looking for the original v1.1 release? It remains preserved at tag [`v1.1.0`](https://github.com/joaogabrielmedeiros/kde_plasma_widgets/tree/v1.1.0).

---

## What's New in v2.0.0

- **Multi-Vendor GPU Support**: Full telemetry for **NVIDIA**, **AMD (`amdgpu`/`radeon`)**, and **Intel (`i915`/`xe`)** GPUs, including hybrid laptops and Intel Arc discrete cards — with zero extra dependencies for AMD and Intel.
- **Working Configuration Button & Native Settings Dialog**: Click the gear icon in the widget header to customize update interval, °C/°F temperature units, visible cards, GPU vendor & index, network interface filter, custom title, accent color (presets or full color picker), background opacity, and corner radius.
- **Hardened Stateless Security**: Eliminated `/tmp/sysmonitor_state.json` completely (zero temporary files written to disk), added isolated Python execution (`/usr/bin/python3 -I`) with strict POSIX quoting, subprocess timeouts, and in-memory delta calculations using `time.monotonic()`.
- **Multi-Driver CPU Temperatures**: Priority sensor detection for Intel (`coretemp`), AMD (`k10temp`, `zenpower`), ARM (`cpu_thermal`), and ACPI (`acpitz`).
- **Panel Support**: Added `compactRepresentation` so the widget also works cleanly when placed in a Plasma panel.

See [CHANGELOG.md](CHANGELOG.md) for the complete version history.

---

## Features

- **Network Speed**: Live download/upload speed tracking in smooth Bezier wave area charts, with optional single-interface filtering (e.g., `enp5s0`, `wlp4s0`).
- **CPU**: Real-time utilization in a 20-segment bar alongside package temperature in a smooth thermal gradient bar.
- **RAM**: Memory utilization (used vs. total GB and percentage) shown in a 26-segment level bar.
- **GPU & VRAM**: Real-time utilization, temperature, model name, and dedicated VRAM consumption (automatically displaying `Shared RAM (iGPU)` on unified-memory integrated GPUs).
- **Glassmorphism Design**: Configurable semi-transparent dark glass container with subtle accent glow and native Breeze vector icons (`Kirigami.Icon`).

---

## GPU Compatibility Matrix

| Vendor | Kernel / Driver | Utilization | Temperature | VRAM | Extra Tools Required |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **NVIDIA** | Proprietary / Open Kernel | `nvidia-smi` | `nvidia-smi` | Dedicated VRAM | `nvidia-smi` |
| **AMD** | `amdgpu`, `radeon` | `gpu_busy_percent` | `hwmon` (`edge`/`junction`) | Dedicated VRAM / APU GTT | None (kernel sysfs) |
| **Intel (Arc dGPU)** | `i915`, `xe` | RC6 / `gtidle` delta + freq fallback | Card `hwmon` | Dedicated VRAM / LMEM | None (kernel sysfs) |
| **Intel (UHD / Iris Xe iGPU)** | `i915`, `xe` | RC6 / `gtidle` delta + freq fallback | Card `hwmon` or CPU die | Shared RAM indicator | None (kernel sysfs) |

---

## Requirements

- **KDE Plasma**: Version **6.0** or higher.
- **Python 3**: Standard library only (no `pip` packages required).
- **Optional (NVIDIA only)**: `nvidia-smi` (included with NVIDIA drivers).
- **Optional (AMD/Intel model names)**: `hwdata` / `pci.ids` (pre-installed on most Linux distributions).

---

## Installation

### Option 1: From KDE Store (Recommended)
1. Right-click on your Desktop -> **Add or Manage Widgets...**
2. Click **Get New...** -> **Download New Plasma Widgets**.
3. Search for **Modern SysMonitor** and click **Install**.

### Option 2: Install `.plasmoid` from GitHub Releases
Download `org.kde.plasma.sysmonitor.modern-2.0.0.plasmoid` from the [Releases](https://github.com/joaogabrielmedeiros/kde_plasma_widgets/releases) page and run:

```bash
kpackagetool6 --type Plasma/Applet --install org.kde.plasma.sysmonitor.modern-2.0.0.plasmoid
```

*Upgrading from v1.1?*
```bash
kpackagetool6 --type Plasma/Applet --upgrade org.kde.plasma.sysmonitor.modern-2.0.0.plasmoid
```

### Option 3: Install from Source
```bash
git clone https://github.com/joaogabrielmedeiros/kde_plasma_widgets.git
cd kde_plasma_widgets
kpackagetool6 --type Plasma/Applet --install .
```

*Upgrading an existing installation from source:*
```bash
git pull
kpackagetool6 --type Plasma/Applet --upgrade .
```

### Option 4: Developer Symlink
```bash
ln -s "$PWD" ~/.local/share/plasma/plasmoids/org.kde.plasma.sysmonitor.modern
```

Then right-click on your Desktop -> **Add or Manage Widgets...** -> search for **Modern SysMonitor**.

---

## Configuration

Click the **Configure** gear button in the top-right corner of the widget (or right-click -> *Configure Modern SysMonitor...*):

- **General**:
  - Update interval (`1s` – `60s`, default `2s`)
  - Temperature unit (`Celsius °C` / `Fahrenheit °F`)
  - Show/hide individual cards (Network, CPU, RAM, GPU, VRAM)
  - GPU Vendor filter (`Auto`, `NVIDIA`, `AMD`, `Intel`) and GPU Index (`0`–`7`)
  - Specific network interface filter (leave empty to aggregate all non-loopback interfaces)
- **Appearance**:
  - Custom widget title
  - Accent color presets (Cyber Cyan, Neon Magenta, Emerald Matrix, Amber Pulse, Electric Violet, Ice White) + full custom color picker
  - Glassmorphic background opacity (`0%` – `95%`)
  - Corner border radius (`0px` – `30px`)

---

## Security & Privacy Architecture

- **Zero Temporary Files**: Completely stateless collector — never creates or writes files in `/tmp` or anywhere on disk (preventing symlink attacks, local tampering, and multi-instance race conditions). All deltas are computed in memory using `time.monotonic()`.
- **Isolated Python Execution**: Invokes `/usr/bin/python3 -I -- <posix-quoted-path>` so `PYTHONPATH`, user site-packages, and working-directory modules cannot hijack execution.
- **No Shell Interpolation of User Settings**: User configuration values (GPU vendor/index, network interface, colors, title) are never passed to shell commands; all filtering happens inside QML.
- **Subprocess Guardrails**: `nvidia-smi` executes with a strict `1.5s` timeout, `stdin=DEVNULL`, and a sanitized environment (`LC_ALL=C`, `PATH=/usr/bin:/bin`), paired with a QML concurrency guard and `8s` watchdog timer.
- **100% Local & Private**: No telemetry, no analytics, and no external network requests.

---

## Packaging for KDE Store

To build a clean `.plasmoid` archive for [store.kde.org](https://store.kde.org/) or GitHub Releases:

```bash
zip -r org.kde.plasma.sysmonitor.modern-2.0.0.plasmoid contents metadata.json LICENSE README.md CHANGELOG.md
```

Upload the generated `.plasmoid` package to the KDE Store under **Plasma 6 Widgets / Applets**.

---

## Troubleshooting

- **Hybrid Laptop (e.g., Intel/AMD iGPU + NVIDIA dGPU)**: Open Settings -> **General** -> select the desired **GPU Vendor** (`NVIDIA`, `AMD`, or `Intel`) or adjust **GPU Index**.
- **Intel iGPU shows `Shared RAM (iGPU)` in the VRAM card**: Expected behavior for integrated GPUs using shared system memory. You can hide the VRAM card under **General -> Visible Sections**.
- **Test the collector script manually**:
  ```bash
  /usr/bin/python3 -I -- contents/ui/data.py
  ```

---

## License

Licensed under **GPL-2.0-or-later**. See [LICENSE](LICENSE) for full details.
