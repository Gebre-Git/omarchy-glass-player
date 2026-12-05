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
