HealthMore / 衡记: balanced-light/dark glass revision
Source: original HealthSet saturated-heart 3D source (2026-12-28), original 29,940-triangle geometry; OBJ SHA-256 unchanged.
Build: g++ -O3 -std=c++17 -pthread render.cpp -o render
Run: ./render 1024 32
Outputs: light.ppm, dark.ppm; convert to 8-bit RGB PNG.
Camera, mirrored analytic Bezier contour, bevels, plate thickness, spacing and offsets are unchanged.
Both modes are traced at once from identical rays, refraction index 1.52, absorption coefficients, roughness and surface scattering mix. The dark matte is truly #08090B, including transmitted background rather than a post-render matte replacement. Exposure of the studio diffuse fill is balanced to compensate for the different surroundings, not separate material transparency settings. The light transmitted studio backdrop is 0.81 in linear radiance while direct view remains white. No overlays, outlines or image-space shape changes.
