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
