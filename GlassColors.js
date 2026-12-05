function customHex(input) {
    if (typeof input !== "string")
        return "";
    const value = input.trim();
    return /^#?[0-9a-fA-F]{6}$/.test(value) ? "#" + value.replace(/^#/, "").toLowerCase() : "";
}
