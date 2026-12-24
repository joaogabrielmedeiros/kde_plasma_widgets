# Modern SysMonitor v2

A sleek, glassmorphic system monitor widget (plasmoid) for **KDE Plasma 6** featuring real-time resource tracking, **NVIDIA / AMD / Intel GPU support**, a native Plasma 6 settings dialog, and hardened stateless telemetry.

![Modern SysMonitor v2 Preview](monitor.png)

## Features

- **Network Speed**: Live download/upload speed tracking in smooth Bezier wave area charts, with optional single-interface filtering (e.g., `enp5s0`, `wlp4s0`).
- **CPU**: Real-time utilization in a 20-segment bar + package temperature with a thermal gradient bar across Intel (`coretemp`), AMD (`k10temp`, `zenpower`), ARM (`cpu_thermal`), and ACPI (`acpitz`).
- **RAM**: Real-time memory consumption (used vs. total GB and percentage) in a 26-segment bar.
- **Multi-Vendor GPU Support (NVIDIA, AMD & Intel)**:
  - **NVIDIA**: Direct utilization, temperature, model name, and VRAM via `nvidia-smi` (multi-GPU ready).
  - **AMD (`amdgpu` / `radeon`)**: Pure read-only sysfs (`gpu_busy_percent`, VRAM + APU GTT fallback, `hwmon` edge/junction temperature, PCI model lookup).
  - **Intel (`i915` / `xe`)**: Pure read-only sysfs — real hardware utilization via RC6 / `gtidle` residency delta (no `sudo` or `intel_gpu_top` needed), frequency scaling fallback, Intel Arc dedicated VRAM/LMEM support, and on-die thermal + `Shared RAM (iGPU)` handling for integrated graphics.
- **VRAM**: Dedicated GPU memory tracking (automatically adapts to `Shared RAM (iGPU)` on unified-memory integrated graphics).
- **Native Configuration Dialog**: Click the gear icon in the header (or right-click -> *Configure Modern SysMonitor v2...*) to customize polling interval, °C/°F units, visible sections, GPU vendor/index, network interface, custom title, accent color (presets or full color picker), background opacity, and corner radius.
- **Desktop & Panel Ready**: Includes both `fullRepresentation` (glassmorphic desktop card) and `compactRepresentation` (panel icon).

## GPU Compatibility Matrix

| Vendor | Drivers | Utilization | Temperature | VRAM | Extra Tools Required |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **NVIDIA** | Proprietary / Open Kernel | `nvidia-smi` | `nvidia-smi` | Dedicated VRAM | `nvidia-smi` |
| **AMD** | `amdgpu`, `radeon` | `gpu_busy_percent` | `hwmon` (`edge`/`junction`) | Dedicated VRAM / APU GTT | None (kernel sysfs) |
| **Intel (Arc dGPU)** | `i915`, `xe` | RC6 / `gtidle` delta + freq fallback | Card `hwmon` | Dedicated VRAM / LMEM | None (kernel sysfs) |
| **Intel (UHD / Iris Xe iGPU)** | `i915`, `xe` | RC6 / `gtidle` delta + freq fallback | Card `hwmon` or CPU die | Shared RAM indicator | None (kernel sysfs) |

## Requirements

- **KDE Plasma**: Version **6.0** or higher.
- **Python 3**: Standard library only (no `pip` packages required).
- **Optional (NVIDIA only)**: `nvidia-smi` (bundled with NVIDIA drivers).
- **Optional (AMD/Intel names)**: `hwdata` / `pci.ids` (pre-installed on Fedora, Ubuntu, Arch, openSUSE, etc.).

## Installation

### Option 1: From KDE Store (Recommended for Users)
1. Right-click on your Desktop -> **Add or Manage Widgets...**
2. Click **Get New...** -> **Download New Plasma Widgets**.
3. Search for **Modern SysMonitor v2** and click **Install**.

### Option 2: Install `.plasmoid` Package Locally
```bash
kpackagetool6 --type Plasma/Applet --install org.kde.plasma.sysmonitor.modern.v2.plasmoid
```

### Option 3: Install from Source
```bash
git clone https://github.com/joaogabrielmedeiros/kde_plasma_widgets.git
cd kde_plasma_widgets
kpackagetool6 --type Plasma/Applet --install ./v2
```

*To upgrade an existing v2 installation:*
```bash
kpackagetool6 --type Plasma/Applet --upgrade ./v2
```

### Option 4: Developer Symlink
```bash
ln -s "$PWD/v2" ~/.local/share/plasma/plasmoids/org.kde.plasma.sysmonitor.modern.v2
```

Then right-click on your Desktop -> **Add or Manage Widgets...** -> search for **Modern SysMonitor v2**.

> **Note:** Version 2 uses its own plugin ID (`org.kde.plasma.sysmonitor.modern.v2`), so it can be installed and tested alongside v1.1 without overwriting your existing desktop setup.

## Configuration

Click the **Configure** gear button in the top-right corner of the widget to open the native KDE Plasma settings window:

- **General**:
  - Update interval (`1s` – `60s`, default `2s`)
  - Temperature unit (`Celsius °C` / `Fahrenheit °F`)
  - Toggle visibility of individual cards (Network, CPU, RAM, GPU, VRAM)
  - GPU Vendor filter (`Auto`, `NVIDIA`, `AMD`, `Intel`) and GPU index (`0`–`7`) for hybrid or multi-GPU machines
  - Specific network interface filter (leave blank to sum all non-loopback interfaces)
- **Appearance**:
  - Custom widget title
  - Accent color presets (Cyber Cyan, Neon Magenta, Emerald Matrix, Amber Pulse, Electric Violet, Ice White) + full custom color picker
  - Glassmorphic background opacity (`0%` – `95%`)
  - Border corner radius (`0px` – `30px`)

## Security & Privacy Architecture

- **Zero Temporary Files**: Completely stateless collector — never writes to `/tmp` or anywhere on disk (eliminating symlink attacks, local file tampering, and multi-instance race conditions). All deltas are computed in memory using `time.monotonic()`.
- **Isolated Execution**: Invokes `/usr/bin/python3 -I -- <posix-quoted-path>` so `PYTHONPATH`, user site-packages, and working-directory modules cannot hijack execution.
- **No Command Interpolation**: User configuration values (GPU vendor/index, network interface, colors, title) are never passed to shell commands; all filtering runs purely inside QML.
- **Subprocess Guardrails**: `nvidia-smi` executes with a strict `1.5s` timeout, `stdin=DEVNULL`, and a sanitized environment (`LC_ALL=C`, `PATH=/usr/bin:/bin`), paired with a QML concurrency guard and `8s` watchdog.
- **100% Local & Private**: Zero telemetry, analytics, or network requests.

## Packaging for KDE Store

From inside the `v2/` directory:

```bash
zip -r org.kde.plasma.sysmonitor.modern.v2.plasmoid contents metadata.json LICENSE README.md CHANGELOG.md
```

Upload `org.kde.plasma.sysmonitor.modern.v2.plasmoid` to [store.kde.org](https://store.kde.org/) under **Plasma 6 Applets / Widgets**.

## Troubleshooting

- **Hybrid Laptop (e.g., Intel/AMD iGPU + NVIDIA dGPU)**: Open the widget settings -> **General** -> select the desired **GPU Vendor** (`NVIDIA`, `AMD`, or `Intel`) or adjust **GPU Index**.
- **Intel iGPU shows `Shared RAM (iGPU)` in VRAM card**: This is expected because integrated Intel GPUs share system RAM instead of having dedicated VRAM. You can optionally hide the VRAM card under **General -> Visible Sections**.
- **Testing the collector directly**:
  ```bash
  /usr/bin/python3 -I -- v2/contents/ui/data.py
  ```

## License

Licensed under **GPL-2.0-or-later**. See [LICENSE](LICENSE) for full details.
