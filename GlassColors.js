function customHex(input) {
    if (typeof input !== "string")
        return "";
    const value = input.trim();
    return /^#?[0-9a-fA-F]{6}$/.test(value) ? "#" + value.replace(/^#/, "").toLowerCase() : "";
}

function hue(choice) {
    if (choice === "emerald")
        return "#34d399";
    return customHex(choice) || "transparent";
}

function savedChoice(value) {
    if (value === "emerald")
        return value;
    return customHex(value) || "neutral";
}

// Preserve the Stage 5 tint at the midpoint. Limit the maximum so every RGB
// channel fits in the card fill even at the highest Transparency setting.
function glassTintAmount(intensity, peakChannel, minimumAlpha) {
    const original = 0.07;
    if (intensity <= 50)
        return original * intensity / 50;
    const maximum = Math.min(2 * original, minimumAlpha / peakChannel);
    return original + (maximum - original) * (intensity - 50) / 50;
}

function savedMode(value) {
    return value === "auto" ? "auto" : "manual";
}
