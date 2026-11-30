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
CHROMIUM_A, CHROMIUM_B = f"{BASE}.chromium.Alpha", f"{BASE}.chromium.Beta"
TELEGRAM, LATE = f"{BASE}.TelegramDesktop", f"{BASE}.Late"


class Fixture(dbus.service.Object):
    def __init__(self, name, with_measurements, status="Paused", identity="Shared name"):
        # Each player needs its own connection because they share an object path.
        self.bus = dbus.SessionBus(private=True)
        self.bus.set_exit_on_disconnect(False)
        self.commands = []
        self.bus.add_message_filter(self.record_command)
        bus_name = dbus.service.BusName(name, bus=self.bus, do_not_queue=True)
        super().__init__(bus_name, "/org/mpris/MediaPlayer2")
        self.app = {"Identity": identity, "DesktopEntry": "fixture"}
        self.player = {
            "PlaybackStatus": status,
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

    def record_command(self, connection, message):
        if message.get_type() == dbus.lowlevel.MESSAGE_TYPE_METHOD_CALL:
            interface = message.get_interface()
            member = message.get_member()
            if interface in (BASE, PLAYER) or (interface == PROPERTIES and member == "Set"):
                self.commands.append(member)
        return dbus.lowlevel.HANDLER_RESULT_NOT_YET_HANDLED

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

    def change(self, changed):
        self.player.update(changed)
        self.PropertiesChanged(PLAYER, changed, [])

    def update(self):
        self.change({
            "PlaybackStatus": "Playing",
            "Metadata": self.metadata("<b>Updated title</b>"),
            "CanGoNext": True,
        })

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


def shell_call(config, method, *args):
    return subprocess.run(
        ["qs", "ipc", "-p", str(config), "call", "discoveryTest", method, *args],
        capture_output=True, text=True, timeout=3,
    )


def wait_for(config, description, matches):
    deadline = time.monotonic() + 6
    output = ""
    while time.monotonic() < deadline:
        call = shell_call(config, "snapshot")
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


def verify_discovery(config, launch):
    def empty(state):
        return state["empty"] == "No media sessions available" and not state["players"]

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


def verify_automatic_selection(config, launch):
    first = on_bus(Fixture, CHROMIUM_A, True, "Playing", "Chromium")
    second = on_bus(Fixture, CHROMIUM_B, True, "Playing", "Chromium")
    with launch():
        wait_for(config, "startup ties between playing Chromium sessions use the D-Bus name", lambda state:
            set(state["players"]) == {CHROMIUM_A, CHROMIUM_B}
            and state["automatic"] and state["summary"] == "Auto follows Chromium"
            and state["selectedId"] == CHROMIUM_A and state["players"][CHROMIUM_A]["selected"]
            and not state["players"][CHROMIUM_B]["selected"])
        telegram = on_bus(Fixture, TELEGRAM, True, "Paused", "Telegram Desktop")
        wait_for(config, "a newly discovered paused session keeps the current choice", lambda state:
            TELEGRAM in state["players"] and state["selectedId"] == CHROMIUM_A)

        assert shell_call(config, "showPopup", "false").stdout.strip() == "false"
        on_bus(telegram.change, {"PlaybackStatus": "Playing"})
        wait_for(config, "Auto follows a playback start while the popup is closed", lambda state:
            not state["popupOpen"] and state["selectedId"] == TELEGRAM)
        assert shell_call(config, "showPopup", "true").stdout.strip() == "true"
        wait_for(config, "reopening the popup preserves the background choice", lambda state:
            state["summary"] == "Auto follows Telegram Desktop"
            and state["players"][TELEGRAM]["selected"])

        on_bus(telegram.change, {"PlaybackStatus": "Paused"})
        wait_for(config, "pausing the selected player keeps it selected", lambda state:
            state["selectedId"] == TELEGRAM
            and state["players"][TELEGRAM]["heading"] == "Telegram Desktop (Paused)")
        on_bus(first.change, {
            "Metadata": Fixture.metadata("Different title"),
            "Volume": 0.5,
            "Position": dbus.Int64(3_000_000),
        })
        wait_for(config, "unselected metadata and measurements never steal selection", lambda state:
            state["selectedId"] == TELEGRAM
            and state["players"][CHROMIUM_A]["trackTitle"] == "Different title"
            and state["players"][CHROMIUM_A]["timeline"].endswith("Player volume: 50.0%"))

        # Allow the initial asynchronous discovery window to finish.
        time.sleep(0.3)
        late = on_bus(Fixture, LATE, True, "Playing", "Late player")
        wait_for(config, "a newly discovered player already playing takes over", lambda state:
            state["selectedId"] == LATE and state["players"][LATE]["selected"])
        for player in (first, second, telegram, late):
            on_bus(player.close)


def verify_manual_selection(config, launch):
    first = on_bus(Fixture, CHROMIUM_A, True, "Paused", "Chromium")
    second = on_bus(Fixture, CHROMIUM_B, True, "Paused", "Chromium")
    telegram = on_bus(Fixture, TELEGRAM, True, "Paused", "Telegram Desktop")
    with launch():
        wait_for(config, "manual scenario starts with three sessions", lambda state:
            set(state["players"]) == {CHROMIUM_A, CHROMIUM_B, TELEGRAM})
        assert shell_call(config, "choose", CHROMIUM_B).stdout.strip() == "true"

        def pinned(state):
            return (not state["automatic"] and state["selectedId"] == CHROMIUM_B
                    and state["summary"] == "Pinned Chromium"
                    and state["players"][CHROMIUM_B]["selected"])

        wait_for(config, "pins the exact duplicate-name row", lambda state:
            pinned(state) and not state["players"][CHROMIUM_A]["selected"])
        on_bus(first.change, {"PlaybackStatus": "Playing"})
        on_bus(telegram.change, {"PlaybackStatus": "Playing"})
        wait_for(config, "other sessions can start without breaking the pin", lambda state:
            pinned(state) and state["players"][CHROMIUM_A]["heading"] == "Chromium (Playing)"
            and state["players"][TELEGRAM]["heading"] == "Telegram Desktop (Playing)")

        on_bus(first.close)
        wait_for(config, "closing an unselected player preserves the pin", lambda state:
            pinned(state) and CHROMIUM_A not in state["players"])
        on_bus(telegram.change, {"PlaybackStatus": "Paused"})
        wait_for(config, "another player's pause leaves the pin intact", lambda state:
            pinned(state) and state["players"][TELEGRAM]["heading"] == "Telegram Desktop (Paused)")
        assert shell_call(config, "choose", "").stdout.strip() == "true"
        wait_for(config, "returning to Auto uses the observed start even after a pause", lambda state:
            state["automatic"] and state["selectedId"] == TELEGRAM
            and state["summary"] == "Auto follows Telegram Desktop")

        assert shell_call(config, "choose", CHROMIUM_B).stdout.strip() == "true"
        on_bus(telegram.change, {"PlaybackStatus": "Playing"})
        wait_for(config, "Telegram resumes with the Chromium pin intact", lambda state:
            pinned(state) and state["players"][TELEGRAM]["heading"] == "Telegram Desktop (Playing)")
        late = on_bus(Fixture, LATE, True, "Playing", "Late player")
        wait_for(config, "a discovered playing session leaves the pin intact", lambda state:
            pinned(state) and LATE in state["players"])
        on_bus(late.change, {"PlaybackStatus": "Paused"})
        wait_for(config, "newly discovered player pauses before recovery", lambda state:
            pinned(state) and state["players"][LATE]["heading"] == "Late player (Paused)")
        on_bus(second.close)
        wait_for(config, "closing the pinned player returns to Auto and prefers a playing player", lambda state:
            state["automatic"] and state["selectedId"] == TELEGRAM and CHROMIUM_B not in state["players"])

        restarted = on_bus(Fixture, CHROMIUM_B, True, "Paused", "Chromium")
        wait_for(config, "reusing a D-Bus name does not restore a lost pin", lambda state:
            state["automatic"] and state["selectedId"] == TELEGRAM
            and not state["players"].get(CHROMIUM_B, {}).get("selected", True))
        on_bus(telegram.close)
        wait_for(config, "closing the Auto selection falls back in D-Bus name order", lambda state:
            set(state["players"]) == {CHROMIUM_B, LATE}
            and state["automatic"] and state["selectedId"] == LATE)
        on_bus(late.close)
        wait_for(config, "uses the sole remaining session", lambda state:
            state["automatic"] and state["selectedId"] == CHROMIUM_B)
        on_bus(restarted.close)
        wait_for(config, "clears selection and returns to the empty state", lambda state:
            state["automatic"] and state["selectedId"] == ""
            and state["summary"] == "Auto · No selected player"
            and state["empty"] == "No media sessions available" and not state["players"])

    commands = on_bus(lambda: [
        command for player in (first, second, telegram, late, restarted)
        for command in player.commands
    ])
    assert not commands, f"selection sent MPRIS commands: {commands}"
    print("PASS: row and Auto selections send zero MPRIS commands", flush=True)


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
        shutil.copytree(shell_path / "Ui", stage / "Ui")
        shutil.copy(ROOT / "tests/KeyboardPanel.qml", stage / "Ui")
        for filename in ("qmldir", "BarWidget.qml", "PlayerPopup.qml",
                         "PlayerSelection.qml", "PlayerSessions.qml", "NowPlaying.qml"):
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

        verify_discovery(config, launch)
        verify_automatic_selection(config, launch)
        verify_manual_selection(config, launch)

    loop.quit()
    thread.join(timeout=3)


if __name__ == "__main__":
    if sys.argv[1:] == ["--private-bus"]:
        main()
    else:
        os.execvp("dbus-run-session", [
            "dbus-run-session", "--", sys.executable, __file__, "--private-bus",
        ])
