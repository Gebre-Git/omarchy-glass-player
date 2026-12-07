import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { runInNewContext } from "node:vm";

// Load the same functions imported by the QML picker and the widget.
const colors = {};
runInNewContext(readFileSync(new URL("../GlassColors.js", import.meta.url), "utf8"), colors);

test("custom hex accepts six RGB digits and rejects invalid or alpha-bearing input", () => {
    assert.equal(colors.customHex("  #Ab45D9  "), "#ab45d9");
    assert.equal(colors.customHex("123ABC"), "#123abc");
    for (const invalid of ["", "#abc", "#12345678", "#1234567", "red", "#12zz56", null, 123456]) {
        assert.equal(colors.customHex(invalid), "", String(invalid));
    }
});

test("preset and custom choices produce distinct hues", () => {
    const choices = ["neutral", "emerald", colors.customHex("#4567FF"), "neutral", "emerald"];
    assert.deepEqual(choices.map(colors.hue), ["transparent", "#34d399", "#4567ff", "transparent", "#34d399"]);
});

test("restore the saved choice and fall back to Neutral for unknown values", () => {
    for (const [value, expected] of [
        [undefined, "neutral"], ["neutral", "neutral"], ["emerald", "emerald"],
        ["#AABBCC", "#aabbcc"], ["#010203", "#010203"], ["#1234", "neutral"], [42, "neutral"],
    ]) {
        const settings = JSON.parse(JSON.stringify({ glassColor: value }));
        assert.equal(colors.savedChoice(settings.glassColor), expected);
    }
});

test("glass tint rises from zero, matches Stage 5 at 50%, and fits the clear card", () => {
    const minimumAlpha = 0.08;
    for (const peak of [0, 0.2, 211 / 255, 1]) {
        const amounts = [0, 25, 50, 75, 100].map(value => colors.glassTintAmount(value, peak, minimumAlpha));
        assert.equal(amounts[0], 0);
        assert.equal(amounts[2], 0.07);
        assert.ok(amounts.every((amount, i) => i === 0 || amount > amounts[i - 1]));
        assert.ok(amounts[4] * peak <= minimumAlpha);
    }
});

test("artwork sampling chooses a representative hue above gray and transparent pixels", () => {
    const rgba = [
        [18, 18, 18, 255], [225, 225, 225, 255], [20, 240, 50, 0],
        [207, 35, 42, 255], [196, 31, 38, 255], [232, 47, 28, 255], [30, 138, 183, 255],
    ];
    const result = colors.artworkHue(new Uint8ClampedArray(rgba.flat()));
    assert.match(result, /^#[0-9a-f]{6}$/);
    const [red, green, blue] = result.slice(1).match(/../g).map(hex => parseInt(hex, 16));
    assert.ok(red > green * 3 && red > blue * 3, result);
});

test("missing, failed, and colorless artwork use Neutral in Auto", () => {
    const request = { player: "one", track: "one", url: "file:///cover.png" };
    assert.equal(colors.currentArtworkHue(null, null), "transparent");
    assert.equal(colors.currentArtworkHue(request, null), "transparent");
    const neutralPixels = new Uint8ClampedArray([0, 0, 0, 255, 198, 198, 198, 255]);
    assert.equal(colors.artworkHue(neutralPixels), "transparent");
    assert.equal(colors.effectiveHue("auto", "emerald", "transparent"), "transparent");
});

test("samples cannot carry over between tracks, sources, or replacement requests", () => {
    const original = { player: "one", track: "one", url: "file:///cover.png" };
    const result = { request: original, hue: "#cf2225" };
    assert.equal(colors.currentArtworkHue(original, result), "#cf2225");
    for (const other of [
        { ...original, track: "two" }, { ...original, player: "two" },
        { ...original, url: "file:///next.png" }, { ...original }, null,
    ]) {
        assert.equal(colors.currentArtworkHue(other, result), "transparent");
    }
});

test("restore the mode independently and return to the saved swatch or custom hue", () => {
    for (const manual of ["emerald", "#B10ABC"]) {
        const stored = JSON.parse(JSON.stringify({ glassColorMode: "auto", glassColor: manual }));
        const mode = colors.savedMode(stored.glassColorMode);
        const choice = colors.savedChoice(stored.glassColor);
        assert.equal(mode, "auto");
        assert.equal(colors.effectiveHue(mode, choice, "#cc3322"), "#cc3322");
        assert.equal(colors.effectiveHue("manual", choice, "#cc3322"),
                     manual === "emerald" ? "#34d399" : "#b10abc");
    }
    assert.equal(colors.savedMode(undefined), "manual");
    assert.equal(colors.savedMode("unexpected"), "manual");
});

test("reset restores exactly the five appearance preferences and retains other settings", () => {
    const existing = {
        id: "io.github.gebre-git.glass-player", unrelated: true,
        transparency: 19, liquidness: 74, glassColorMode: "auto",
        glassColor: "#2457ab", colorIntensity: 86,
    };
    const before = JSON.stringify(existing);
    assert.deepEqual({ ...colors.resetAppearance(existing) }, {
        id: existing.id, unrelated: true,
        transparency: 90, liquidness: 50, glassColorMode: "manual",
        glassColor: "neutral", colorIntensity: 50,
    });
    assert.equal(JSON.stringify(existing), before);
});
