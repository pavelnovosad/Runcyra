# RunCyra Athletics – Official Brand Identity & Vector Asset Guidelines

> **Standard:** Cyber-Athletics Luxury  
> **Source of Truth:** `design-system/runcyra-athletics/tokens.json` & `MASTER.md`  
> **Version:** 3.0.0

---

## 1. Brand Essence & Symbolism

The RunCyra brand emblem represents the synthesis of Olympic athletic perfection and cybernetic sports telemetry:
- **Forward-Leaning Stride ("R" Stem & Loop):** Engineered with a kinetic 12° forward dynamic lean, echoing an Olympic sprinter bursting out of starting blocks at peak acceleration.
- **Tartan Velocity Wings (Cyan):** Two parallel aerodynamic chevron wings trailing behind the stem symbolize air displacement and ground reaction force vectors.
- **Sprint Kick Vector (Neon Crimson):** The explosive trailing leg rendered in crimson gradient (`#FF3E55` to `#E11D48`) embodies maximum muscular force production during the toe-off phase.
- **Apex Champion Diamond (Olympic Gold):** The four-pointed diamond crown at the crest in `#FBBF24` / `#F59E0B` signifies the ultimate pursuit of World Records, Olympic gold, and biological transcendence.

---

## 2. Master Asset Inventory

> For full technical parameters, hex mappings, rendering guidelines, and the Vector Asset QA Checklist, refer to [ASSET_CATALOG.md](file:///Users/pavelnovosad/Desktop/Test/design-system/runcyra-athletics/brand/ASSET_CATALOG.md).

### 2.1 Logo & Identity Suite (`brand/logos/`)
| Asset Name | Relative Path | Resolution | Color Space | Usage |
|---|---|---|---|---|
| **Master App Icon** | `brand/logos/runcyra_app_icon.svg` | 1024 x 1024 px | sRGB (224px Squircle) | App Store & Google Play master app icon |
| **Master Monogram** | `brand/logos/runcyra_logo_monogram.svg` | 512 x 512 px | sRGB (Obsidian Tile) | App badge, profile avatars, loading screens |
| **Monogram (Transparent)** | `brand/logos/runcyra_monogram_transparent.svg` | 512 x 512 px | sRGB (Transparent) | HUD overlays, 3D stadium textures |
| **Monogram (Light Canvas)** | `brand/logos/runcyra_monogram_light.svg` | 512 x 512 px | sRGB (Slate White Tile) | Light UI themes, printable certificates |
| **Monogram (Monochrome)** | `brand/logos/runcyra_monogram_monochrome.svg` | 512 x 512 px | Slate / Monochrome | 1-color laser engraving, metal plaque |
| **Brand Wordmark** | `brand/logos/runcyra_logo_wordmark.svg` | 900 x 240 px | sRGB (Obsidian Tile) | Navigation headers, pitch decks, partner hero |
| **Wordmark (Transparent)**| `brand/logos/runcyra_wordmark_transparent.svg` | 900 x 240 px | sRGB (Transparent) | Navigation header over background imagery |
| **Wordmark (Light Mode)** | `brand/logos/runcyra_logo_light.svg` | 900 x 240 px | sRGB (Slate White) | Light mode UI, PDF exports, invoices |
| **Wordmark (Monochrome)** | `brand/logos/runcyra_wordmark_monochrome.svg` | 900 x 240 px | Slate / Monochrome | Print, monochrome packaging, legal footers |

### 2.2 Vector Disciplines Suite (`brand/disciplines/` – 26 Unified Icons)
All icons are designed on a `64x64 px` grid (`viewBox="0 0 64 64"`) with obsidian surface tile, specular rim, and category-specific ambient glows:
- **Sprints (4):** `sprint_60m.svg`, `sprint_100m.svg`, `sprint_200m.svg`, `sprint_400m.svg` (Laser Cyan `#39E9FF`)
- **Middle Distance (3):** `middle_800m.svg`, `middle_1500m.svg`, `middle_3000m.svg` (Emerald Mint `#34D399`)
- **Long Distance & Road (4):** `distance_5000m.svg`, `distance_10000m.svg`, `half_marathon.svg`, `marathon.svg` (Emerald Mint `#34D399` / Olympic Gold `#F59E0B`)
- **Hurdles & Steeplechase (5):** `hurdles_60m.svg`, `hurdles_100m.svg`, `hurdles_110m.svg`, `hurdles_400m.svg`, `steeplechase_3000m.svg` (Radiant Orange `#FB923C`)
- **Jumps (4):** `long_jump.svg`, `triple_jump.svg`, `high_jump.svg`, `pole_vault.svg` (Electric Magenta `#FF31E3` / Royal Violet `#8B5CF6`)
- **Throws (4):** `shot_put.svg`, `discus_throw.svg`, `hammer_throw.svg`, `javelin_throw.svg` (Olympic Gold `#FBBF24` / `#F59E0B`)
- **Combined & Relays (2):** `decathlon_combined.svg`, `relay_4x100m.svg` (Cyber Azure `#38BDF8` / `#2563EB`)

### 2.3 Brand Illustrations (`brand/illustrations/`)
- **Splash Screen Artwork:** `brand/illustrations/splash_brand_artwork.svg` (1080 x 1920 px, 9:16 portrait)
- **Onboarding 3D Stadium Hero:** `brand/illustrations/onboarding_hero.svg` (800 x 600 px, 4:3 card)

---

## 3. Strict Token Color Specifications

Every element strictly binds to `design-system/runcyra-athletics/tokens.json`:

```json
{
  "canvas": {
    "deep_obsidian": "#030712",
    "surface_card": "#070B19",
    "surface_elevated": "#0F172A",
    "specular_border": "rgba(255, 255, 255, 0.08) - rgba(255, 255, 255, 0.25)"
  },
  "accents": {
    "cyan_glow": "#39E9FF",
    "cyan_deep": "#06B6D4",
    "crimson_glow": "#FF3E55",
    "crimson_deep": "#E11D48",
    "gold_glow": "#FBBF24",
    "gold_deep": "#F59E0B",
    "gold_muted": "#D97706"
  },
  "typography": {
    "primary_white": "#F8FAFC",
    "cool_slate": "#94A3B8"
  }
}
```

---

## 4. Typography Lockup Rules

- **Wordmark Brand Title:** `RUN` in `#F8FAFC`, `CYRA` in `#39E9FF`. Set in **Barlow Condensed ExtraBold (900)**, uppercase, letter-spacing `4px`.
- **Descriptor Subtitle:** `ATHLETICS & PERFORMANCE` set in **Outfit Bold (700)**, uppercase, letter-spacing `8px`, color `#94A3B8`.
- **Underline Vector:** Linear gradient from `#39E9FF` fading out with a 3px glowing anchor beacon (`#39E9FF`) at the terminus.

---

## 5. Clearspace & Minimum Dimensions

- **Monogram Clearspace:** Minimum margin around the emblem equal to `0.25 × Height`.
- **Minimum Digital Size:**
  - Monogram: Never display smaller than `24 x 24 px` (UI icon pill).
  - Wordmark: Never display smaller than `160 x 42 px` (mobile navigation bar).
  - App Icon: Exported at native `1024 x 1024 px` (downsampled by store pipelines to `512x512`, `180x180`, `120x120`, etc.).

---

## 6. Prohibited Treatments (Brand Anti-Patterns)

- ❌ **Do NOT** place on light or flat gray backgrounds without the obsidian badge tile.
- ❌ **Do NOT** alter the 12° forward aerodynamic lean angle of the monogram stem.
- ❌ **Do NOT** replace the gold apex diamond with another shape or omit it from the primary mark.
- ❌ **Do NOT** stretch or distort the aspect ratio of the wordmark lockup.
