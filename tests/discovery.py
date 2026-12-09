"""Exercise the production QML list with native Quickshell on a private bus."""

import base64
import errno
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
import time
import zlib
from collections import Counter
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
        self.name = name
        self.commands = []
        self.seeks = []
        self.volume_writes = []
        self.volume_response = "accept"
        self.seek_response = "round"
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
                self.commands.append((self.name, member))
        return dbus.lowlevel.HANDLER_RESULT_NOT_YET_HANDLED

    @staticmethod
    def metadata(title, *, artist="", art="", duration=None):
        metadata = dbus.Dictionary(
            {"mpris:trackid": dbus.ObjectPath("/test/track"), "xesam:title": title},
            signature="sv",
        )
        if artist:
            metadata["xesam:artist"] = dbus.Array([artist], signature="s")
        if art:
            metadata["mpris:artUrl"] = art
        if duration is not None:
            metadata["mpris:length"] = dbus.Int64(duration)
        return metadata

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

    @dbus.service.method(PROPERTIES, in_signature="ssv", out_signature="")
    def Set(self, interface, property_name, value):
        if interface == PLAYER and property_name == "Volume":
            self.volume_writes.append(float(value))
            if self.volume_response == "ignore":
                return
            actual = round(float(value), 1) if self.volume_response == "round" else float(value)
            self.change({"Volume": dbus.Double(actual)})

    @dbus.service.signal(PROPERTIES, signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, invalidated):
        pass

    def change(self, changed):
        self.player.update(changed)
        self.PropertiesChanged(PLAYER, changed, [])

    # Leave state and metadata unchanged until a test explicitly reports a
    # player update. This makes optimistic UI state detectable.
    @dbus.service.method(PLAYER, in_signature="", out_signature="")
    def Play(self):
        pass

    @dbus.service.method(PLAYER, in_signature="", out_signature="")
    def Pause(self):
        pass

    @dbus.service.method(PLAYER, in_signature="", out_signature="")
    def Previous(self):
        pass

    @dbus.service.method(PLAYER, in_signature="", out_signature="")
    def Next(self):
        pass

    @dbus.service.method(PLAYER, in_signature="x", out_signature="")
    def Seek(self, offset):
        self.apply_seek(int(self.player["Position"]) + int(offset))

    @dbus.service.method(PLAYER, in_signature="ox", out_signature="")
    def SetPosition(self, track, position):
        if track == self.player["Metadata"].get("mpris:trackid"):
            self.apply_seek(int(position))

    def apply_seek(self, target):
        self.seeks.append((self.name, target))
        if self.seek_response != "ignore":
            rounded = round(target / 1_000_000)
            self.player["Position"] = dbus.Int64(rounded * 1_000_000)
            if self.seek_response == "round":
                self.Seeked(self.player["Position"])

    @dbus.service.signal(PLAYER, signature="x")
    def Seeked(self, position):
        pass

    def seek_externally(self, seconds):
        position = dbus.Int64(seconds * 1_000_000)
        self.player["Position"] = position
        self.Seeked(position)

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


def assert_commands(players, *commands):
    expected = Counter(commands)

    def read():
        return Counter(command for player in players for command in player.commands)

    deadline = time.monotonic() + 3
    observed = on_bus(read)
    while observed != expected and not (observed - expected) and time.monotonic() < deadline:
        time.sleep(0.04)
        observed = on_bus(read)
    # Keep listening after the expected call to catch any duplicate dispatch.
    time.sleep(0.1)
    assert on_bus(read) == expected, f"expected {expected}, observed {on_bus(read)}"


def wait_for(config, description, matches, *, method="snapshot"):
    deadline = time.monotonic() + 6
    output = ""
    while time.monotonic() < deadline:
        call = shell_call(config, method)
        output = call.stdout.strip() or call.stderr.strip()
        try:
            state = json.loads(output)
        except json.JSONDecodeError:
            time.sleep(0.08)
            continue
        if matches(state):
            print(f"PASS: {description}", flush=True)
            return state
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


def png(width, height, color):
    def chunk(kind, data):
        checksum = zlib.crc32(kind + data)
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", checksum)

    pixels = (b"\0" + bytes(color) * width) * height
    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(pixels)) + chunk(b"IEND", b"")


def verify_now_playing_metadata(config, launch, stage):
    chromium = on_bus(Fixture, CHROMIUM_A, True, "Paused", "Chromium")
    telegram = on_bus(Fixture, TELEGRAM, True, "Paused", "Telegram Desktop")
    wide = stage / "wide.png"
    wide.write_bytes(png(90, 36, (34, 56, 78)))
    square = "data:image/png;base64," + base64.b64encode(png(24, 24, (12, 60, 80))).decode()
    on_bus(chromium.change, {"Metadata": Fixture.metadata("Video mix", artist="Video channel", art=wide.as_uri())})
    on_bus(telegram.change, {"Metadata": Fixture.metadata("Music file", artist="Track artist", art=square)})

    def wait(description, matches):
        return wait_for(config, description, matches, method="nowPlaying")

    def matches_cover(state, player, title, artist, source, ratio):
        return (state["id"] == player and state["title"] == title
                and state["artist"] == artist and state["source"] == source
                and state["art"]["ready"] and state["art"]["owner"] == player
                and abs(state["art"]["ratio"] - ratio) < 0.02)

    with launch():
        wait_for(config, "both paused metadata fixtures are discovered", lambda state:
            set(state["players"]) == {CHROMIUM_A, TELEGRAM})
        assert shell_call(config, "choose", CHROMIUM_A).stdout.strip() == "true"
        wait("Chromium title, channel and wide artwork share the selected session", lambda state:
             matches_cover(state, CHROMIUM_A, "Video mix", "Video channel", "Chromium", 2.5))
        assert shell_call(config, "choose", TELEGRAM).stdout.strip() == "true"
        wait("pinning another paused session replaces the source, title and square artwork", lambda state:
             matches_cover(state, TELEGRAM, "Music file", "Track artist", "Telegram Desktop", 1))

        on_bus(telegram.change, {"Metadata": Fixture.metadata("<b>New track</b>")})
        wait("a new track clears its predecessor's artist and artwork", lambda state:
             state["id"] == TELEGRAM and state["title"] == "<b>New track</b>"
             and state["titleIsPlainText"] and state["artist"] == ""
             and state["source"] == "Telegram Desktop" and state["art"]["status"] == 0)

        missing = (stage / "missing.png").as_uri()
        on_bus(telegram.change, {"Metadata": Fixture.metadata("", art=missing)})
        wait("a titleless player and failed artwork display fallbacks", lambda state:
             state["id"] == TELEGRAM and state["title"] == "Unknown track title"
             and not state["art"]["ready"] and state["art"]["status"] == 3)

        delayed = stage / "delayed.png"
        os.mkfifo(delayed, mode=0o600)
        on_bus(chromium.change, {"Metadata": Fixture.metadata("Loading cover", art=delayed.as_uri())})
        on_bus(telegram.change, {"Metadata": Fixture.metadata("Updated music", art=square)})
        assert shell_call(config, "choose", CHROMIUM_A).stdout.strip() == "true"
        wait("a pending cover displays the fallback", lambda state:
             state["title"] == "Loading cover" and state["art"]["status"] == 2 and not state["art"]["ready"])
        # No bytes are written before switching. The reader can only complete
        # this request after the selected session has changed.
        deadline = time.monotonic() + 3
        while True:
            try:
                writer = os.open(delayed, os.O_WRONLY | os.O_NONBLOCK)
                break
            except OSError as error:
                if error.errno != errno.ENXIO or time.monotonic() >= deadline:
                    raise
                time.sleep(0.01)
        with os.fdopen(writer, "wb") as cover:
            assert shell_call(config, "choose", TELEGRAM).stdout.strip() == "true"
            wait("switching during a load clears the old cover immediately", lambda state:
                 state["id"] == TELEGRAM and state["title"] == "Updated music"
                 and state["art"]["owner"] != CHROMIUM_A)
            cover.write(wide.read_bytes())
        wait("the late Chromium cover never replaces Telegram's artwork", lambda state:
             matches_cover(state, TELEGRAM, "Updated music", "", "Telegram Desktop", 1))

        on_bus(chromium.change, {"Metadata": Fixture.metadata("Video mix", art=wide.as_uri())})
        assert shell_call(config, "choose", CHROMIUM_A).stdout.strip() == "true"
        on_bus(chromium.close)
        wait("removing the pinned source clears its title and artwork", lambda state:
             state["id"] == TELEGRAM and state["title"] == "Updated music"
             and state["source"] == "Telegram Desktop" and state["art"]["owner"] == TELEGRAM)
        on_bus(telegram.close)
        wait("no player has its own empty state", lambda state:
             state["id"] == "" and state["title"] == "No player available"
             and state["source"] == "" and state["artist"] == "" and state["art"]["status"] == 0)


def verify_now_playing_progress(config, launch):
    chromium = on_bus(Fixture, CHROMIUM_A, True, "Paused", "Chromium")
    telegram = on_bus(Fixture, TELEGRAM, True, "Paused", "Telegram Desktop")
    on_bus(telegram.change, {"Metadata": Fixture.metadata("Zero duration", duration=0)})
    on_bus(telegram.seek_externally, 22)
    on_bus(chromium.change, {"Metadata": Fixture.metadata("Short track", duration=60_000_000)})

    def wait(description, matches):
        return wait_for(config, description, matches, method="nowPlaying")

    with launch():
        wait_for(config, "both timing fixtures are discovered", lambda state:
            set(state["players"]) == {CHROMIUM_A, TELEGRAM})
        assert shell_call(config, "choose", CHROMIUM_A).stdout.strip() == "true"
        wait("position zero has a determinate progress bar", lambda state:
             state["id"] == CHROMIUM_A and state["elapsed"] == 0 and state["progress"] == 0
             and state["time"] == "0:00 / 1:00 · 1:00 remaining")

        assert shell_call(config, "choose", TELEGRAM).stdout.strip() == "true"
        wait("zero duration shows elapsed time alone", lambda state:
             state["id"] == TELEGRAM and state["time"] == "0:22" and state["progress"] is None)
        on_bus(telegram.change, {"Metadata": Fixture.metadata("Missing duration")})
        wait("missing duration also shows elapsed time alone", lambda state:
             state["title"] == "Missing duration" and state["time"] == "0:22"
             and state["progress"] is None)

        on_bus(chromium.change, {
            "Metadata": Fixture.metadata("Long mix", duration=7_205_000_000),
            "Position": dbus.Int64(3_665_000_000),
        })
        assert shell_call(config, "choose", CHROMIUM_A).stdout.strip() == "true"
        wait("an hour-long mix uses h:mm:ss", lambda state:
             state["id"] == CHROMIUM_A and state["title"] == "Long mix"
             and state["time"] == "1:01:05 / 2:00:05 · 59:00 remaining"
             and 0.50 < state["progress"] < 0.52)

        on_bus(chromium.change, {"PlaybackStatus": "Playing"})
        wait("visible elapsed time advances without a new D-Bus position signal", lambda state:
             state["playing"] and state["elapsed"] is not None and state["elapsed"] >= 3666.0)
        on_bus(chromium.change, {
            "Position": dbus.Int64(3_667_000_000),
            "PlaybackStatus": "Paused",
        })
        paused = wait("pause freezes at the player's position", lambda state:
                      not state["playing"] and state["elapsed"] == 3667)
        time.sleep(0.6)
        after_pause = json.loads(shell_call(config, "nowPlaying").stdout)
        assert after_pause["elapsed"] == paused["elapsed"], after_pause
        on_bus(chromium.change, {"PlaybackStatus": "Playing"})
        wait("resume starts advancing again", lambda state:
             state["playing"] and state["elapsed"] is not None and state["elapsed"] > paused["elapsed"] + 0.5)

        on_bus(chromium.seek_externally, 4000)
        wait("external forward seek updates the visible position", lambda state:
             state["elapsed"] is not None and 4000 <= state["elapsed"] < 4002)
        on_bus(chromium.seek_externally, 90)
        wait("external backward seek updates the visible position", lambda state:
             state["elapsed"] is not None and 90 <= state["elapsed"] < 92)

        assert shell_call(config, "showPopup", "false").stdout.strip() == "false"
        wait("a hidden popup has no active elapsed display", lambda state:
             state["elapsed"] is None and state["progress"] is None)
        on_bus(chromium.seek_externally, 690)
        time.sleep(1.2)
        hidden = json.loads(shell_call(config, "nowPlaying").stdout)
        assert hidden["elapsed"] is None, hidden
        # Read in the same IPC call as open, before any timer tick can arrive.
        reopened = json.loads(shell_call(config, "reopenNowPlaying").stdout)
        assert 691 <= reopened["elapsed"] < 695, reopened
        assert reopened["progress"] is not None, reopened
        print("PASS: reopening immediately reads the current position", flush=True)

        on_bus(chromium.change, {
            "Metadata": Fixture.metadata("Next track", duration=60_000_000),
            "Position": dbus.Int64(0),
            "PlaybackStatus": "Paused",
        })
        wait("a track change resynchronizes its elapsed time and duration", lambda state:
             state["title"] == "Next track" and state["elapsed"] == 0
             and state["time"] == "0:00 / 1:00 · 1:00 remaining")
        on_bus(chromium.close)
        on_bus(telegram.close)

    commands = on_bus(lambda: chromium.commands + telegram.commands)
    assert not commands, f"Now Playing sent MPRIS commands: {commands}"
    print("PASS: Now Playing sends zero playback, seek, or volume commands", flush=True)


def transport_input(config, action, phase="click", *, keyboard=False):
    result = shell_call(config, "transportInput", action, phase, str(keyboard).lower())
    assert result.stdout.strip() == "true", result.stdout or result.stderr


def verify_transport_toggle(config, launch):
    telegram = on_bus(Fixture, TELEGRAM, True, "Playing", "Telegram Desktop")
    on_bus(telegram.change, {"Metadata": Fixture.metadata("Zero duration song", duration=0)})
    other = on_bus(Fixture, CHROMIUM_A, True, "Paused", "Chromium")
    players = (telegram, other)

    with launch():
        wait_for(config, "playing Telegram starts with an enabled Pause button at zero duration", lambda state:
            state["session"] == TELEGRAM and state["popupOpen"]
            and state["PlayPause"]["enabled"] and state["PlayPause"]["label"] == "Pause"
            and state["PlayPause"]["tooltip"] == "Pause", method="transport")
        playing = json.loads(shell_call(config, "transport").stdout)
        transport_input(config, "PlayPause")
        assert_commands(players, (TELEGRAM, "Pause"))
        after_click = json.loads(shell_call(config, "transport").stdout)
        assert after_click == playing, after_click

        on_bus(telegram.change, {"PlaybackStatus": "Paused"})
        wait_for(config, "source-reported pause updates the icon and accessible label", lambda state:
            state["popupOpen"] and state["PlayPause"]["enabled"]
            and state["PlayPause"]["label"] == "Play" and state["PlayPause"]["tooltip"] == "Play"
            and state["PlayPause"]["operation"] != playing["PlayPause"]["operation"], method="transport")
        transport_input(config, "PlayPause", keyboard=True)
        assert_commands(players, (TELEGRAM, "Pause"), (TELEGRAM, "Play"))

        on_bus(telegram.change, {"PlaybackStatus": "Playing", "CanPause": False})
        wait_for(config, "CanPause disables Pause while playing", lambda state:
            state["PlayPause"]["label"] == "Pause" and not state["PlayPause"]["enabled"], method="transport")
        transport_input(config, "PlayPause")
        transport_input(config, "PlayPause", keyboard=True)

        on_bus(telegram.change, {"PlaybackStatus": "Paused", "CanPlay": False})
        wait_for(config, "CanPlay disables Play while paused", lambda state:
            state["PlayPause"]["label"] == "Play" and not state["PlayPause"]["enabled"], method="transport")
        transport_input(config, "PlayPause")
        assert_commands(players, (TELEGRAM, "Pause"), (TELEGRAM, "Play"))

        on_bus(telegram.change, {"PlaybackStatus": "Stopped", "CanPlay": True})
        wait_for(config, "stopped playback offers Play", lambda state:
            state["popupOpen"] and state["PlayPause"]["label"] == "Play"
            and state["PlayPause"]["enabled"], method="transport")
        # Transport commands above were sent only to the displayed session.
        for player in players:
            on_bus(player.close)

    print("PASS: exact Play and Pause commands, no optimistic state, and zero commands to the other player", flush=True)


def verify_queue_controls(config, launch):
    playlist = on_bus(Fixture, FIRST, True, "Paused", "Playlist")
    on_bus(playlist.change, {
        "CanGoPrevious": True, "CanGoNext": True,
        "Metadata": Fixture.metadata("Playlist track A", duration=60_000_000),
    })
    previous_only = on_bus(Fixture, TELEGRAM, True, "Paused", "Telegram Desktop")
    on_bus(previous_only.change, {"CanGoPrevious": True, "CanGoNext": False})
    no_skips = on_bus(Fixture, CHROMIUM_A, True, "Paused", "Chromium")
    players = (playlist, previous_only, no_skips)

    def select(session, previous, next_track):
        assert shell_call(config, "choose", session).stdout.strip() == "true"
        wait_for(config, f"{session} reports independent skip capabilities", lambda state:
            state["session"] == session and state["popupOpen"]
            and state["Previous"]["enabled"] == previous and state["Next"]["enabled"] == next_track
            and state["Previous"]["label"] == state["Previous"]["tooltip"] == "Previous"
            and state["Next"]["label"] == state["Next"]["tooltip"] == "Next", method="transport")

    with launch():
        wait_for(config, "three queue-capability fixtures are discovered", lambda state:
            set(state["players"]) == {FIRST, TELEGRAM, CHROMIUM_A})
        select(FIRST, True, True)
        transport_input(config, "Next")
        assert_commands(players, (FIRST, "Next"))
        now = json.loads(shell_call(config, "nowPlaying").stdout)
        assert now["title"] == "Playlist track A", now
        on_bus(playlist.change, {"Metadata": Fixture.metadata("Playlist track B", duration=75_000_000)})
        wait_for(config, "source-reported Next updates the Now Playing title", lambda state:
            state["id"] == FIRST and state["title"] == "Playlist track B", method="nowPlaying")
        transport_input(config, "Previous")
        assert_commands(players, (FIRST, "Next"), (FIRST, "Previous"))
        on_bus(playlist.change, {"Metadata": Fixture.metadata("Playlist track A", duration=60_000_000)})
        wait_for(config, "source-reported Previous restores the first title", lambda state:
            state["id"] == FIRST and state["title"] == "Playlist track A", method="nowPlaying")

        select(TELEGRAM, True, False)
        transport_input(config, "Next")
        assert_commands(players, (FIRST, "Next"), (FIRST, "Previous"))
        transport_input(config, "Previous", "press")
        wait_for(config, "the enabled Previous button receives the press", lambda state:
            state["Previous"]["held"], method="transport")
        transport_input(config, "Previous", "release")
        assert_commands(players, (FIRST, "Next"), (FIRST, "Previous"), (TELEGRAM, "Previous"))

        select(CHROMIUM_A, False, False)
        transport_input(config, "Previous")
        transport_input(config, "Next")
        assert_commands(players, (FIRST, "Next"), (FIRST, "Previous"), (TELEGRAM, "Previous"))
        assert json.loads(shell_call(config, "transport").stdout)["popupOpen"]

        for player in players:
            on_bus(player.close)

    print("PASS: disabled skip clicks send nothing and enabled clicks reach only their source", flush=True)


def verify_transport_cancellation(config, launch):
    first = on_bus(Fixture, CHROMIUM_A, True, "Playing", "Chromium")
    second = on_bus(Fixture, CHROMIUM_B, True, "Paused", "Chromium")
    players = (first, second)
    for player in players:
        on_bus(player.change, {"CanGoNext": True})

    def wait(description, matches):
        return wait_for(config, description, matches, method="transport")

    def press(action, *, keyboard=False):
        transport_input(config, action, "press", keyboard=keyboard)
        wait(f"the {action} {'key' if keyboard else 'pointer'} press is held",
             lambda state: state[action]["held"])

    def release_without_command(action, *, keyboard=False):
        transport_input(config, action, "release", keyboard=keyboard)
        assert_commands(players)

    with launch():
        wait_for(config, "both identically named Chromium sessions are discovered", lambda state:
            set(state["players"]) == {CHROMIUM_A, CHROMIUM_B})
        wait("Auto initially controls the playing Chromium session", lambda state:
             state["session"] == CHROMIUM_A and state["Next"]["enabled"])
        press("Next")
        on_bus(second.change, {"PlaybackStatus": "Playing"})
        wait("Auto hands off to the other Chromium while Next is held", lambda state:
             state["session"] == CHROMIUM_B and state["Next"]["enabled"])
        release_without_command("Next")

        press("Next")
        assert shell_call(config, "choose", CHROMIUM_A).stdout.strip() == "true"
        wait("manual pin changes the exact recipient while Next is held", lambda state:
             state["session"] == CHROMIUM_A and state["Next"]["enabled"])
        release_without_command("Next")

        press("PlayPause", keyboard=True)
        on_bus(first.change, {"PlaybackStatus": "Paused"})
        wait("an external pause replaces the held Pause action with Play", lambda state:
             state["session"] == CHROMIUM_A and state["PlayPause"]["enabled"]
             and state["PlayPause"]["label"] == "Play")
        release_without_command("PlayPause", keyboard=True)

        press("Next")
        on_bus(first.change, {"CanGoNext": False})
        wait("the next capability becomes unavailable during the press", lambda state:
             not state["Next"]["enabled"])
        on_bus(first.change, {"CanGoNext": True})
        wait("Next becomes available again before release", lambda state: state["Next"]["enabled"])
        release_without_command("Next")

        press("Next")
        on_bus(first.close)
        wait("the pressed target disappears and Auto selects the surviving player", lambda state:
             state["session"] == CHROMIUM_B and state["Next"]["enabled"])
        release_without_command("Next")

        assert shell_call(config, "showPopup", "false").stdout.strip() == "false"
        assert shell_call(config, "showPopup", "true").stdout.strip() == "true"
        assert shell_call(config, "choose", CHROMIUM_B).stdout.strip() == "true"
        assert shell_call(config, "choose", "").stdout.strip() == "true"
        assert_commands(players)
        on_bus(second.close)

    print("PASS: canceled pointer and keyboard releases, reopening, pinning, and Auto send zero commands", flush=True)


def verify_seek_slider(config, launch):
    first = on_bus(Fixture, CHROMIUM_A, True, "Paused", "Chromium")
    second = on_bus(Fixture, CHROMIUM_B, True, "Paused", "Chromium")
    players = (first, second)
    long_track = Fixture.metadata("Long mix", duration=7_200_000_000)
    on_bus(first.change, {"Metadata": long_track})

    def read():
        return json.loads(shell_call(config, "nowPlaying").stdout)

    def wait(description, predicate):
        return wait_for(config, description, predicate, method="nowPlaying")

    def pointer(phase, fraction=0.5):
        result = shell_call(config, "seekInput", phase, str(fraction))
        assert result.stdout.strip() == "true", result

    def choose(name):
        assert shell_call(config, "choose", name).stdout.strip() == "true"

    def require_preview(fraction):
        snapshot = read()
        target = snapshot["preview"]
        assert target is not None and abs(target / 7200 - fraction) < 0.015, snapshot
        assert abs(snapshot["progress"] - target / 7200) < 0.001, snapshot
        hours, remainder = divmod(int(target), 3600)
        minutes, seconds = divmod(remainder, 60)
        timestamp = f"{hours}:{minutes:02d}:{seconds:02d}" if hours else f"{minutes}:{seconds:02d}"
        assert snapshot["elapsedLabel"] == timestamp, snapshot
        assert snapshot["durationLabel"] == "2:00:00", snapshot
        assert snapshot["time"].startswith(f"{timestamp} / 2:00:00 · "), snapshot
        return target

    expected = []

    def only_expected():
        assert_commands(players, *((CHROMIUM_A, method) for method, target in expected))
        actual = on_bus(lambda: first.seeks + second.seeks)
        assert len(actual) == len(expected), actual
        assert all(name == CHROMIUM_A and abs(value / 1_000_000 - target) < 0.01
                   for (name, value), (_, target) in zip(actual, expected)), (actual, expected)

    with launch():
        wait_for(config, "two same-name seek fixtures are ready", lambda state:
                 set(state["players"]) == {CHROMIUM_A, CHROMIUM_B})
        choose(CHROMIUM_A)
        wait("a paused position of zero enables the slider", lambda state:
             state["id"] == CHROMIUM_A and state["seekAvailable"]
             and state["shown"] == 0 and not state["playing"])

        pointer("press", 0.2)
        require_preview(0.2)
        pointer("move", 0.8)
        require_preview(0.8)
        pointer("move", 0.6)
        expected_target = require_preview(0.6)
        only_expected()
        pointer("release", 0.6)
        expected.append(("SetPosition", expected_target))
        only_expected()
        wait("forward release sends one seek and displays the rounded player position", lambda state:
             state["pending"] is None and abs(state["shown"] - expected_target) < 10
             and not state["playing"] and state["shown"] == round(state["shown"]))

        # A pointer press and drag never send commands, even while moving backward.
        pointer("press", 0.6)
        pointer("move", 0.15)
        target = require_preview(0.15)
        only_expected()
        pointer("release", 0.15)
        expected.append(("SetPosition", target))
        only_expected()
        wait("backward drag leaves playback paused", lambda state:
             state["pending"] is None and abs(state["shown"] - target) < 10 and not state["playing"])

        on_bus(setattr, first, "seek_response", "silent")
        pointer("click", 0.5)
        expected.append(("SetPosition", 3600))
        only_expected()
        wait("single click reconciles a silent, successful seek", lambda state:
             state["pending"] is None and state["shown"] == 3600)

        on_bus(setattr, first, "seek_response", "ignore")
        pointer("press", 0.25)
        expected.append(("SetPosition", require_preview(0.25)))
        pointer("release", 0.25)
        only_expected()
        wait("an ignored seek stops previewing and restores the real position", lambda state:
             state["pending"] is None and state["shown"] == 3600)

        on_bus(first.change, {"PlaybackStatus": "Playing"})
        wait("playback is running before a held preview", lambda state: state["playing"])
        pointer("press", 0.3)
        held = require_preview(0.3)
        sampled = read()["elapsed"]
        wait("the playback clock advances without moving the preview", lambda state:
             state["elapsed"] > sampled + 0.3 and state["shown"] == held)
        on_bus(first.change, {"PlaybackStatus": "Paused"})
        on_bus(first.change, {"Metadata": Fixture.metadata("Replacement", duration=7_200_000_000)})
        wait("track replacement cancels a drag on the same session", lambda state:
             state["title"] == "Replacement" and state["preview"] is None)
        pointer("release", 0.45)
        only_expected()

        pointer("press", 0.3)
        choose(CHROMIUM_B)
        wait("pinning the other Chromium cancels the first session's drag", lambda state:
             state["id"] == CHROMIUM_B and state["preview"] is None)
        pointer("release", 0.45)
        only_expected()

        choose("")
        assert read()["id"] == CHROMIUM_A
        pointer("press", 0.3)
        on_bus(second.change, {"PlaybackStatus": "Playing"})
        wait("Auto handoff cancels the held preview", lambda state:
             state["id"] == CHROMIUM_B and state["preview"] is None)
        pointer("release")
        only_expected()
        on_bus(second.change, {"PlaybackStatus": "Paused"})

        choose(CHROMIUM_A)
        pointer("press", 0.3)
        on_bus(first.change, {"CanSeek": False})
        wait("loss of seek capability leaves read-only progress", lambda state:
             not state["seekAvailable"] and state["progress"] is not None and state["preview"] is None)
        on_bus(first.change, {"CanSeek": True})
        wait("seek capability can return before the canceled pointer is released", lambda state:
             state["seekAvailable"])
        pointer("release", 0.45)
        only_expected()

        pointer("press", 0.3)
        assert shell_call(config, "showPopup", "false").stdout.strip() == "false"
        pointer("release", 0.45)
        wait("popup dismissal clears a held preview", lambda state: state["preview"] is None)
        assert shell_call(config, "showPopup", "true").stdout.strip() == "true"
        only_expected()

        pointer("press", 0.3)
        pointer("escape")
        wait("Escape dismisses the popup and cancels the preview", lambda state:
             state["preview"] is None and state["progress"] is None)
        pointer("release")
        assert shell_call(config, "showPopup", "true").stdout.strip() == "true"
        only_expected()

        metadata = Fixture.metadata("Missing track ID", duration=7_200_000_000)
        del metadata["mpris:trackid"]
        on_bus(first.change, {"Metadata": metadata})
        on_bus(setattr, first, "seek_response", "round")
        wait("a seekable track without a track ID keeps its slider", lambda state:
             state["title"] == "Missing track ID" and state["seekAvailable"])
        pointer("press", 0.4)
        expected.append(("Seek", require_preview(0.4)))
        pointer("release", 0.4)
        only_expected()

        choose("")
        choose(CHROMIUM_A)
        pointer("press", 0.3)
        on_bus(first.close)
        wait("session removal cancels the drag and selects the surviving player", lambda state:
             state["id"] == CHROMIUM_B and state["preview"] is None)
        pointer("release")
        for duration in (0, None):
            on_bus(second.change, {"Metadata": Fixture.metadata("No usable duration", duration=duration)})
            wait("zero or missing duration shows elapsed-only timing", lambda state:
                 state["title"] == "No usable duration" and state["time"] == "0:00"
                 and state["progress"] is None and not state["seekAvailable"])
        only_expected()
        on_bus(second.close)

    print("PASS: slider gestures sent only the expected seeks, with no playback or volume calls", flush=True)


def verify_player_volume(config, launch):
    first = on_bus(Fixture, CHROMIUM_A, True, "Paused", "Chromium")
    second = on_bus(Fixture, CHROMIUM_B, True, "Paused", "Chromium")
    players = (first, second)
    on_bus(second.change, {"Volume": dbus.Double(1.25)})

    def choose(name):
        assert shell_call(config, "choose", name).stdout.strip() == "true"

    def read():
        return json.loads(shell_call(config, "volumeState").stdout)

    def wait(description, matches):
        return wait_for(config, description, matches, method="volumeState")

    def pointer(phase, fraction):
        assert shell_call(config, "volumeInput", phase, str(fraction)).stdout.strip() == "true"

    def graph(second_pid, has_stream=True):
        shell_call(config, "configureVolume", json.dumps({CHROMIUM_A: 101, CHROMIUM_B: second_pid}),
                   json.dumps({201: 101, 101: 1, 102: 1}), str(has_stream).lower())

    def writes(player):
        return on_bus(lambda: player.volume_writes.copy())

    with launch():
        wait_for(config, "both paused volume fixtures are discovered", lambda state:
                 set(state["players"]) == {CHROMIUM_A, CHROMIUM_B})
        assert shell_call(config, "clickControl", "settingsButton").stdout.strip() == "true"
        choose(CHROMIUM_B)
        wait("selecting a boosted player preserves 125%", lambda state:
             state["id"] == CHROMIUM_B and state["actual"] == 1.25)
        choose(CHROMIUM_A)
        wait("selecting another paused player immediately displays adjustable zero", lambda state:
             state["id"] == CHROMIUM_A and state["actual"] == 0 and state["adjustable"])
        assert_commands(players)

        pointer("press", 0.23)
        wait("volume writes begin during the gesture", lambda state: state["actual"] > 0.15)
        pointer("move", 0.46)
        pointer("release", 0.7)
        wait("native drag delivers its final volume", lambda state: abs(state["actual"] - 0.7) < 0.02)
        assert abs(writes(first)[-1] - 0.7) < 0.02 and writes(second) == []

        on_bus(first.change, {"Volume": dbus.Double(0.31)})
        count = len(writes(first))
        wait("external volume changes appear without a write-back", lambda state: state["shown"] == 0.31)
        assert len(writes(first)) == count

        on_bus(setattr, first, "volume_response", "round")
        pointer("click", 0.54)
        wait("a rounded native write is displayed as its actual value", lambda state:
             state["backend"] == "mpris" and state["actual"] == 0.5 and state["shown"] == 0.5)
        assert abs(writes(first)[-1] - 0.54) < 0.02

        queued = shell_call(config, "queueVolumeThenSwitch", CHROMIUM_B).stdout.strip()
        assert queued == "true", queued
        count_after_switch = len(writes(first))
        pointer("release", 0.9)
        wait("source switch leaves the next player boosted with no leaked write", lambda state:
             state["id"] == CHROMIUM_B and state["actual"] == 1.25)
        time.sleep(0.13)
        assert len(writes(first)) == count_after_switch and writes(second) == []

        choose(CHROMIUM_A)
        on_bus(first.change, {"Volume": dbus.Double(0.8)})
        on_bus(setattr, first, "volume_response", "ignore")
        graph(101)
        pointer("click", 0.42)
        wait("ignored native write restores the reading and rejects a shared stream", lambda state:
             not state["adjustable"] and state["actual"] == 0.8 and "more than one" in state["explanation"])
        native_count = len(writes(first))
        pointer("click", 0.2)
        assert read()["stream"] == 0.7 and len(writes(first)) == native_count

        graph(102)
        wait("an audio child owned by just one session enables the stream backend", lambda state:
             state["adjustable"] and state["backend"] == "stream")
        pointer("press", 0.27)
        pointer("move", 0.39)
        pointer("release", 0.61)
        wait("stream fallback applies the final value without modifying master", lambda state:
             abs(state["stream"] - 0.61) < 0.02 and state["master"] == 0.4)
        assert len(writes(first)) == native_count and writes(second) == []

        pointer("press", 0.34)
        graph(102, False)
        wait("disappearing stream cancels the active adjustment", lambda state: not state["adjustable"])
        pointer("release", 0.94)
        assert abs(read()["stream"] - 0.34) < 0.02 and not read()["masterWrites"]
        assert_commands(players, *((CHROMIUM_A, "Set") for _ in writes(first)))
        for player in players:
            on_bus(player.close)

    print("PASS: volume routing never wrote master, playback, seek, or the other session", flush=True)


def verify_refined_controls(config, launch):
    first = on_bus(Fixture, FIRST, True, "Paused", "Refinement fixture")
    players = (first,)

    def call(method, *args):
        result = shell_call(config, method, *args)
        assert result.returncode == 0, result
        return json.loads(result.stdout)

    try:
        with launch():
            wait_for(config, "refinement fixture is visible", lambda state: FIRST in state["players"])
            closed = call("sections")
            assert not closed["settings"] and not closed["volumeVisible"]
            assert closed["timesInline"] and closed["duration"] == "1:00" and closed["hitHeight"] >= 44

            assert call("clickControl", "sourceToggle")
            assert call("sections")["chooser"]
            assert_commands(players)
            assert call("clickControl", FIRST)
            assert call("sections")["pinned"] and call("sections")["selected"] == FIRST
            assert not call("sections")["chooser"]
            assert_commands(players)

            assert call("clickControl", "settingsButton")
            assert call("sections")["volumeAdjustable"]
            assert_commands(players)
            assert call("key", "tab") and call("sections")["volumeFocused"]
            assert call("key", "right")
            assert_commands(players, (FIRST, "Set"))
            assert call("key", "escape")
            assert call("sections")["open"] and not call("sections")["volumeVisible"]
            assert_commands(players, (FIRST, "Set"))
    finally:
        on_bus(first.close)


def verify_standalone_preferences(config, launch):
    player = on_bus(Fixture, FIRST, True)
    try:
        with launch():
            wait_for(config, "standalone starts in Manual", lambda s: s["mode"] == "manual", method="appearance")
            for control in ("settingsButton", "glassColorEmerald", "glassColorAutoMode"):
                assert shell_call(config, "clickControl", control).stdout.strip() == "true"
            wait_for(config, "Auto retains the manual swatch", lambda s:
                     s["mode"] == "auto" and s["tint"] == "emerald", method="appearance")
            prefs = Path(os.environ["XDG_CONFIG_HOME"]) / "omarchy-glass-player/appearance.ini"
            deadline = time.monotonic() + 3
            while not (prefs.exists() and "emerald" in prefs.read_text()) and time.monotonic() < deadline:
                time.sleep(0.05)
        with launch():
            wait_for(config, "appearance survives a standalone restart without glass", lambda s:
                     s["mode"] == "auto" and s["tint"] == "emerald" and not s["liquidnessAvailable"],
                     method="appearance")
            assert_commands((player,))
    finally:
        on_bus(player.close)


def main(refinement_only=False, standalone=False):
    DBusGMainLoop(set_as_default=True)
    loop = GLib.MainLoop()
    thread = threading.Thread(target=loop.run, daemon=True)
    thread.start()

    with tempfile.TemporaryDirectory(prefix="glass-player-test-") as tmp:
        stage = Path(tmp)
        if standalone:
            subprocess.run([ROOT / "standalone/bundle", stage], check=True)
            (stage / "shell.qml").rename(stage / "Standalone.qml")
            shutil.copy(ROOT / "tests/standalone.qml", stage / "shell.qml")
        else:
            shell_path = Path(os.environ.get("OMARCHY_PATH", "/usr/share/omarchy")) / "shell"
            (stage / "Commons").symlink_to(shell_path / "Commons", target_is_directory=True)
            shutil.copytree(shell_path / "Ui", stage / "Ui")
            shutil.copytree(ROOT / "platform", stage / "platform")
            for filename in ("PlayerCard.qml", "qmldir", "BarWidget.qml", "PlayerPopup.qml", "GlassColors.js",
                             "GlassColorPicker.qml", "PlayerSelection.qml", "PlayerSessions.qml", "NowPlaying.qml",
                             "TransportButton.qml", "GlassLens.qml", "SeekTimeline.qml", "PlayerVolume.qml"):
                shutil.copy(ROOT / filename, stage)
            shutil.copy(ROOT / "tests/KeyboardPanel.qml", stage / "GlassPanel.qml")
            shutil.copytree(ROOT / "i18n", stage / "i18n")
            shutil.copy(ROOT / "tests/discovery.qml", stage / "shell.qml")
        shutil.copy(ROOT / "tests/TestDriver.qml", stage)
        shutil.copy(ROOT / "tests/VolumeGraph.qml", stage / "VolumeGraph.qml")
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

        if standalone:
            verify_standalone_preferences(config, launch)
        verify_refined_controls(config, launch)
        if not refinement_only:
            verify_discovery(config, launch)
            verify_automatic_selection(config, launch)
            verify_manual_selection(config, launch)
            verify_now_playing_metadata(config, launch, stage)
            verify_now_playing_progress(config, launch)
            verify_transport_toggle(config, launch)
            verify_queue_controls(config, launch)
            verify_transport_cancellation(config, launch)
            verify_seek_slider(config, launch)
            verify_player_volume(config, launch)

    loop.quit()
    thread.join(timeout=3)


if __name__ == "__main__":
    if "--private-bus" in sys.argv[1:]:
        main(refinement_only="--refinement" in sys.argv[1:], standalone="--standalone" in sys.argv[1:])
    else:
        os.execvp("dbus-run-session", [
            "dbus-run-session", "--", sys.executable, __file__, "--private-bus", *sys.argv[1:],
        ])
