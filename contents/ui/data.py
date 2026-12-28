#!/usr/bin/env python3
"""Stateless, read-only hardware metrics collector for Modern SysMonitor v3.

Supported telemetry:
- CPU: total & per-core utilization ticks, average frequency (GHz), multi-driver
  package/die temperature (coretemp, k10temp, zenpower, cpu_thermal, acpitz).
- Memory: RAM + Swap/ZRAM usage via /proc/meminfo.
- Network: per-interface & aggregated RX/TX byte counters via /proc/net/dev.
- Disk: mounted filesystem usage via /proc/mounts + statvfs, live block-device
  read/write byte counters via /proc/diskstats, and NVMe/drive hwmon temperature.
- GPUs (Multi-Vendor):
  - NVIDIA: /usr/bin/nvidia-smi (usage, temp, VRAM, power draw, fan speed).
  - AMD (amdgpu/radeon): /sys/class/drm sysfs (usage, VRAM/GTT, temp, power, fan).
  - Intel (i915/xe): /sys/class/drm sysfs (RC6/gtidle residency, freq fallback,
    Arc VRAM/LMEM, temp, power).
- Battery: system battery percentage, charging status, power draw (W), and
  estimated time remaining via /sys/class/power_supply (ignoring peripheral devices).
- System: uptime in seconds via /proc/uptime.

Security properties:
- Zero filesystem writes (no /tmp state files, no symlink/race/tampering surface).
- Monotonic timestamps so wall-clock jumps cannot corrupt speed/GPU/disk deltas.
- Strict subprocess timeout and sanitized environment for nvidia-smi.
- Bounded reads and finite numeric validation for all procfs/sysfs inputs.
"""

import csv
import json
import math
import os
import re
import subprocess
import sys
import time

NVIDIA_SMI_PATH = "/usr/bin/nvidia-smi"
SUBPROCESS_TIMEOUT_SEC = 1.5
MAX_READ_BYTES = 65536
MAX_CPU_CORES = 256
MAX_DISK_MOUNTS = 16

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

CPU_TEMP_PREFERRED_LABELS = ("package id 0", "tctl", "tdie", "package", "core 0")
GPU_TEMP_PREFERRED_LABELS = ("edge", "junction", "tctl", "gpu", "mem")
DISK_THERMAL_DRIVERS = ("nvme", "drivetemp", "sata")
DISK_TEMP_PREFERRED_LABELS = ("composite", "sensor 1", "drive")

IGNORED_FS_TYPES = frozenset(
    {
        "afs",
        "autofs",
        "binfmt_misc",
        "bpf",
        "ceph",
        "cgroup",
        "cgroup2",
        "cifs",
        "configfs",
        "davfs",
        "debugfs",
        "devpts",
        "devtmpfs",
        "efivarfs",
        "fuse.gvfsd-fuse",
        "fuse.portal",
        "fuse.rclone",
        "fuse.sshfs",
        "fusectl",
        "glusterfs",
        "hugetlbfs",
        "mqueue",
        "ncpfs",
        "nfs",
        "nfs4",
        "nsfs",
        "overlay",
        "proc",
        "pstore",
        "ramfs",
        "rpc_pipefs",
        "securityfs",
        "selinuxfs",
        "smb3",
        "smbfs",
        "squashfs",
        "sysfs",
        "tmpfs",
        "tracefs",
    }
)

IGNORED_MOUNT_PREFIXES = (
    "/proc",
    "/sys",
    "/dev",
    "/boot/efi",
    "/snap",
    "/var/lib/docker",
    "/var/lib/containers",
    "/var/lib/flatpak",
    "/run/credentials",
    "/run/user",
    "/run/lock",
)

# Whole block devices (excludes partitions like sda1, nvme0n1p1, mmcblk0p1, loop0, zram0)
WHOLE_DISK_RE = re.compile(r"^(?:sd[a-z]+|hd[a-z]+|vd[a-z]+|xvd[a-z]+|nvme\d+n\d+|mmcblk\d+)$")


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


def _safe_optional_float(raw, min_val=None, max_val=None):
    if raw is None:
        return None
    s = str(raw).strip()
    if not s or s.startswith("["):  # Handles nvidia-smi "[N/A]" / "[Not Supported]"
        return None
    try:
        val = float(s)
    except (TypeError, ValueError):
        return None
    if not math.isfinite(val):
        return None
    if min_val is not None and val < min_val:
        return None
    if max_val is not None and val > max_val:
        return None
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


def _unescape_mount_path(raw: str) -> str:
    return (
        raw.replace("\\040", " ")
        .replace("\\011", "\t")
        .replace("\\012", "\n")
        .replace("\\134", "\\")
    )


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


def read_cpu_ticks(proc_stat_path: str = "/proc/stat"):
    """Read aggregate and per-core CPU ticks from /proc/stat."""
    content = _read_text(proc_stat_path)
    if not content:
        return 0.0, 0.0, []

    agg_total = 0.0
    agg_idle = 0.0
    cores = []

    for line in content.splitlines():
        if line.startswith("cpu "):
            parts = [_safe_float(x, 0.0, min_val=0.0) for x in line.split()[1:]]
            if len(parts) >= 5:
                agg_idle = parts[3] + parts[4]
                agg_total = sum(parts)
        elif line.startswith("cpu") and len(cores) < MAX_CPU_CORES:
            tokens = line.split()
            if tokens and tokens[0][3:].isdigit():
                parts = [_safe_float(x, 0.0, min_val=0.0) for x in tokens[1:]]
                if len(parts) >= 5:
                    c_idle = parts[3] + parts[4]
                    c_total = sum(parts)
                    cores.append([c_total, c_idle])

    return agg_total, agg_idle, cores


def read_cpu_freq_ghz(
    cpufreq_root: str = "/sys/devices/system/cpu",
    cpuinfo_path: str = "/proc/cpuinfo",
) -> float:
    """Read average current CPU frequency in GHz."""
    freqs_khz = []
    try:
        entries = os.listdir(cpufreq_root)
    except OSError:
        entries = []

    for entry in entries:
        if not entry.startswith("cpu") or not entry[3:].isdigit():
            continue
        raw = _read_first_existing(
            (
                os.path.join(cpufreq_root, entry, "cpufreq", "scaling_cur_freq"),
                os.path.join(cpufreq_root, entry, "cpufreq", "cpuinfo_cur_freq"),
            ),
            max_bytes=64,
        )
        if raw is not None:
            khz = _safe_float(raw, 0.0, min_val=0.0)
            if khz > 0.0:
                freqs_khz.append(khz)
        if len(freqs_khz) >= MAX_CPU_CORES:
            break

    if freqs_khz:
        avg_ghz = (sum(freqs_khz) / len(freqs_khz)) / 1_000_000.0
        return round(_safe_float(avg_ghz, 0.0, 0.0, 20.0), 2)

    # Fallback to /proc/cpuinfo ("cpu MHz") for virtualized environments
    cpuinfo = _read_text(cpuinfo_path, max_bytes=131072)
    if cpuinfo:
        mhz_vals = []
        for line in cpuinfo.splitlines():
            if line.lower().startswith("cpu mhz"):
                _, _, rhs = line.partition(":")
                mhz = _safe_float(rhs, 0.0, min_val=0.0)
                if mhz > 0.0:
                    mhz_vals.append(mhz)
        if mhz_vals:
            avg_ghz = (sum(mhz_vals) / len(mhz_vals)) / 1000.0
            return round(_safe_float(avg_ghz, 0.0, 0.0, 20.0), 2)

    return 0.0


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
            temp_c = _read_hwmon_temp(path, preferred_labels=CPU_TEMP_PREFERRED_LABELS)
            if temp_c is not None:
                drivers[driver] = temp_c

    for preferred in CPU_THERMAL_DRIVERS:
        if preferred in drivers:
            return drivers[preferred]

    return 0.0


def read_ram(meminfo_path: str = "/proc/meminfo"):
    """Read RAM and Swap/ZRAM usage from /proc/meminfo."""
    content = _read_text(meminfo_path)
    if not content:
        return 0.0, 0.0, 0.0, 0.0, 0.0, 0.0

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

    swap_total_kb = meminfo.get("SwapTotal", 0.0)
    swap_free_kb = meminfo.get("SwapFree", 0.0)
    swap_used_kb = max(0.0, swap_total_kb - swap_free_kb)
    swap_total_gb = swap_total_kb / (1024.0 * 1024.0)
    swap_used_gb = swap_used_kb / (1024.0 * 1024.0)
    swap_pct = _safe_float(
        (swap_used_kb / swap_total_kb) * 100.0 if swap_total_kb > 0 else 0.0,
        0.0,
        0.0,
        100.0,
    )

    return used_gb, total_gb, pct, swap_used_gb, swap_total_gb, swap_pct


def read_net_bytes(net_dev_path: str = "/proc/net/dev"):
    content = _read_text(net_dev_path)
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


def read_disks(mounts_path: str = "/proc/mounts"):
    """Read real mounted filesystems, deduplicating bind mounts per block device."""
    content = _read_text(mounts_path)
    if not content:
        return []

    def _mount_priority(mount_path: str):
        if mount_path == "/":
            return (0, 0, mount_path)
        if mount_path == "/home":
            return (1, len(mount_path), mount_path)
        return (2, len(mount_path), mount_path)

    best_by_device = {}

    for line in content.splitlines():
        parts = line.split()
        if len(parts) < 3:
            continue
        device = parts[0]
        mount = _unescape_mount_path(parts[1])
        fstype = parts[2].lower()

        if fstype in IGNORED_FS_TYPES or fstype.startswith("fuse."):
            continue
        # Only probe local block devices to avoid statvfs() hangs on offline network shares
        if not device.startswith("/dev/"):
            continue
        if mount != "/" and any(
            mount == prefix or mount.startswith(prefix + "/")
            for prefix in IGNORED_MOUNT_PREFIXES
        ):
            continue

        prev = best_by_device.get(device)
        if prev is None or _mount_priority(mount) < _mount_priority(prev):
            best_by_device[device] = mount

    disks = []
    for device, mount in best_by_device.items():
        try:
            st = os.statvfs(mount)
        except OSError:
            continue

        total_b = float(st.f_blocks) * float(st.f_frsize)
        if total_b <= 0.0:
            continue
        free_b = float(st.f_bfree) * float(st.f_frsize)
        avail_b = float(st.f_bavail) * float(st.f_frsize)
        used_b = max(0.0, total_b - free_b)
        usable_b = used_b + avail_b

        total_gb = total_b / (1024.0 ** 3)
        used_gb = used_b / (1024.0 ** 3)
        pct = _safe_float((used_b / usable_b) * 100.0 if usable_b > 0.0 else 0.0, 0.0, 0.0, 100.0)

        disks.append(
            {
                "mount": mount[:64],
                "device": os.path.basename(device)[:32],
                "used_gb": round(used_gb, 1),
                "total_gb": round(total_gb, 1),
                "pct": round(pct, 1),
            }
        )

    disks.sort(key=lambda d: _mount_priority(d["mount"]))
    return disks[:MAX_DISK_MOUNTS]


def read_disk_io(diskstats_path: str = "/proc/diskstats"):
    """Read cumulative read/write bytes across whole physical/virtual block devices."""
    content = _read_text(diskstats_path)
    if not content:
        return 0, 0

    total_read_bytes = 0
    total_write_bytes = 0

    for line in content.splitlines():
        parts = line.split()
        if len(parts) < 10:
            continue
        dev_name = parts[2]
        if not WHOLE_DISK_RE.match(dev_name):
            continue
        # /proc/diskstats fields: index 5 = sectors read, index 9 = sectors written (512 B/sector)
        sectors_read = _safe_int(parts[5], 0, min_val=0)
        sectors_written = _safe_int(parts[9], 0, min_val=0)
        total_read_bytes += sectors_read * 512
        total_write_bytes += sectors_written * 512

    return total_read_bytes, total_write_bytes


def read_disk_temp(hwmon_root: str = "/sys/class/hwmon"):
    """Read NVMe or SATA drive temperature from hwmon if available."""
    try:
        hwmon_dirs = sorted(os.listdir(hwmon_root))
    except OSError:
        return None

    temps = []
    for hwmon_dir in hwmon_dirs:
        path = os.path.join(hwmon_root, hwmon_dir)
        name_raw = _read_text(os.path.join(path, "name"), max_bytes=128)
        if not name_raw:
            continue
        if name_raw.strip() in DISK_THERMAL_DRIVERS:
            t = _read_hwmon_temp(path, preferred_labels=DISK_TEMP_PREFERRED_LABELS)
            if t is not None:
                temps.append(t)

    return round(max(temps), 1) if temps else None


def read_battery(power_supply_root: str = "/sys/class/power_supply"):
    """Read primary system battery telemetry (skips peripheral device batteries)."""
    try:
        entries = sorted(os.listdir(power_supply_root))
    except OSError:
        return {"present": False}

    for entry in entries:
        bdir = os.path.join(power_supply_root, entry)
        if not os.path.isdir(bdir):
            continue
        ps_type = (_read_text(os.path.join(bdir, "type"), max_bytes=32) or "").strip()
        if ps_type != "Battery":
            continue
        # Skip peripheral batteries (wireless mice, keyboards, headsets)
        scope = (_read_text(os.path.join(bdir, "scope"), max_bytes=32) or "").strip()
        if scope.lower() == "device":
            continue

        present_raw = _read_text(os.path.join(bdir, "present"), max_bytes=16)
        if present_raw is not None and present_raw.strip() == "0":
            continue

        status = (_read_text(os.path.join(bdir, "status"), max_bytes=32) or "Unknown").strip()
        cap_raw = _read_text(os.path.join(bdir, "capacity"), max_bytes=32)

        energy_now = _safe_optional_float(_read_text(os.path.join(bdir, "energy_now"), max_bytes=32), min_val=0.0)
        energy_full = _safe_optional_float(_read_text(os.path.join(bdir, "energy_full"), max_bytes=32), min_val=1.0)
        power_now = _safe_optional_float(_read_text(os.path.join(bdir, "power_now"), max_bytes=32), min_val=0.0)

        # Fallback for charge_* / current_* / voltage_* kernels
        if energy_now is None or energy_full is None:
            charge_now = _safe_optional_float(_read_text(os.path.join(bdir, "charge_now"), max_bytes=32), min_val=0.0)
            charge_full = _safe_optional_float(_read_text(os.path.join(bdir, "charge_full"), max_bytes=32), min_val=1.0)
            voltage_now = _safe_optional_float(_read_text(os.path.join(bdir, "voltage_now"), max_bytes=32), min_val=1.0)
            if charge_now is not None and charge_full is not None and voltage_now is not None:
                energy_now = (charge_now * voltage_now) / 1_000_000.0
                energy_full = (charge_full * voltage_now) / 1_000_000.0
            if power_now is None:
                current_now = _safe_optional_float(_read_text(os.path.join(bdir, "current_now"), max_bytes=32), min_val=0.0)
                if current_now is not None and voltage_now is not None:
                    power_now = (current_now * voltage_now) / 1_000_000.0

        if cap_raw is not None:
            pct = _safe_float(cap_raw, 0.0, 0.0, 100.0)
        elif energy_now is not None and energy_full is not None and energy_full > 0.0:
            pct = _safe_float((energy_now / energy_full) * 100.0, 0.0, 0.0, 100.0)
        else:
            continue

        power_w = round(power_now / 1_000_000.0, 1) if power_now is not None else None
        time_remaining_min = None
        if power_now is not None and power_now > 100_000.0 and energy_now is not None:
            if status == "Discharging":
                hours = energy_now / power_now
                if 0.0 <= hours <= 99.0:
                    time_remaining_min = int(round(hours * 60.0))
            elif status == "Charging" and energy_full is not None and energy_full > energy_now:
                hours = (energy_full - energy_now) / power_now
                if 0.0 <= hours <= 99.0:
                    time_remaining_min = int(round(hours * 60.0))

        return {
            "present": True,
            "name": entry[:32],
            "pct": round(pct, 1),
            "status": status[:32],
            "power_w": power_w,
            "time_remaining_min": time_remaining_min,
        }

    return {"present": False}


def read_uptime_sec(uptime_path: str = "/proc/uptime") -> int:
    raw = _read_text(uptime_path, max_bytes=64)
    if not raw:
        return 0
    tokens = raw.strip().split()
    if not tokens:
        return 0
    return int(_safe_float(tokens[0], 0.0, min_val=0.0))


def read_nvidia_gpus():
    if not (os.path.isfile(NVIDIA_SMI_PATH) and os.access(NVIDIA_SMI_PATH, os.X_OK)):
        return []

    cmd = [
        NVIDIA_SMI_PATH,
        "--query-gpu=index,utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,fan.speed,name",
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
        if len(row) < 8:
            continue
        idx = _safe_int(row[0], len(gpus), min_val=0)
        usage = _safe_float(row[1], 0.0, 0.0, 100.0)
        temp = _safe_float(row[2], 0.0, -40.0, 150.0)
        vram_used_mib = _safe_float(row[3], 0.0, min_val=0.0)
        vram_total_mib = _safe_float(row[4], 0.0, min_val=0.0)
        power_w = _safe_optional_float(row[5], min_val=0.0, max_val=2000.0)
        fan_pct = _safe_optional_float(row[6], min_val=0.0, max_val=100.0)
        name = ",".join(row[7:]).strip()[:80] or f"NVIDIA GPU {idx}"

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
                "power_w": round(power_w, 1) if power_w is not None else None,
                "fan_pct": int(round(fan_pct)) if fan_pct is not None else None,
                "fan_rpm": None,
                "vram_supported": vram_total_mib > 0.0,
                "vram_used_gb": round(vram_used_gb, 1),
                "vram_total_gb": round(vram_total_gb, 1),
                "vram_pct": round(vram_pct, 1),
                "rc6_residency_ms": None,
                "discrete": True,
            }
        )
    return gpus


def _read_drm_hwmon_metrics(dev_dir: str):
    """Read temperature, power draw (W), and fan (% / RPM) from DRM card hwmon."""
    hwmon_dir = os.path.join(dev_dir, "hwmon")
    try:
        hdirs = sorted(os.listdir(hwmon_dir))
    except OSError:
        return None, None, None, None

    temp_c = None
    power_w = None
    fan_pct = None
    fan_rpm = None

    for hdir in hdirs:
        hpath = os.path.join(hwmon_dir, hdir)
        if temp_c is None:
            temp_c = _read_hwmon_temp(hpath, preferred_labels=GPU_TEMP_PREFERRED_LABELS)

        if power_w is None:
            p_raw = _read_first_existing(
                (
                    os.path.join(hpath, "power1_average"),
                    os.path.join(hpath, "power1_input"),
                ),
                max_bytes=64,
            )
            p_uw = _safe_optional_float(p_raw, min_val=0.0)
            if p_uw is not None:
                p_val = p_uw / 1_000_000.0
                if 0.0 <= p_val <= 2000.0:
                    power_w = round(p_val, 1)

        if fan_rpm is None:
            f_raw = _read_text(os.path.join(hpath, "fan1_input"), max_bytes=64)
            f_val = _safe_optional_float(f_raw, min_val=0.0, max_val=20000.0)
            if f_val is not None:
                fan_rpm = int(round(f_val))

        if fan_pct is None:
            pwm_raw = _read_text(os.path.join(hpath, "pwm1"), max_bytes=64)
            pwm_val = _safe_optional_float(pwm_raw, min_val=0.0, max_val=65535.0)
            if pwm_val is not None:
                pwm_max_raw = _read_text(os.path.join(hpath, "pwm1_max"), max_bytes=64)
                pwm_max = _safe_optional_float(pwm_max_raw, min_val=1.0) or 255.0
                fan_pct = int(round(min(100.0, max(0.0, (pwm_val / pwm_max) * 100.0))))

    return temp_c, power_w, fan_pct, fan_rpm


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
    skip_pci_lookup: bool = False,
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
        temp_c, power_w, fan_pct, fan_rpm = _read_drm_hwmon_metrics(dev_dir)
        temp_shared = False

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

        if temp_c is None:
            if vendor == "intel" and not vram_supported and cpu_temp > 0.0:
                temp_c = cpu_temp
                temp_shared = True
            else:
                temp_c = 0.0

        product_name = _read_text(os.path.join(dev_dir, "product_name"), max_bytes=128)
        if product_name and product_name.strip():
            name = product_name.strip()[:80]
        elif skip_pci_lookup:
            name = ""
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
                "power_w": power_w,
                "fan_pct": fan_pct,
                "fan_rpm": fan_rpm,
                "vram_supported": vram_supported,
                "vram_used_gb": round(vram_used_gb, 1),
                "vram_total_gb": round(vram_total_gb, 1),
                "vram_pct": round(vram_pct, 1),
                "rc6_residency_ms": rc6_ms,
                "discrete": is_discrete,
            }
        )

    return gpus


def collect_all_gpus(
    cpu_temp: float = 0.0,
    drm_root: str = "/sys/class/drm",
    pci_ids_paths=PCI_IDS_PATHS,
    skip_pci_lookup: bool = False,
):
    nvidia_gpus = read_nvidia_gpus()
    drm_gpus = read_drm_gpus(
        skip_nvidia=bool(nvidia_gpus),
        cpu_temp=cpu_temp,
        drm_root=drm_root,
        pci_ids_paths=pci_ids_paths,
        skip_pci_lookup=skip_pci_lookup,
    )

    vendor_rank = {"nvidia": 0, "amd": 1, "intel": 2, "other": 3}
    combined = nvidia_gpus + drm_gpus
    combined.sort(
        key=lambda g: (
            0 if g.get("discrete") else 1,
            vendor_rank.get(g.get("vendor"), 3),
            g.get("id", ""),
        )
    )

    for idx, gpu in enumerate(combined):
        gpu["index"] = idx
        gpu.pop("discrete", None)

    return combined


def main(argv=None):
    args = sys.argv[1:] if argv is None else argv
    skip_pci_lookup = "--no-pci-lookup" in args

    ts = time.monotonic()
    cpu_total, cpu_idle, cpu_cores = read_cpu_ticks()
    cpu_freq_ghz = read_cpu_freq_ghz()
    cpu_temp = read_cpu_temp()
    ram_used_gb, ram_total_gb, ram_pct, swap_used_gb, swap_total_gb, swap_pct = read_ram()
    net_rx, net_tx, net_interfaces = read_net_bytes()
    disks = read_disks()
    disk_read_bytes, disk_write_bytes = read_disk_io()
    disk_temp = read_disk_temp()
    battery = read_battery()
    uptime_sec = read_uptime_sec()
    gpus = collect_all_gpus(cpu_temp=cpu_temp, skip_pci_lookup=skip_pci_lookup)

    primary_gpu = (
        gpus[0]
        if gpus
        else {
            "usage": 0.0,
            "temp": 0.0,
            "power_w": None,
            "fan_pct": None,
            "fan_rpm": None,
            "vram_used_gb": 0.0,
            "vram_total_gb": 0.0,
            "vram_pct": 0.0,
            "vram_supported": False,
            "vendor": "none",
            "name": "",
        }
    )

    result = {
        "timestamp_monotonic": round(ts, 4),
        "uptime_sec": uptime_sec,
        "cpu_total": cpu_total,
        "cpu_idle": cpu_idle,
        "cpu_cores": cpu_cores,
        "cpu_freq_ghz": cpu_freq_ghz,
        "cpu_temp": round(cpu_temp, 1),
        "ram_used_gb": round(ram_used_gb, 1),
        "ram_total_gb": round(ram_total_gb, 1),
        "ram_pct": round(ram_pct, 1),
        "swap_used_gb": round(swap_used_gb, 1),
        "swap_total_gb": round(swap_total_gb, 1),
        "swap_pct": round(swap_pct, 1),
        "net_rx": net_rx,
        "net_tx": net_tx,
        "net_interfaces": net_interfaces,
        "disks": disks,
        "disk_read_bytes": disk_read_bytes,
        "disk_write_bytes": disk_write_bytes,
        "disk_temp": disk_temp,
        "battery": battery,
        "gpus": gpus,
        "gpu_usage": primary_gpu["usage"],
        "gpu_temp": primary_gpu["temp"],
        "gpu_power_w": primary_gpu.get("power_w"),
        "gpu_fan_pct": primary_gpu.get("fan_pct"),
        "vram_used_gb": primary_gpu["vram_used_gb"],
        "vram_total_gb": primary_gpu["vram_total_gb"],
        "vram_pct": primary_gpu["vram_pct"],
    }

    print(json.dumps(result, separators=(",", ":")))


if __name__ == "__main__":
    main()
