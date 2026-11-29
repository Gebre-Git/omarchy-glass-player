"""Exercise the production QML list with native Quickshell on a private bus."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import Future
from contextlib import contextmanager

import dbus
from dbus.mainloop.glib import DBusGMainLoop
import dbus.service
from gi.repository import GLib

ROOT = Path(__file__).resolve().parents[1]
BASE = "org.mpris.MediaPlayer2"
PLAYER = f"{BASE}.Player"
PROPERTIES = "org.freedesktop.DBus.Properties"
FIRST, SECOND = f"{BASE}.First", f"{BASE}.Second"


class Fixture(dbus.service.Object):
    def __init__(self, name, with_measurements):
        # Each player needs its own connection because they share an object path.
        self.bus = dbus.SessionBus(private=True)
        self.bus.set_exit_on_disconnect(False)
        bus_name = dbus.service.BusName(name, bus=self.bus, do_not_queue=True)
        super().__init__(bus_name, "/org/mpris/MediaPlayer2")
        self.app = {"Identity": "Shared name", "DesktopEntry": "fixture"}
        self.player = {
            "PlaybackStatus": "Paused",
            "CanControl": True,
            "CanPlay": True,
            "CanPause": True,
            "CanGoNext": False,
            "CanGoPrevious": False,
            "CanSeek": with_measurements,
            "Rate": 1.0,
            "Metadata": self.metadata("Track one" if with_measurements else "Track two"),
        }
        if with_measurements:
            self.player.update(Position=dbus.Int64(0), Volume=0.0)
            self.player["Metadata"]["mpris:length"] = dbus.Int64(60_000_000)

    @staticmethod
    def metadata(title):
        return dbus.Dictionary(
            {"mpris:trackid": dbus.ObjectPath("/test/track"), "xesam:title": title},
            signature="sv",
        )

    @dbus.service.method(PROPERTIES, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface):
        return self.app if interface == BASE else self.player

    @dbus.service.method(PROPERTIES, in_signature="ss", out_signature="v")
    def Get(self, interface, property_name):
        values = self.GetAll(interface)
        if property_name not in values:
            raise dbus.exceptions.DBusException(
                name="org.freedesktop.DBus.Error.UnknownProperty"
            )
        return values[property_name]

    @dbus.service.signal(PROPERTIES, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, invalidated):
        pass

    def update(self):
        changed = {
            "PlaybackStatus": "Playing",
            "Metadata": self.metadata("<b>Updated title</b>"),
            "CanGoNext": True,
        }
        self.player.update(changed)
        self.PropertiesChanged(PLAYER, changed, [])

    def close(self):
        self.bus.close()


def on_bus(function, *args):
    """Mutate fixture state on the same loop that answers property requests."""
    result = Future()

    def invoke():
        try:
            result.set_result(function(*args))
        except Exception as error:
            result.set_exception(error)
        return GLib.SOURCE_REMOVE

    GLib.idle_add(invoke)
    return result.result(timeout=3)


def wait_for(config, description, matches):
    deadline = time.monotonic() + 6
    output = ""
    while time.monotonic() < deadline:
        call = subprocess.run(
            ["qs", "ipc", "-p", str(config), "call", "discoveryTest", "snapshot"],
            capture_output=True, text=True, timeout=3,
        )
        output = call.stdout.strip() or call.stderr.strip()
        try:
            state = json.loads(output)
        except json.JSONDecodeError:
            time.sleep(0.08)
            continue
        if matches(state):
            print(f"PASS: {description}", flush=True)
            return
        time.sleep(0.08)
    raise AssertionError(f"{description}: last snapshot was {output}")


def main():
    DBusGMainLoop(set_as_default=True)
    loop = GLib.MainLoop()
    thread = threading.Thread(target=loop.run, daemon=True)
    thread.start()

    with tempfile.TemporaryDirectory(prefix="glass-player-test-") as tmp:
        stage = Path(tmp)
        shell_path = Path(os.environ.get("OMARCHY_PATH", "/usr/share/omarchy")) / "shell"
        (stage / "Commons").symlink_to(shell_path / "Commons", target_is_directory=True)
        shutil.copy(ROOT / "tests/discovery.qml", stage / "shell.qml")
        (stage / "Ui").symlink_to(shell_path / "Ui", target_is_directory=True)
        for filename in ("qmldir", "PlayerSelection.qml", "PlayerSessions.qml"):
            shutil.copy(ROOT / filename, stage)
        shutil.copytree(ROOT / "i18n", stage / "i18n")
        runtime = stage / "runtime"
        runtime.mkdir(mode=0o700)
        config = stage / "shell.qml"
        os.environ.update(
            QT_QPA_PLATFORM="offscreen", QT_QPA_PLATFORMTHEME="", QT_STYLE_OVERRIDE="Fusion",
            XDG_RUNTIME_DIR=str(runtime), XDG_CONFIG_HOME=str(stage / "config"),
            XDG_CACHE_HOME=str(stage / "cache"), XDG_STATE_HOME=str(stage / "state"),
            WAYLAND_DISPLAY="", HYPRLAND_INSTANCE_SIGNATURE="",
        )

        @contextmanager
        def launch():
            with subprocess.Popen(["qs", "-p", str(config), "--no-color"]) as shell:
                try:
                    yield
                finally:
                    shell.terminate()
                    shell.wait(timeout=3)

        def empty(state):
            return state == {"empty": "No media sessions available", "players": {}}

        def first_paused(state):
            row = state["players"].get(FIRST, {})
            return (
                not state["empty"] and set(state["players"]) == {FIRST}
                and row.get("heading") == "Shared name (Paused)"
                and row.get("trackTitle") == "Track one"
                and row.get("timeline") == "Position: 0.0 s · Duration: 60.0 s · Player volume: 0.0%"
            )

        with launch():
            wait_for(config, "starts empty", empty)
            first = on_bus(Fixture, FIRST, True)
            wait_for(config, "discovers a paused player at position and volume zero", first_paused)

        with launch():
            wait_for(config, "loads a player already on the bus", first_paused)
            second = on_bus(Fixture, SECOND, False)
            wait_for(config, "adds a same-name session while the first is paused", lambda state:
                set(state["players"]) == {FIRST, SECOND}
                and state["players"][FIRST]["heading"] == state["players"][SECOND]["heading"]
                and state["players"][SECOND]["timeline"] ==
                "Position: Unsupported · Duration: Unknown · Player volume: Unsupported")
            on_bus(first.update)
            wait_for(config, "updates playback, title and capability on the same row", lambda state:
                len(state["players"]) == 2
                and state["players"][FIRST]["sameRow"]
                and state["players"][FIRST]["heading"] == "Shared name (Playing)"
                and state["players"][FIRST]["trackTitle"] == "<b>Updated title</b>"
                and state["players"][FIRST]["titleIsPlainText"]
                and state["players"][FIRST]["navigation"].startswith("Next: Reported"))
            on_bus(first.close)
            wait_for(config, "removes only the closed session", lambda state:
                set(state["players"]) == {SECOND})
            on_bus(second.close)
            wait_for(config, "returns to the empty state after the last session closes", empty)

    loop.quit()
    thread.join(timeout=3)


if __name__ == "__main__":
    if sys.argv[1:] == ["--private-bus"]:
        main()
    else:
        os.execvp("dbus-run-session", [
            "dbus-run-session", "--", sys.executable, __file__, "--private-bus",
        ])
