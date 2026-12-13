import math
import random
import bpy
import numpy as np

print("=== GENERATING 4K FACE DETAILS TEXTURE V2 ===")
W, H = 4096, 4096
rgba = np.zeros((H, W, 4), dtype=np.float32)

u_vals = np.linspace(0.0, 1.0, W, dtype=np.float32)
v_vals = np.linspace(0.0, 1.0, H, dtype=np.float32)
U, V = np.meshgrid(u_vals, v_vals)


def smoothstep(edge0, edge1, x):
  t = np.clip((x - edge0) / (edge1 - edge0 + 1e-8), 0.0, 1.0)
  return t * t * (3.0 - 2.0 * t)


# --- A. 360-DEGREE BUZZCUT HAIR WITH ANATOMICAL FRONT HAIRLINE, TEMPLE PEAK & SIDE FADE ---
du = np.abs(U - 0.5)

# Front hairline:
# - Center forehead (du=0): V = 0.796
# - Gentle masculine fronto-temporal corner (du=0.072): V = 0.808
# - Temple peak / temporal point (du=0.105..0.125): drops down to V = 0.725
# - Pre-auricular sideburn (du=0.165..0.220): drops down to V = 0.520
# - Post-auricular & nape (du > 0.285): drops down to V = 0.365
front_recess = 0.005 * np.exp(-(((du - 0.070) / 0.038) ** 2))
temple_drop = 0.068 * smoothstep(0.082, 0.145, du)
sideburn_drop = 0.185 * smoothstep(0.140, 0.215, du)
nape_drop = 0.155 * smoothstep(0.265, 0.335, du)

v_hair_min = 0.804 + front_recess - temple_drop - sideburn_drop - nape_drop

# Organic micro-follicle edge breakup along the hairline so it never looks like a clean vector line
np.random.seed(42)
noise_edge = np.random.rand(H, W).astype(np.float32)
edge_jitter = (noise_edge - 0.5) * 0.012

is_front = smoothstep(0.135, 0.085, du)
fade_span = is_front * 0.024 + (1.0 - is_front) * 0.065
hair_coverage = smoothstep(v_hair_min - 0.006 + edge_jitter, v_hair_min + fade_span + edge_jitter, V)

# Clean arch around the ear pinna (ear sits at du in [0.236, 0.290], V in [0.476, 0.617])
ear_u_dist = np.abs(du - 0.264)
ear_v_dist = np.abs(V - 0.546)
ear_elli = np.sqrt((ear_u_dist / 0.033) ** 2 + (ear_v_dist / 0.082) ** 2)
ear_clear = smoothstep(0.88, 1.15, ear_elli)
hair_coverage *= ear_clear

# Dense, realistic short buzzcut texture across crown, parietal sides, temples, and back of head
np.random.seed(42)
noise_fine = np.random.rand(H, W).astype(np.float32)
bristle_field = (
    0.45 * noise_fine
    + 0.30 * np.roll(noise_fine, 1, axis=0)
    + 0.25 * np.roll(np.roll(noise_fine, -1, axis=0), 1, axis=1)
)
follicle_density = np.clip((bristle_field - (0.58 - 0.46 * hair_coverage)) * 4.2, 0.0, 1.0)
# Upper crown & parietal sides (V > 0.66) have strong base shadow + micro-bristles so no bare pink scalp shows through
upper_scalp = smoothstep(0.60, 0.72, V) * hair_coverage
buzz_alpha = hair_coverage * (0.68 * upper_scalp + 0.32 * follicle_density)
buzz_alpha = np.clip(buzz_alpha * 0.96, 0.0, 0.96)

# Natural dark espresso-charcoal hair tone (neutral-cool dark brown, NOT red/orange!)
hair_r = 0.014 + 0.010 * noise_fine
hair_g = 0.012 + 0.009 * noise_fine
hair_b = 0.011 + 0.008 * noise_fine

mask_h = buzz_alpha > 0.004
rgba[mask_h, 0] = hair_r[mask_h]
rgba[mask_h, 1] = hair_g[mask_h]
rgba[mask_h, 2] = hair_b[mask_h]
rgba[mask_h, 3] = buzz_alpha[mask_h]


# --- B. HORIZONTAL MASCULINE EYEBROWS IN CAMERA SPACE ---
# Recall our camera projection measurement:
# Because the head is tilted forward 7 degrees, the lateral supraorbital bone is further back (+Y),
# which projects HIGHER on screen by +0.013 in V!
# Therefore, to make the eyebrow 100% horizontal on the posed head:
# - Medial head (u_rel = 0.014): V = 0.654
# - Central body (u_rel = 0.048): V = 0.648
# - Arch peak (u_rel = 0.068): V = 0.646
# - Lateral tail (u_rel = 0.088): V = 0.635
def draw_eyebrow(is_left=True):
  rng = random.Random(101 if is_left else 202)
  sign = 1.0 if is_left else -1.0

  u_rel = (U - 0.5) * sign
  in_brow_u = (u_rel >= 0.010) & (u_rel <= 0.095)
  u_sub = u_rel[in_brow_u]
  v_sub = V[in_brow_u]

  tn = np.clip((u_sub - 0.013) / 0.076, 0.0, 1.0)
  # Compensate for forward head pitch (-0.014 * tn) while adding a subtle masculine arch around tn=0.65 and downward tail
  v_center = (
      0.654
      - 0.013 * tn
      + 0.006 * np.sin(tn * math.pi * 0.90)
      - 0.008 * (np.maximum(0.0, tn - 0.68) / 0.32) ** 1.5
  )
  half_thick = (
      0.0118
      * (1.0 - 0.52 * (np.maximum(0.0, tn - 0.62) / 0.38) ** 1.3)
      * smoothstep(0.010, 0.017, u_sub)
      * (1.0 - smoothstep(0.084, 0.093, u_sub))
  )

  dist_v = np.abs(v_sub - v_center)
  under_shadow = np.clip(1.0 - (dist_v / (half_thick + 1e-5)) ** 2, 0.0, 1.0) * 0.34

  idx_y, idx_x = np.where(in_brow_u)
  cur_a = rgba[idx_y, idx_x, 3]
  new_a = np.maximum(cur_a, under_shadow)
  rgba[idx_y, idx_x, 0] = 0.015
  rgba[idx_y, idx_x, 1] = 0.012
  rgba[idx_y, idx_x, 2] = 0.010
  rgba[idx_y, idx_x, 3] = new_a

  num_hairs = 720
  for _ in range(num_hairs):
    t = rng.uniform(0.0, 1.0)
    u0_rel = 0.013 + (t**0.90) * 0.076
    tn_s = (u0_rel - 0.013) / 0.076
    vc = (
        0.654
        - 0.013 * tn_s
        + 0.006 * math.sin(tn_s * math.pi * 0.90)
        - 0.008 * (max(0.0, tn_s - 0.68) / 0.32) ** 1.5
    )
    hthick = 0.0110 * (1.0 - 0.52 * (max(0.0, tn_s - 0.62) / 0.38) ** 1.3)
    v0 = vc + rng.uniform(-0.85, 0.65) * hthick

    # Compensate stroke angle by -10 degrees so hairs follow the horizontal screen-space brow ridge
    if tn_s < 0.18:
      angle_deg = rng.uniform(28.0, 62.0) * (1.0 - tn_s / 0.18) + rng.uniform(2.0, 12.0) * (tn_s / 0.18)
    elif tn_s < 0.68:
      angle_deg = rng.uniform(-2.0, 10.0) * (1.0 - (tn_s - 0.18) / 0.50) + rng.uniform(-16.0, -4.0) * ((tn_s - 0.18) / 0.50)
    else:
      angle_deg = rng.uniform(-34.0, -14.0)

    angle_rad = math.radians(angle_deg)
    length_u = rng.uniform(0.0060, 0.0105) * (1.0 - 0.32 * tn_s)
    du_step = math.cos(angle_rad) * length_u * sign
    dv_step = math.sin(angle_rad) * length_u * 1.35

    u_start = 0.5 + sign * u0_rel
    v_start = v0
    u_end = u_start + du_step
    v_end = v_start + dv_step

    x0, y0 = u_start * W, v_start * H
    x1, y1 = u_end * W, v_end * H
    steps = int(max(abs(x1 - x0), abs(y1 - y0)) * 2.0) + 2
    stroke_opacity = rng.uniform(0.60, 0.95)
    c_r = rng.uniform(0.010, 0.020)
    c_g = c_r * 0.82
    c_b = c_r * 0.72
    radius_px = rng.uniform(0.90, 1.50)

    for s in range(steps + 1):
      frac = s / steps
      taper = math.sin(frac * math.pi) ** 0.65 * (1.0 - 0.45 * frac)
      px_f = x0 + (x1 - x0) * frac
      py_f = y0 + (y1 - y0) * frac + math.sin(frac * math.pi) * 1.0
      ix = int(round(px_f))
      iy = int(round(py_f))
      for dy in range(-2, 3):
        for dx in range(-2, 3):
          xx, yy = ix + dx, iy + dy
          if 0 <= xx < W and 0 <= yy < H:
            d = math.hypot(xx - px_f, yy - py_f)
            if d < radius_px:
              w_px = (1.0 - d / radius_px) * stroke_opacity * taper
              if w_px > 0.01:
                old_a = rgba[yy, xx, 3]
                out_a = old_a + w_px * (1.0 - old_a)
                rgba[yy, xx, 0] = (rgba[yy, xx, 0] * old_a + c_r * w_px * (1.0 - old_a)) / max(out_a, 1e-5)
                rgba[yy, xx, 1] = (rgba[yy, xx, 1] * old_a + c_g * w_px * (1.0 - old_a)) / max(out_a, 1e-5)
                rgba[yy, xx, 2] = (rgba[yy, xx, 2] * old_a + c_b * w_px * (1.0 - old_a)) / max(out_a, 1e-5)
                rgba[yy, xx, 3] = out_a


draw_eyebrow(is_left=True)
draw_eyebrow(is_left=False)

# --- C. SUBTLE MASCULINE JAW/CHIN MICRO-STUBBLE ---
lip_elli = np.sqrt((du / 0.064) ** 2 + ((V - 0.414) / 0.048) ** 2)
not_lips = smoothstep(0.88, 1.18, lip_elli)

mustache_zone = smoothstep(0.058, 0.035, du) * smoothstep(0.428, 0.442, V) * smoothstep(0.472, 0.455, V)
jaw_top_v = 0.380 + 0.155 * smoothstep(0.050, 0.175, du)
jaw_zone = (
    smoothstep(0.205, 0.135, du)
    * smoothstep(0.245, 0.310, V)
    * smoothstep(jaw_top_v + 0.035, jaw_top_v - 0.020, V)
)
stubble_mask = np.clip((mustache_zone * 0.85 + jaw_zone * 0.75) * not_lips, 0.0, 1.0)
stubble_dots = np.clip((noise_fine - 0.835) * 8.0, 0.0, 1.0) * stubble_mask * 0.35
mask_s = stubble_dots > 0.005
old_a = rgba[mask_s, 3]
new_a = old_a + stubble_dots[mask_s] * (1.0 - old_a)
rgba[mask_s, 0] = (rgba[mask_s, 0] * old_a + 0.018 * stubble_dots[mask_s] * (1.0 - old_a)) / np.maximum(new_a, 1e-5)
rgba[mask_s, 1] = (rgba[mask_s, 1] * old_a + 0.015 * stubble_dots[mask_s] * (1.0 - old_a)) / np.maximum(new_a, 1e-5)
rgba[mask_s, 2] = (rgba[mask_s, 2] * old_a + 0.013 * stubble_dots[mask_s] * (1.0 - old_a)) / np.maximum(new_a, 1e-5)
rgba[mask_s, 3] = new_a

tex_path = "/Users/pavelnovosad/Desktop/Test/mblab_assets/textures/athlete_face_details.png"
img = bpy.data.images.get("Athlete_Face_Details")
if img is None:
  img = bpy.data.images.load(tex_path)
if list(img.size) != [W, H]:
  img.scale(W, H)
img.pixels.foreach_set(rgba.ravel())
img.save_render(tex_path)
img.reload()
print("Saved V2 4096x4096 Athlete_Face_Details to:", tex_path)
