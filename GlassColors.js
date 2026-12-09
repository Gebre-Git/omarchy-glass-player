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

// Sample a small RGBA thumbnail. Group nearby hues before averaging so gray
// backgrounds and a few accent pixels do not wash out the representative hue.
function artworkHue(pixels) {
    const buckets = Array.from({ length: 12 }, () => ({ weight: 0, r: 0, g: 0, b: 0 }));
    for (let i = 0; i + 3 < pixels.length; i += 4) {
        const r = pixels[i];
        const g = pixels[i + 1];
        const b = pixels[i + 2];
        const alpha = pixels[i + 3];
        const peak = Math.max(r, g, b);
        const chroma = peak - Math.min(r, g, b);
        if (alpha < 128 || peak < 45 || chroma < 28 || chroma / peak < 0.28)
            continue;

        const sector = peak === r ? (g - b) / chroma
            : peak === g ? 2 + (b - r) / chroma : 4 + (r - g) / chroma;
        const bin = Math.floor(((sector * 60 + 375) % 360) / 30);
        const bucket = buckets[bin];
        const weight = chroma * alpha;
        bucket.weight += weight;
        bucket.r += r * weight;
        bucket.g += g * weight;
        bucket.b += b * weight;
    }

    const best = buckets.reduce((first, next) => next.weight > first.weight ? next : first);
    if (!best.weight)
        return "transparent";
    return "#" + [best.r, best.g, best.b].map(channel =>
        Math.round(channel / best.weight).toString(16).padStart(2, "0")
    ).join("");
}

function currentArtworkHue(request, result) {
    return request && result?.request === request ? result.hue : "transparent";
}

function effectiveHue(mode, manualChoice, sampledHue) {
    return mode === "auto" ? sampledHue : hue(manualChoice);
}

function appearanceDefaults() {
    return {
        transparency: 90,
        liquidness: 50,
        glassColorMode: "manual",
        glassColor: "neutral",
        colorIntensity: 50,
    };
}

function resetAppearance(settings) {
    return Object.assign({}, settings, appearanceDefaults());
}

function percentage(value, fallback) {
    return Number.isFinite(value) ? Math.max(0, Math.min(100, Math.round(value))) : fallback;
}
