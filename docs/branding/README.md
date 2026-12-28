# HealthMore brand assets

- `icon-light.png`, `icon-dark.png`: the approved 3D stacked-heart app icon, resized without changing its artwork to 256 × 256 for the six-language README headers and website brand.
- `favicon-light.png`, `favicon-dark.png`: the same approved icons at 64 × 64 for browser tabs.
- The website generator copies these four files into `assets/`. Site and README choose the dark variant using `prefers-color-scheme`, with light fallback. The HTML also includes the light Apple touch icon.
- Update the website and documentation derivatives whenever the official native icon changes; do not substitute a placeholder or generate a new visual design without approval.
