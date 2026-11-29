"""Shared SDXL prompt text; keep historical worker strings unchanged."""
NEGATIVE = "cartoon, illustration, logo, watermark, text, multiple objects, cropped, dramatic shadows, blurry, deformed"

def positive(job):
    if job["kind"] == "prop":
        prompt = ("Photoreal industrial product catalog photograph of a single original "
            + job["subject"] + ", believable contemporary near-future Morrow Bay design, "
            "functional engineering, physically plausible detail, entire object centered, "
            "three quarter view, isolated on uniform neutral gray studio backdrop, diffuse light, no shadows on background, no lettering")
    else:
        prompt = ("Photoreal flat orthographic material reference of " + job["subject"] +
            ", uniform diffuse illumination, surface fills entire square, realistic fine detail, no perspective, no objects, no lettering, no directional shadows")
    return prompt
