# ClickGrid logo

The emblem was created with the built-in image generation tool. Exact prompt:

> Use case: logo-brand. Create an original square logo emblem for ClickGrid, a fantasy game addon that displays mouse-click bindings in a grid. On a near-black dark background, combine a clearly recognizable computer mouse silhouette with a small, unmistakable 3-by-3 grid of nine large square cells. A few cells glow green, red, and purple; use warm gold for the grid header or trim. Bold simple shapes, strong contrast, polished fantasy-interface feel, centered composition, recognizable when reduced to 64 by 64 pixels. No text, no letters, no numbers, no watermark. Original design: do not imitate Blizzard or any other company's logos or artwork, and do not include World of Warcraft artwork.

## Export and script edits

The generated 1254×1254 image was resized with Pillow's Lanczos resampling to produce `logo-1024.png` and `logo-400.png`. The generated artwork itself was not retouched.

The 1200×400 wordmark was composed using Pillow: the same image was resized to 380×380 and placed at (12, 10) on a black canvas. The exact text `ClickGrid` was drawn at 130 pixels using Source Serif 4 Bold, in gold with a dark gold outline and offset shadow. No image generation prompt was used for the wordmark lettering. The export was made with a one-off script; no existing scripts were edited.

The files were opened for visual inspection, including the emblem reduced to 64×64 and the wordmark checked for spelling.
