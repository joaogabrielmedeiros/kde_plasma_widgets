#!/usr/bin/env python3
"""Stateless, read-only hardware metrics collector for Modern SysMonitor v2.

Supported GPUs:
- NVIDIA: via /usr/bin/nvidia-smi (timeout + sanitized environment).
- AMD (amdgpu/radeon): via read-only /sys/class/drm sysfs (gpu_busy_percent,
  VRAM/GTT counters, hwmon edge/junction temperature, PCI ID resolution).
- Intel (i915/xe): via read-only /sys/class/drm sysfs (RC6 / gtidle hardware
  residency counter for delta utilization in QML, frequency-based fallback,
  dedicated VRAM/LMEM for Intel Arc dGPUs, hwmon or on-die CPU temp for iGPUs).

Security properties:
- Zero filesystem writes (no /tmp state files, no symlink/race/tampering surface).
- Monotonic timestamps so wall-clock jumps cannot corrupt speed/GPU deltas.
- Strict subprocess timeout and sanitized environment for nvidia-smi.
- Bounded reads and finite numeric validation for all procfs/sysfs inputs.
"""

import csv
import json
import math
import os
import subprocess
import time

NVIDIA_SMI_PATH = "/usr/bin/nvidia-smi"
SUBPROCESS_TIMEOUT_SEC = 1.5
MAX_READ_BYTES = 65536

PCI_IDS_PATHS = (
    "/usr/share/hwdata/pci.ids",
    "/usr/share/misc/pci.ids",
    "/usr/share/pci.ids",
)

VENDOR_ID_MAP = {
    "10de": ("nvidia", "NVIDIA"),
    "1002": ("amd", "AMD"),
    "8086": ("intel", "Intel"),
}

CPU_THERMAL_DRIVERS = (
    "coretemp",      # Intel CPUs
    "k10temp",       # AMD Zen/K10 CPUs
    "zenpower",      # AMD Zen community driver
    "cpu_thermal",   # ARM / SoC
    "x86_pkg_temp",  # Generic x86 package thermal zone
    "acpitz",        # ACPI thermal fallback
)

GPU_TEMP_PREFERRED_LABELS = ("edge", "junction", "tctl", "gpu", "mem")


def _read_text(path: str, max_bytes: int = MAX_READ_BYTES):
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as f:
            return f.read(max_bytes)
    except OSError:
        return None


def _read_first_existing(paths, max_bytes: int = 128):
    for p in paths:
        raw = _read_text(p, max_bytes=max_bytes)
        if raw is not None and raw.strip() != "":
            return raw.strip()
    return None


def _safe_float(raw, default: float = 0.0, min_val=None, max_val=None) -> float:
    try:
        val = float(str(raw).strip())
    except (TypeError, ValueError):
        return default
    if not math.isfinite(val):
        return default
    if min_val is not None and val < min_val:
        val = min_val
    if max_val is not None and val > max_val:
        val = max_val
    return val


def _safe_int(raw, default: int = 0, min_val=None) -> int:
    try:
        val = int(str(raw).strip())
    except (TypeError, ValueError):
        return default
    if min_val is not None and val < min_val:
        return min_val
    return val


def _normalize_hex_id(raw) -> str:
    if not raw:
        return ""
    s = raw.strip().lower()
    if s.startswith("0x"):
        s = s[2:]
    return s.zfill(4) if s else ""


def lookup_pci_name(vendor_hex: str, device_hex: str, pci_ids_paths=PCI_IDS_PATHS) -> str:
    """Resolve human-readable PCI GPU name from local read-only pci.ids."""
    vhex = _normalize_hex_id(vendor_hex)
    dhex = _normalize_hex_id(device_hex)
    if not vhex or not dhex:
        return ""

    vendor_prefix = VENDOR_ID_MAP.get(vhex, ("", ""))[1]
    vendor_found = False

    for ids_path in pci_ids_paths:
        if not os.path.isfile(ids_path):
            continue
        try:
            with open(ids_path, "r", encoding="utf-8", errors="replace") as f:
                for line in f:
                    if not line or line.startswith("#"):
                        continue
                    if not line[0].isspace():
                        if vendor_found:
                            # Passed target vendor block without finding device
                            break
                        if line[:4].lower() == vhex and len(line) > 5 and line[4].isspace():
                            vendor_found = True
                            if not vendor_prefix:
                                vendor_prefix = line[4:].strip()[:24]
                    elif vendor_found and line.startswith("\t") and not line.startswith("\t\t"):
                        rest = line[1:]
                        if rest[:4].lower() == dhex and len(rest) > 5 and rest[4].isspace():
                            dev_name = rest[4:].strip()
                            if vendor_prefix and not dev_name.lower().startswith(vendor_prefix.lower()):
                                return f"{vendor_prefix} {dev_name}"[:80]
                            return dev_name[:80]
        except OSError:
            continue
        if vendor_found:
            break

    return ""


def read_cpu_ticks():
    content = _read_text("/proc/stat")
    if not content:
        return 0.0, 0.0
    for line in content.splitlines():
        if line.startswith("cpu "):
            parts = [_safe_float(x, 0.0, min_val=0.0) for x in line.split()[1:]]
            if len(parts) >= 5:
                idle = parts[3] + parts[4]
                total = sum(parts)
                return total, idle
            break
    return 0.0, 0.0


def _read_hwmon_temp(hwmon_path: str, preferred_labels=()):
    try:
        entries = sorted(os.listdir(hwmon_path))
    except OSError:
        return None

    labeled = {}
    inputs = []
    for name in entries:
        if name.startswith("temp") and name.endswith("_input"):
            inputs.append(name)
            prefix = name[:-6]  # e.g. "temp1"
            label_raw = _read_text(os.path.join(hwmon_path, prefix + "_label"), max_bytes=64)
            if label_raw:
                labeled[label_raw.strip().lower()] = name

    ordered_files = []
    for pref in preferred_labels:
        for lbl, fname in labeled.items():
            if pref in lbl and fname not in ordered_files:
                ordered_files.append(fname)

    if "temp1_input" in inputs and "temp1_input" not in ordered_files:
        ordered_files.append("temp1_input")
    for fname in inputs:
        if fname not in ordered_files:
            ordered_files.append(fname)

    for filename in ordered_files:
        raw = _read_text(os.path.join(hwmon_path, filename), max_bytes=64)
        if raw is None:
            continue
        temp_c = _safe_float(raw, default=float("nan")) / 1000.0
        if math.isfinite(temp_c) and -40.0 <= temp_c <= 150.0:
            return temp_c
    return None


def read_cpu_temp(hwmon_root: str = "/sys/class/hwmon") -> float:
    drivers = {}
    try:
        hwmon_dirs = sorted(os.listdir(hwmon_root))
    except OSError:
        return 0.0

    for hwmon_dir in hwmon_dirs:
        path = os.path.join(hwmon_root, hwmon_dir)
        name_raw = _read_text(os.path.join(path, "name"), max_bytes=128)
        if not name_raw:
            continue
        driver = name_raw.strip()
        if driver in CPU_THERMAL_DRIVERS and driver not in drivers:
            temp_c = _read_hwmon_temp(path)
            if temp_c is not None:
                drivers[driver] = temp_c

    for preferred in CPU_THERMAL_DRIVERS:
        if preferred in drivers:
            return drivers[preferred]

    return 0.0


def read_ram():
    content = _read_text("/proc/meminfo")
    if not content:
        return 0.0, 0.0, 0.0

    meminfo = {}
    for line in content.splitlines():
        if ":" not in line:
            continue
        key, rest = line.split(":", 1)
        tokens = rest.strip().split()
        if tokens:
            meminfo[key.strip()] = _safe_float(tokens[0], 0.0, min_val=0.0)

    total_kb = meminfo.get("MemTotal", 0.0)
    if "MemAvailable" in meminfo:
        available_kb = meminfo["MemAvailable"]
    else:
        available_kb = (
            meminfo.get("MemFree", 0.0)
            + meminfo.get("Buffers", 0.0)
            + meminfo.get("Cached", 0.0)
        )

    used_kb = max(0.0, total_kb - available_kb)
    total_gb = total_kb / (1024.0 * 1024.0)
    used_gb = used_kb / (1024.0 * 1024.0)
    pct = _safe_float((used_kb / total_kb) * 100.0 if total_kb > 0 else 0.0, 0.0, 0.0, 100.0)
    return used_gb, total_gb, pct


def read_net_bytes():
    content = _read_text("/proc/net/dev")
    if not content:
        return 0, 0, {}

    total_rx = 0
    total_tx = 0
    interfaces = {}

    for line in content.splitlines():
        if ":" not in line:
            continue
        iface_part, data_part = line.split(":", 1)
        iface = iface_part.strip()
        if not iface or iface == "lo":
            continue
        stats = data_part.strip().split()
        # /proc/net/dev columns: rx_bytes is index 0, tx_bytes is index 8 (requires >= 9 fields)
        if len(stats) >= 9:
            rx = _safe_int(stats[0], 0, min_val=0)
            tx = _safe_int(stats[8], 0, min_val=0)
            interfaces[iface] = [rx, tx]
            total_rx += rx
            total_tx += tx

    return total_rx, total_tx, interfaces


def read_nvidia_gpus():
    if not (os.path.isfile(NVIDIA_SMI_PATH) and os.access(NVIDIA_SMI_PATH, os.X_OK)):
        return []

    cmd = [
        NVIDIA_SMI_PATH,
        "--query-gpu=index,utilization.gpu,temperature.gpu,memory.used,memory.total,name",
        "--format=csv,noheader,nounits",
    ]
    safe_env = {
        "LC_ALL": "C",
        "PATH": "/usr/bin:/bin",
    }

    try:
        proc = subprocess.run(
            cmd,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            timeout=SUBPROCESS_TIMEOUT_SEC,
            check=False,
            env=safe_env,
        )
    except (OSError, subprocess.SubprocessError):
        return []

    if proc.returncode != 0 or not proc.stdout:
        return []

    gpus = []
    for row in csv.reader(proc.stdout.splitlines()):
        if len(row) < 6:
            continue
        idx = _safe_int(row[0], len(gpus), min_val=0)
        usage = _safe_float(row[1], 0.0, 0.0, 100.0)
        temp = _safe_float(row[2], 0.0, -40.0, 150.0)
        vram_used_mib = _safe_float(row[3], 0.0, min_val=0.0)
        vram_total_mib = _safe_float(row[4], 0.0, min_val=0.0)
        name = ",".join(row[5:]).strip()[:80] or f"NVIDIA GPU {idx}"

        vram_used_gb = vram_used_mib / 1024.0
        vram_total_gb = vram_total_mib / 1024.0
        vram_pct = _safe_float(
            (vram_used_mib / vram_total_mib) * 100.0 if vram_total_mib > 0 else 0.0,
            0.0,
            0.0,
            100.0,
        )
        gpus.append(
            {
                "id": f"nvidia:{idx}",
                "index": idx,
                "vendor": "nvidia",
                "name": name,
                "usage": round(usage, 1),
                "temp": round(temp, 1),
                "temp_shared": False,
                "vram_supported": vram_total_mib > 0.0,
                "vram_used_gb": round(vram_used_gb, 1),
                "vram_total_gb": round(vram_total_gb, 1),
                "vram_pct": round(vram_pct, 1),
                "rc6_residency_ms": None,
                "discrete": True,
            }
        )
    return gpus


def _read_drm_temp(dev_dir: str):
    hwmon_dir = os.path.join(dev_dir, "hwmon")
    try:
        hdirs = sorted(os.listdir(hwmon_dir))
    except OSError:
        return None
    for hdir in hdirs:
        t = _read_hwmon_temp(os.path.join(hwmon_dir, hdir), preferred_labels=GPU_TEMP_PREFERRED_LABELS)
        if t is not None:
            return t
    return None


def _read_intel_rc6_ms(card_dir: str, dev_dir: str):
    """Read cumulative hardware idle residency (ms) for Intel i915 and xe GPUs."""
    raw = _read_first_existing(
        (
            os.path.join(card_dir, "gt", "gt0", "rc6_residency_ms"),
            os.path.join(card_dir, "power", "rc6_residency_ms"),
            os.path.join(dev_dir, "tile0", "gt0", "gtidle", "idle_residency_ms"),
        ),
        max_bytes=64,
    )
    if raw is None:
        return None
    val = _safe_int(raw, default=-1)
    return val if val >= 0 else None


def _read_intel_freq_usage(card_dir: str, dev_dir: str):
    """Fallback utilization estimate from Intel i915/xe GPU frequency scaling."""
    act_raw = _read_first_existing(
        (
            os.path.join(card_dir, "gt", "gt0", "rps_act_freq_mhz"),
            os.path.join(card_dir, "gt_act_freq_mhz"),
            os.path.join(dev_dir, "tile0", "gt0", "freq0", "act_freq"),
        ),
        max_bytes=64,
    )
    if act_raw is None:
        return None

    min_raw = _read_first_existing(
        (
            os.path.join(card_dir, "gt", "gt0", "rps_min_freq_mhz"),
            os.path.join(card_dir, "gt_min_freq_mhz"),
            os.path.join(card_dir, "gt_RPn_freq_mhz"),
            os.path.join(dev_dir, "tile0", "gt0", "freq0", "min_freq"),
            os.path.join(dev_dir, "tile0", "gt0", "freq0", "rpn_freq"),
        ),
        max_bytes=64,
    )
    max_raw = _read_first_existing(
        (
            os.path.join(card_dir, "gt", "gt0", "rps_max_freq_mhz"),
            os.path.join(card_dir, "gt_max_freq_mhz"),
            os.path.join(card_dir, "gt_RP0_freq_mhz"),
            os.path.join(dev_dir, "tile0", "gt0", "freq0", "max_freq"),
            os.path.join(dev_dir, "tile0", "gt0", "freq0", "rp0_freq"),
        ),
        max_bytes=64,
    )

    act_f = _safe_float(act_raw, 0.0, min_val=0.0)
    min_f = _safe_float(min_raw, 0.0, min_val=0.0)
    max_f = _safe_float(max_raw, 0.0, min_val=0.0)

    if act_f <= 0.0 or max_f <= 0.0:
        return 0.0
    if max_f > min_f:
        if act_f <= min_f:
            return 0.0
        return _safe_float(((act_f - min_f) / (max_f - min_f)) * 100.0, 0.0, 0.0, 100.0)
    return _safe_float((act_f / max_f) * 100.0, 0.0, 0.0, 100.0)


def _read_drm_vram(dev_dir: str, allow_gtt_fallback: bool = False):
    """Read dedicated VRAM bytes (AMD/Intel Arc), with optional GTT fallback for AMD APUs."""
    pairs = [
        ("mem_info_vram_used", "mem_info_vram_total"),
        ("lmem_used_bytes", "lmem_total_bytes"),
    ]
    if allow_gtt_fallback:
        pairs.append(("mem_info_gtt_used", "mem_info_gtt_total"))

    for used_name, total_name in pairs:
        used_raw = _read_text(os.path.join(dev_dir, used_name), max_bytes=64)
        total_raw = _read_text(os.path.join(dev_dir, total_name), max_bytes=64)
        if total_raw is not None:
            total_b = _safe_float(total_raw, 0.0, min_val=0.0)
            if total_b > 0.0:
                used_b = _safe_float(used_raw, 0.0, min_val=0.0)
                return used_b, total_b, True
    return 0.0, 0.0, False


def read_drm_gpus(
    skip_nvidia: bool = False,
    cpu_temp: float = 0.0,
    drm_root: str = "/sys/class/drm",
    pci_ids_paths=PCI_IDS_PATHS,
):
    """Read-only sysfs collector for AMD (amdgpu/radeon) and Intel (i915/xe) GPUs."""
    try:
        entries = sorted(os.listdir(drm_root))
    except OSError:
        return []

    gpus = []
    for entry in entries:
        if not entry.startswith("card") or "-" in entry:
            continue
        card_dir = os.path.join(drm_root, entry)
        dev_dir = os.path.join(card_dir, "device")
        if not os.path.isdir(dev_dir):
            continue

        vendor_hex = _normalize_hex_id(_read_text(os.path.join(dev_dir, "vendor"), max_bytes=32))
        device_hex = _normalize_hex_id(_read_text(os.path.join(dev_dir, "device"), max_bytes=32))

        if vendor_hex == "10de" and skip_nvidia:
            continue

        vendor, vendor_label = VENDOR_ID_MAP.get(vendor_hex, ("other", "GPU"))

        busy_raw = _read_text(os.path.join(dev_dir, "gpu_busy_percent"), max_bytes=64)
        rc6_ms = _read_intel_rc6_ms(card_dir, dev_dir) if vendor == "intel" else None
        freq_usage = _read_intel_freq_usage(card_dir, dev_dir) if vendor == "intel" else None

        vram_used_b, vram_total_b, vram_supported = _read_drm_vram(
            dev_dir, allow_gtt_fallback=(vendor == "amd")
        )
        temp_c = _read_drm_temp(dev_dir)
        temp_shared = False

        # Skip dummy/virtual DRM cards that expose no GPU telemetry at all
        has_any_metric = (
            busy_raw is not None
            or rc6_ms is not None
            or freq_usage is not None
            or vram_supported
            or temp_c is not None
        )
        if not has_any_metric:
            continue

        if busy_raw is not None:
            usage = _safe_float(busy_raw, 0.0, 0.0, 100.0)
        elif freq_usage is not None:
            usage = freq_usage
        else:
            usage = 0.0

        # Intel iGPUs share silicon with the CPU die; fall back to CPU temp when no GPU hwmon exists
        if temp_c is None:
            if vendor == "intel" and not vram_supported and cpu_temp > 0.0:
                temp_c = cpu_temp
                temp_shared = True
            else:
                temp_c = 0.0

        # Resolve human-readable GPU name
        product_name = _read_text(os.path.join(dev_dir, "product_name"), max_bytes=128)
        if product_name and product_name.strip():
            name = product_name.strip()[:80]
        else:
            name = lookup_pci_name(vendor_hex, device_hex, pci_ids_paths=pci_ids_paths)
            if not name:
                name = f"{vendor_label} GPU ({entry})"

        vram_used_gb = vram_used_b / (1024.0 ** 3)
        vram_total_gb = vram_total_b / (1024.0 ** 3)
        vram_pct = _safe_float(
            (vram_used_b / vram_total_b) * 100.0 if vram_total_b > 0.0 else 0.0,
            0.0,
            0.0,
            100.0,
        )

        # Heuristic for ordering discrete GPUs ahead of integrated GPUs
        is_discrete = vram_supported and vram_total_gb >= 1.5

        gpus.append(
            {
                "id": f"{vendor}:{entry}",
                "index": 0,
                "vendor": vendor,
                "name": name,
                "usage": round(usage, 1),
                "temp": round(temp_c, 1),
                "temp_shared": temp_shared,
                "vram_supported": vram_supported,
                "vram_used_gb": round(vram_used_gb, 1),
                "vram_total_gb": round(vram_total_gb, 1),
                "vram_pct": round(vram_pct, 1),
                "rc6_residency_ms": rc6_ms,
                "discrete": is_discrete,
            }
        )

    return gpus


def collect_all_gpus(cpu_temp: float = 0.0, drm_root: str = "/sys/class/drm", pci_ids_paths=PCI_IDS_PATHS):
    nvidia_gpus = read_nvidia_gpus()
    drm_gpus = read_drm_gpus(
        skip_nvidia=bool(nvidia_gpus),
        cpu_temp=cpu_temp,
        drm_root=drm_root,
        pci_ids_paths=pci_ids_paths,
    )

    vendor_rank = {"nvidia": 0, "amd": 1, "intel": 2, "other": 3}
    combined = nvidia_gpus + drm_gpus
    combined.sort(key=lambda g: (0 if g.get("discrete") else 1, vendor_rank.get(g.get("vendor"), 3), g.get("id", "")))

    for idx, gpu in enumerate(combined):
        gpu["index"] = idx
        gpu.pop("discrete", None)

    return combined


def main():
    ts = time.monotonic()
    cpu_total, cpu_idle = read_cpu_ticks()
    cpu_temp = read_cpu_temp()
    ram_used_gb, ram_total_gb, ram_pct = read_ram()
    net_rx, net_tx, net_interfaces = read_net_bytes()
    gpus = collect_all_gpus(cpu_temp=cpu_temp)

    primary_gpu = gpus[0] if gpus else {
        "usage": 0.0,
        "temp": 0.0,
        "vram_used_gb": 0.0,
        "vram_total_gb": 0.0,
        "vram_pct": 0.0,
        "vram_supported": False,
        "vendor": "none",
        "name": "",
    }

    result = {
        "timestamp_monotonic": round(ts, 4),
        "cpu_total": cpu_total,
        "cpu_idle": cpu_idle,
        "cpu_temp": round(cpu_temp, 1),
        "ram_used_gb": round(ram_used_gb, 1),
        "ram_total_gb": round(ram_total_gb, 1),
        "ram_pct": round(ram_pct, 1),
        "net_rx": net_rx,
        "net_tx": net_tx,
        "net_interfaces": net_interfaces,
        "gpus": gpus,
        "gpu_usage": primary_gpu["usage"],
        "gpu_temp": primary_gpu["temp"],
        "vram_used_gb": primary_gpu["vram_used_gb"],
        "vram_total_gb": primary_gpu["vram_total_gb"],
        "vram_pct": primary_gpu["vram_pct"],
    }

    print(json.dumps(result, separators=(",", ":")))


if __name__ == "__main__":
    main()
