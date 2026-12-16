"""Exercise the real standalone installer in private XDG directories."""

import os
from pathlib import Path
import subprocess
import tempfile
import unittest


INSTALL = Path(__file__).resolve().parents[1] / "standalone/install"
NAME = "omarchy-glass-player"


class InstallerTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.data = self.home / "data"
        self.app = self.data / NAME
        self.command = self.home / ".local/bin" / NAME
        self.desktop = self.data / "applications/io.github.gebre-git.glass-player.desktop"
        self.receipt = self.app / "installed-files"
        self.prefs = self.home / "config" / NAME / "appearance.ini"
        self.prefs.parent.mkdir(parents=True)
        self.prefs.write_text("transparency=73\n")
        self.outside = self.home / "other"
        self.outside.mkdir()
        self.env = dict(os.environ, HOME=str(self.home), XDG_DATA_HOME=str(self.data),
                        XDG_CONFIG_HOME=str(self.home / "config"), XDG_RUNTIME_DIR=str(self.home))
        # Keep dependency checks and instance discovery independent of the desktop.
        for tool, body in (("qs", "echo '[]'"), ("qtpaths6", 'echo "$HOME/qml"')):
            stub = self.home / tool
            stub.write_text("#!/bin/sh\n" + body + "\n")
            stub.chmod(0o755)
        for module in ("QtQuick/Controls", "QtQuick/Effects", "QtQuick/Shapes", "QtCore",
                       "Quickshell/Services/Mpris", "Quickshell/Services/Pipewire"):
            directory = self.home / "qml" / module
            directory.mkdir(parents=True)
            (directory / "qmldir").touch()
        self.env["PATH"] = str(self.home) + os.pathsep + os.environ["PATH"]

    def invoke(self, *args, reject=False):
        result = subprocess.run(args, env=self.env, capture_output=True, text=True, timeout=15)
        self.assertEqual(result.returncode != 0, reject, result.stdout + result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        self.assertEqual(self.prefs.read_text(), "transparency=73\n")

    def test_install_update_remove(self):
        self.invoke(INSTALL)
        user_file = self.app / "platform/notes"
        user_file.write_text("keep")
        shell = self.app / "shell.qml"
        shell.write_text("old")
        self.invoke(INSTALL)
        self.assertEqual(shell.read_bytes(), INSTALL.with_name("shell.qml").read_bytes())
        self.assertTrue(self.desktop.is_file())
        self.invoke(self.command, "--uninstall")
        self.assertEqual(user_file.read_text(), "keep")
        for path in (shell, self.receipt, self.command, self.desktop, self.app / "uninstall"):
            self.assertFalse(path.exists())

    def test_redirected_new_install(self):
        for directory in (self.app, self.app / "platform", self.app / "i18n",
                          self.command.parent, self.desktop.parent):
            with self.subTest(directory=directory):
                directory.parent.mkdir(parents=True, exist_ok=True)
                directory.symlink_to(self.outside)
                self.invoke(INSTALL, reject=True)
                self.assertEqual(list(self.outside.iterdir()), [])
                self.assertFalse(self.receipt.exists())
                directory.unlink()

    def test_dangling_root(self):
        self.data.mkdir()
        self.app.symlink_to(self.outside / "missing")
        self.invoke(INSTALL, reject=True)
        self.assertFalse((self.outside / "missing").exists())

    def test_launcher_rejects_redirect_before_running_uninstaller(self):
        self.invoke(INSTALL)
        self.app.rename(self.data / "saved")
        self.app.symlink_to(self.outside)
        replacement = self.outside / "uninstall"
        replacement.write_text('#!/bin/sh\ntouch "$HOME/unexpected"\nexit 1\n')
        replacement.chmod(0o755)
        self.invoke(self.command, "--uninstall", reject=True)
        self.assertFalse((self.home / "unexpected").exists())

    def test_redirected_update_and_remove(self):
        self.invoke(INSTALL)
        for directory in (self.app, self.app / "platform", self.app / "i18n",
                          self.command.parent, self.desktop.parent):
            with self.subTest(directory=directory):
                moved = self.outside / directory.name
                directory.rename(moved)
                directory.symlink_to(moved)
                self.assert_rejected()
                directory.unlink()
                moved.rename(directory)

    def assert_rejected(self):
        before = self.snapshot()
        self.invoke(INSTALL, reject=True)
        self.invoke(INSTALL, "--remove", reject=True)
        self.invoke(self.command, "--uninstall", reject=True)
        self.assertEqual(self.snapshot(), before)

    def snapshot(self):
        return {p.relative_to(self.home): (p.lstat().st_ino, p.read_bytes())
                for p in self.home.rglob("*") if p.is_file()}

    def test_symlinked_files(self):
        self.invoke(INSTALL)
        for path in (self.receipt, self.app / "shell.qml", self.app / "uninstall"):
            with self.subTest(path=path):
                moved = self.outside / path.name
                path.rename(moved)
                path.symlink_to(moved)
                self.assert_rejected()
                path.unlink()
                moved.rename(path)

    def test_update_before_bundled_license(self):
        self.invoke(INSTALL)
        (self.app / "LICENSE").unlink()
        self.receipt.write_text(self.receipt.read_text().replace("LICENSE\n", ""))
        self.invoke(INSTALL)
        self.assertTrue((self.app / "LICENSE").is_file())
        self.invoke(self.command, "--uninstall")
        self.assertFalse(self.app.exists())

    def test_invalid_or_missing_receipt(self):
        self.invoke(INSTALL)
        original = self.receipt.read_bytes()
        for content in (b"", b"shell.qml\n", original + b"shell.qml\n", b"\xff", None):
            with self.subTest(content=content):
                if content is None:
                    self.receipt.unlink()
                else:
                    self.receipt.write_bytes(content)
                self.assert_rejected()

    def test_receipt_is_not_authority_to_delete_user_files(self):
        self.invoke(INSTALL)
        original = self.receipt.read_text()
        for name in ("notes", "platform/notes", "i18n/other.json", "other.qml",
                     "../notes", "/tmp/notes", "./shell.qml", "platform//Theme.qml", ""):
            with self.subTest(name=name):
                if name in ("notes", "platform/notes", "i18n/other.json", "other.qml"):
                    (self.app / name).write_text("keep")
                self.receipt.write_text(original + name + "\n")
                self.assert_rejected()


if __name__ == "__main__":
    unittest.main()
