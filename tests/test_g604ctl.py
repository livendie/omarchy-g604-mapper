#!/usr/bin/env python3
"""Tests for g604ctl against a fake busctl that serves a G604-shaped ratbagd.

Run with:  python3 -I tests/test_g604ctl.py
"""

import json
import os
import stat
import subprocess
import sys
import tempfile
import textwrap
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
HELPER = os.path.join(os.path.dirname(HERE), "g604ctl")

FAKE_BUSCTL = textwrap.dedent(r'''
    #!/usr/bin/env python3
    import json, os, sys
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    log = os.environ["FAKE_LOG"]
    with open(log, "a") as fh:
        fh.write(json.dumps(args) + "\n")
    mode = os.environ.get("FAKE_MODE", "ok")
    if mode == "nodaemon":
        sys.stderr.write("Call failed: The name is not activatable\n"); sys.exit(1)
    model = os.environ.get("FAKE_MODEL", "usb:046d:4085:0")
    root = "/org/freedesktop/ratbag1"
    dev = root + "/device/hidraw7"
    def v(t, d): return {"type": t, "data": d}
    def profile(i):
        return {
            "Index": v("u", i), "Name": v("s", ""), "IsActive": v("b", i == 0),
            "Disabled": v("b", i == 4), "IsDirty": v("b", False), "ReportRate": v("u", 1000),
            "Buttons": v("ao", [root + "/button/hidraw7/p%d/b%d" % (i, b) for b in range(13)]),
            "Resolutions": v("ao", [root + "/resolution/hidraw7/p%d/r%d" % (i, r) for r in range(3)]),
        }
    objects = {
        (root, "Manager"): {"APIVersion": v("i", 2), "Devices": v("ao", [dev, root + "/device/hidraw2"])},
        (dev, "Device"): {"Name": v("s", "Logitech G604 "), "Model": v("s", model), "FirmwareVersion": v("s", "1.2"),
                          "Profiles": v("ao", [root + "/profile/hidraw7/p%d" % i for i in range(5)])},
        (root + "/device/hidraw2", "Device"): {"Name": v("s", "Logitech K400 Plus"), "Model": v("s", "usb:046d:404d:0"),
                                               "FirmwareVersion": v("s", ""), "Profiles": v("ao", [])},
    }
    if os.environ.get("FAKE_BOTH"):
        bt = root + "/device/hidraw9"
        objects[(root, "Manager")] = {"APIVersion": v("i", 2), "Devices": v("ao", [dev, bt])}
        objects[(bt, "Device")] = {"Name": v("s", "G604 LIGHTSPEED"), "Model": v("s", "bluetooth:046d:b024:0"),
                                   "FirmwareVersion": v("s", ""), "Profiles": v("ao", [])}
    if args[0] == "call" and args[3] == "org.freedesktop.DBus.Properties":
        path, iface = args[2], args[6].rsplit(".", 1)[1]
        if iface == "Profile":
            props = profile(int(path.rsplit("p", 1)[1]))
        elif iface == "Button":
            b = int(path.rsplit("b", 1)[1])
            mapping = [4, v("a(uu)", [[1, 29], [1, 46], [2, 46], [2, 29]])] if b == 3 else [1, v("u", b + 1)]
            props = {"Index": v("u", b), "Mapping": v("(uv)", mapping), "ActionTypes": v("au", [0, 1, 2, 4])}
        elif iface == "Resolution":
            r = int(path.rsplit("r", 1)[1])
            props = {"Index": v("u", r), "Resolution": v("v", v("(uu)", [800 * (r + 1), 800 * (r + 1)])),
                     "IsActive": v("b", r == 1), "IsDefault": v("b", r == 1), "IsDisabled": v("b", False)}
        else:
            props = objects[(path, iface)]
        print(json.dumps({"type": "a{sv}", "data": [props]}))
    elif args[0] == "call" and args[-1] in ("Commit", "SetActive"):
        print(json.dumps({"type": "u", "data": [0]}))
    elif args[0] == "set-property":
        pass
    else:
        sys.stderr.write("unexpected " + " ".join(args)); sys.exit(1)
''').lstrip()


class G604CtlTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        fake = os.path.join(self.tmp.name, "busctl")
        with open(fake, "w") as fh:
            fh.write(FAKE_BUSCTL)
        os.chmod(fake, os.stat(fake).st_mode | stat.S_IXUSR)
        self.log = os.path.join(self.tmp.name, "calls.log")
        self.env = dict(os.environ, PATH=self.tmp.name + os.pathsep + os.environ.get("PATH", ""), FAKE_LOG=self.log)

    def tearDown(self):
        self.tmp.cleanup()

    def run_helper(self, *args, **env):
        e = dict(self.env, **env)
        proc = subprocess.run([sys.executable, "-I", HELPER, *args], capture_output=True, text=True, env=e, timeout=60)
        return proc.returncode, json.loads(proc.stdout)

    def calls(self):
        if not os.path.exists(self.log):
            return []
        with open(self.log) as fh:
            return [json.loads(line) for line in fh]

    def test_snapshot_reads_g604_only(self):
        code, reply = self.run_helper("snapshot")
        self.assertEqual(code, 0)
        self.assertEqual(reply["status"], "ok")
        dev = reply["device"]
        self.assertEqual(dev["name"], "Logitech G604")
        self.assertEqual(dev["connection"], "receiver")
        self.assertEqual(len(dev["profiles"]), 5)
        p0 = dev["profiles"][0]
        self.assertTrue(p0["active"])
        self.assertEqual(len(p0["buttons"]), 13)
        self.assertEqual(p0["buttons"][3]["mapping"], {"type": 4, "value": [[1, 29], [1, 46], [2, 46], [2, 29]]})
        self.assertEqual(p0["buttons"][0]["mapping"], {"type": 1, "value": 1})
        self.assertEqual([r["dpi"] for r in p0["resolutions"]], [800, 1600, 2400])
        self.assertTrue(dev["profiles"][4]["disabled"])

    def test_bluetooth_link_detected(self):
        _, reply = self.run_helper("probe", FAKE_MODEL="bluetooth:046d:b024:0")
        self.assertEqual(reply["device"]["connection"], "bluetooth")

    def test_bluetooth_preferred_over_lingering_receiver_entry(self):
        _, reply = self.run_helper("probe", FAKE_BOTH="1")
        self.assertEqual(reply["device"]["connection"], "bluetooth")
        self.assertTrue(reply["device"]["path"].endswith("hidraw9"))

    def test_missing_daemon(self):
        code, reply = self.run_helper("snapshot", FAKE_MODE="nodaemon")
        self.assertEqual(code, 0)
        self.assertEqual(reply["status"], "no-daemon")

    def test_apply_writes_then_commits(self):
        changes = [
            {"path": "/org/freedesktop/ratbag1/button/hidraw7/p0/b3", "type": 4, "value": [[1, 125], [1, 17], [2, 17], [2, 125]]},
            {"path": "/org/freedesktop/ratbag1/button/hidraw7/p0/b4", "type": 1, "value": 4},
            {"path": "/org/freedesktop/ratbag1/button/hidraw7/p0/b5", "type": 0, "value": 0},
        ]
        code, reply = self.run_helper("apply", "/org/freedesktop/ratbag1/device/hidraw7", json.dumps(changes))
        self.assertEqual(code, 0, reply)
        self.assertTrue(reply["ok"])
        everything = self.calls()
        first_write = next(i for i, c in enumerate(everything) if c[0] == "set-property")
        self.assertTrue(any(c[-1].endswith(".Profile") for c in everything[:first_write]), "targets are checked before writing")
        calls = everything[first_write:]
        self.assertEqual(calls[0][:5], ["set-property", "org.freedesktop.ratbag1", changes[0]["path"], "org.freedesktop.ratbag1.Button", "Mapping"])
        self.assertEqual(calls[0][5:], ["(uv)", "4", "a(uu)", "4", "1", "125", "1", "17", "2", "17", "2", "125"])
        self.assertEqual(calls[1][5:], ["(uv)", "1", "u", "4"])
        self.assertEqual(calls[2][5:], ["(uv)", "0", "u", "0"])
        self.assertEqual(calls[-1][-1], "Commit")

    def test_apply_rejects_bad_input_before_touching_the_bus(self):
        bad = [
            ("/org/freedesktop/ratbag1/device/hidraw7", '[{"path":"/org/freedesktop/ratbag1/button/x;rm -rf ~","type":1,"value":4}]'),
            ("/org/freedesktop/ratbag1/device/../x", '[{"path":"/org/freedesktop/ratbag1/button/hidraw7/p0/b1","type":1,"value":4}]'),
            ("/org/freedesktop/ratbag1/device/hidraw7", '[{"path":"/org/freedesktop/ratbag1/button/hidraw7/p0/b1","type":9,"value":4}]'),
            ("/org/freedesktop/ratbag1/device/hidraw7", '[{"path":"/org/freedesktop/ratbag1/button/hidraw7/p0/b1","type":4,"value":[[7,1]]}]'),
            ("/org/freedesktop/ratbag1/device/hidraw7", '[{"path":"/org/freedesktop/ratbag1/button/hidraw7/p0/b1","type":1,"value":-1}]'),
            ("/org/freedesktop/ratbag1/device/hidraw7", "not json"),
        ]
        for device, changes in bad:
            code, reply = self.run_helper("apply", device, changes)
            self.assertEqual(code, 2, (device, changes))
            self.assertEqual(reply["status"], "invalid")
        self.assertEqual(self.calls(), [])

    def test_apply_refuses_buttons_of_another_device(self):
        # A staged edit resolved against a different mouse must not be written.
        changes = [{"path": "/org/freedesktop/ratbag1/button/hidraw9/p0/b4", "type": 1, "value": 4}]
        code, reply = self.run_helper("apply", "/org/freedesktop/ratbag1/device/hidraw7", json.dumps(changes))
        self.assertEqual(code, 0)
        self.assertFalse(reply["ok"])
        self.assertEqual(reply["status"], "target-changed")
        self.assertFalse(any(c[0] == "set-property" or c[-1] == "Commit" for c in self.calls()))

    def test_apply_refuses_mixed_targets(self):
        changes = [
            {"path": "/org/freedesktop/ratbag1/button/hidraw7/p0/b4", "type": 1, "value": 4},
            {"path": "/org/freedesktop/ratbag1/button/hidraw7/p9/b4", "type": 1, "value": 4},
        ]
        _, reply = self.run_helper("apply", "/org/freedesktop/ratbag1/device/hidraw7", json.dumps(changes))
        self.assertEqual(reply["status"], "target-changed")
        self.assertFalse(any(c[0] == "set-property" for c in self.calls()))

    def test_activate_refuses_profile_of_another_device(self):
        _, reply = self.run_helper("activate-profile", "/org/freedesktop/ratbag1/device/hidraw7",
                                   "/org/freedesktop/ratbag1/profile/hidraw9/p2")
        self.assertEqual(reply["status"], "target-changed")
        self.assertFalse(any(c[-1] in ("SetActive", "Commit") for c in self.calls()))

    def test_activate_profile(self):
        code, reply = self.run_helper("activate-profile", "/org/freedesktop/ratbag1/device/hidraw7",
                                      "/org/freedesktop/ratbag1/profile/hidraw7/p2")
        self.assertEqual(code, 0)
        self.assertTrue(reply["ok"])
        self.assertEqual([c[-1] for c in self.calls() if c[-1] in ("SetActive", "Commit")], ["SetActive", "Commit"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
