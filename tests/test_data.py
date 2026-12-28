#!/usr/bin/env python3
"""Unit tests for Modern SysMonitor v3 hardware telemetry collector (data.py)."""

import os
import sys
import tempfile
import unittest
from unittest import mock

UI_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "contents", "ui")
if UI_DIR not in sys.path:
    sys.path.insert(0, UI_DIR)

import data  # noqa: E402


class TestDataCollectorV3(unittest.TestCase):
    def test_safe_optional_float_handles_nvidia_na(self):
        self.assertIsNone(data._safe_optional_float("[N/A]"))
        self.assertIsNone(data._safe_optional_float("[Not Supported]"))
        self.assertIsNone(data._safe_optional_float(""))
        self.assertIsNone(data._safe_optional_float("nan"))
        self.assertAlmostEqual(data._safe_optional_float("142.5", min_val=0.0, max_val=1000.0), 142.5)
        self.assertIsNone(data._safe_optional_float("-5", min_val=0.0))

    def test_read_cpu_ticks_aggregate_and_per_core(self):
        sample = (
            "cpu  100 10 20 800 50 0 0 0 0 0\n"
            "cpu0 50 5 10 400 25 0 0 0 0 0\n"
            "cpu1 50 5 10 400 25 0 0 0 0 0\n"
            "intr 12345\n"
        )
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write(sample)
            path = f.name
        try:
            total, idle, cores = data.read_cpu_ticks(path)
            self.assertEqual(total, 980.0)
            self.assertEqual(idle, 850.0)
            self.assertEqual(len(cores), 2)
            self.assertEqual(cores[0], [490.0, 425.0])
            self.assertEqual(cores[1], [490.0, 425.0])
        finally:
            os.unlink(path)

    def test_read_cpu_freq_ghz_from_cpufreq_and_fallback(self):
        with tempfile.TemporaryDirectory() as tmp:
            for idx, khz in ((0, "4200000"), (1, "3800000")):
                d = os.path.join(tmp, f"cpu{idx}", "cpufreq")
                os.makedirs(d)
                with open(os.path.join(d, "scaling_cur_freq"), "w") as f:
                    f.write(khz)
            self.assertAlmostEqual(data.read_cpu_freq_ghz(cpufreq_root=tmp), 4.0)

        # Fallback to /proc/cpuinfo
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write("processor\t: 0\ncpu MHz\t\t: 3600.000\nprocessor\t: 1\ncpu MHz\t\t: 3400.000\n")
            cpuinfo_path = f.name
        try:
            self.assertAlmostEqual(
                data.read_cpu_freq_ghz(cpufreq_root="/nonexistent_cpufreq", cpuinfo_path=cpuinfo_path),
                3.5,
            )
        finally:
            os.unlink(cpuinfo_path)

    def test_read_cpu_temp_prefers_package_label(self):
        with tempfile.TemporaryDirectory() as tmp:
            hdir = os.path.join(tmp, "hwmon0")
            os.makedirs(hdir)
            with open(os.path.join(hdir, "name"), "w") as f:
                f.write("coretemp\n")
            with open(os.path.join(hdir, "temp1_label"), "w") as f:
                f.write("Core 0\n")
            with open(os.path.join(hdir, "temp1_input"), "w") as f:
                f.write("41000\n")
            with open(os.path.join(hdir, "temp2_label"), "w") as f:
                f.write("Package id 0\n")
            with open(os.path.join(hdir, "temp2_input"), "w") as f:
                f.write("52000\n")

            self.assertAlmostEqual(data.read_cpu_temp(hwmon_root=tmp), 52.0)

    def test_read_ram_and_swap(self):
        meminfo = (
            "MemTotal:       16777216 kB\n"
            "MemFree:         4194304 kB\n"
            "MemAvailable:    8388608 kB\n"
            "SwapTotal:       8388608 kB\n"
            "SwapFree:        6291456 kB\n"
        )
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write(meminfo)
            path = f.name
        try:
            used, total, pct, sw_used, sw_total, sw_pct = data.read_ram(path)
            self.assertAlmostEqual(total, 16.0)
            self.assertAlmostEqual(used, 8.0)
            self.assertAlmostEqual(pct, 50.0)
            self.assertAlmostEqual(sw_total, 8.0)
            self.assertAlmostEqual(sw_used, 2.0)
            self.assertAlmostEqual(sw_pct, 25.0)
        finally:
            os.unlink(path)

    def test_read_disks_skips_network_and_deduplicates_bind_mounts(self):
        mounts = (
            "/dev/nvme0n1p3 / btrfs rw 0 0\n"
            "/dev/nvme0n1p3 /home btrfs rw 0 0\n"
            "192.0.2.10:/export /mnt/nas nfs4 rw 0 0\n"
            "//server/share /mnt/smb cifs rw 0 0\n"
            "sshfs#user@host:/ /mnt/ssh fuse.sshfs rw 0 0\n"
            "tmpfs /tmp tmpfs rw 0 0\n"
        )
        fake_statvfs = mock.Mock(f_frsize=4096, f_blocks=1000000, f_bfree=600000, f_bavail=600000)
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write(mounts)
            path = f.name
        try:
            with mock.patch("os.statvfs", return_value=fake_statvfs) as mock_svfs:
                disks = data.read_disks(path)
                self.assertEqual(len(disks), 1)
                self.assertEqual(disks[0]["mount"], "/")
                self.assertEqual(disks[0]["device"], "nvme0n1p3")
                # Must only call statvfs on local block device, never on nfs/cifs/sshfs
                mock_svfs.assert_called_once_with("/")
        finally:
            os.unlink(path)

    def test_read_disk_io_only_counts_whole_disks(self):
        diskstats = (
            "   8       0 sda 10 0 100 0 5 0 200 0 0 0 0\n"
            "   8       1 sda1 10 0 100 0 5 0 200 0 0 0 0\n"
            " 259       0 nvme0n1 20 0 400 0 10 0 600 0 0 0 0\n"
            " 259       1 nvme0n1p1 20 0 400 0 10 0 600 0 0 0 0\n"
            " 251       0 zram0 5 0 50 0 5 0 50 0 0 0 0\n"
            "   7       0 loop0 5 0 50 0 0 0 0 0 0 0 0\n"
        )
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write(diskstats)
            path = f.name
        try:
            r_bytes, w_bytes = data.read_disk_io(path)
            self.assertEqual(r_bytes, (100 + 400) * 512)
            self.assertEqual(w_bytes, (200 + 600) * 512)
        finally:
            os.unlink(path)

    def test_read_disk_temp_nvme(self):
        with tempfile.TemporaryDirectory() as tmp:
            hdir = os.path.join(tmp, "hwmon0")
            os.makedirs(hdir)
            with open(os.path.join(hdir, "name"), "w") as f:
                f.write("nvme\n")
            with open(os.path.join(hdir, "temp1_label"), "w") as f:
                f.write("Composite\n")
            with open(os.path.join(hdir, "temp1_input"), "w") as f:
                f.write("38500\n")
            self.assertAlmostEqual(data.read_disk_temp(hwmon_root=tmp), 38.5)

    def test_read_battery_skips_peripheral_device_battery(self):
        with tempfile.TemporaryDirectory() as tmp:
            # Peripheral wireless mouse battery -> must be ignored
            mouse = os.path.join(tmp, "hidpp_battery_0")
            os.makedirs(mouse)
            with open(os.path.join(mouse, "type"), "w") as f:
                f.write("Battery\n")
            with open(os.path.join(mouse, "scope"), "w") as f:
                f.write("Device\n")
            with open(os.path.join(mouse, "capacity"), "w") as f:
                f.write("90\n")

            # Real laptop battery
            bat = os.path.join(tmp, "BAT0")
            os.makedirs(bat)
            with open(os.path.join(bat, "type"), "w") as f:
                f.write("Battery\n")
            with open(os.path.join(bat, "status"), "w") as f:
                f.write("Discharging\n")
            with open(os.path.join(bat, "capacity"), "w") as f:
                f.write("65\n")
            with open(os.path.join(bat, "energy_now"), "w") as f:
                f.write("30000000\n")  # 30 Wh
            with open(os.path.join(bat, "energy_full"), "w") as f:
                f.write("50000000\n")  # 50 Wh
            with open(os.path.join(bat, "power_now"), "w") as f:
                f.write("15000000\n")  # 15 W -> 2h = 120 min

            res = data.read_battery(power_supply_root=tmp)
            self.assertTrue(res["present"])
            self.assertEqual(res["name"], "BAT0")
            self.assertEqual(res["pct"], 65.0)
            self.assertEqual(res["status"], "Discharging")
            self.assertAlmostEqual(res["power_w"], 15.0)
            self.assertEqual(res["time_remaining_min"], 120)

    def test_read_drm_amd_gpu_power_fan_and_skip_pci_lookup(self):
        with tempfile.TemporaryDirectory() as tmp:
            card_dev = os.path.join(tmp, "card0", "device")
            hwmon = os.path.join(card_dev, "hwmon", "hwmon1")
            os.makedirs(hwmon)
            with open(os.path.join(card_dev, "vendor"), "w") as f:
                f.write("0x1002\n")
            with open(os.path.join(card_dev, "device"), "w") as f:
                f.write("0x744c\n")
            with open(os.path.join(card_dev, "gpu_busy_percent"), "w") as f:
                f.write("42\n")
            with open(os.path.join(card_dev, "mem_info_vram_used"), "w") as f:
                f.write(str(4 * 1024 ** 3))
            with open(os.path.join(card_dev, "mem_info_vram_total"), "w") as f:
                f.write(str(16 * 1024 ** 3))
            with open(os.path.join(hwmon, "temp1_label"), "w") as f:
                f.write("edge\n")
            with open(os.path.join(hwmon, "temp1_input"), "w") as f:
                f.write("61000\n")
            with open(os.path.join(hwmon, "power1_average"), "w") as f:
                f.write("185500000\n")  # 185.5 W
            with open(os.path.join(hwmon, "fan1_input"), "w") as f:
                f.write("1450\n")
            with open(os.path.join(hwmon, "pwm1"), "w") as f:
                f.write("128\n")

            pci_ids = os.path.join(tmp, "pci.ids")
            with open(pci_ids, "w") as f:
                f.write("1002  Advanced Micro Devices, Inc.\n\t744c  Radeon RX 7900 XTX\n")

            gpus_full = data.read_drm_gpus(drm_root=tmp, pci_ids_paths=(pci_ids,), skip_pci_lookup=False)
            self.assertEqual(len(gpus_full), 1)
            g = gpus_full[0]
            self.assertEqual(g["vendor"], "amd")
            self.assertEqual(g["name"], "AMD Radeon RX 7900 XTX")
            self.assertAlmostEqual(g["usage"], 42.0)
            self.assertAlmostEqual(g["temp"], 61.0)
            self.assertAlmostEqual(g["power_w"], 185.5)
            self.assertEqual(g["fan_rpm"], 1450)
            self.assertEqual(g["fan_pct"], 50)
            self.assertAlmostEqual(g["vram_pct"], 25.0)

            gpus_fast = data.read_drm_gpus(drm_root=tmp, pci_ids_paths=(pci_ids,), skip_pci_lookup=True)
            self.assertEqual(gpus_fast[0]["name"], "")

    def test_read_nvidia_gpus_handles_na_power(self):
        fake_proc = mock.Mock(
            returncode=0,
            stdout="0, 27, 54.5, 2048, 8192, [N/A], 35, NVIDIA GeForce RTX 4060\n",
        )
        with mock.patch("os.path.isfile", return_value=True), mock.patch("os.access", return_value=True), mock.patch(
            "subprocess.run", return_value=fake_proc
        ):
            gpus = data.read_nvidia_gpus()
            self.assertEqual(len(gpus), 1)
            self.assertEqual(gpus[0]["name"], "NVIDIA GeForce RTX 4060")
            self.assertIsNone(gpus[0]["power_w"])
            self.assertEqual(gpus[0]["fan_pct"], 35)
            self.assertAlmostEqual(gpus[0]["vram_pct"], 25.0)


if __name__ == "__main__":
    unittest.main()
