-- Load from Hyprland config after loading the Hyprglass 0.56 build.
local glass = assert(hl.plugin.hyprglass, "Hyprglass must be loaded first")

glass.preset("glass-player-stage1", {
    blur_strength = 0.70,
    blur_iterations = 2,
    lens_distortion = 0,
    refraction_spread = 0,
    refraction_strength = 1.0,
    edge_thickness_px = 22,
    edge_height = 30,
    chromatic_aberration = 0.25,
    fresnel_strength = 0.15,
    specular_strength = 0.10,
    brightness = 0.86,
    contrast = 1,
    saturation = 1,
    vibrancy = 0,
    -- Dim bright backgrounds while retaining detail behind the rim.
    adaptive_dim = 0.42,
    adaptive_boost = 0.05,
    tint_color = 0x24242433,
})
glass.layer("omarchy-glass-player-stage1", {
    preset = "glass-player-stage1",
    mask_mode = "contour",
    mask_threshold = 0.07,
    live_resample = true,
})
glass.config({ enabled = false, layers = { enabled = true } })
