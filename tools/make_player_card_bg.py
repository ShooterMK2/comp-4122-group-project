"""Generate a borderless Player Card panel background.

Dark wood / leather field matching the portrait plate — no metal frame,
rivets, or black matte corners (those fight StyleBox scaling).
"""
from __future__ import annotations

import random
from pathlib import Path

from PIL import Image, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui" / "inventory" / "player_card_bg.png"
# Matches Player Card PANEL_SIZE (820x560) at ~1x; Godot scales as needed.
W, H = 820, 560
RNG = random.Random(4122)


def _lerp(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
	return (
		int(a[0] + (b[0] - a[0]) * t),
		int(a[1] + (b[1] - a[1]) * t),
		int(a[2] + (b[2] - a[2]) * t),
	)


def main() -> None:
	img = Image.new("RGBA", (W, H), (0, 0, 0, 255))
	px = img.load()
	# Slightly cooler / darker than the portrait plate so the avatar plate pops.
	top = (78, 58, 42)
	bot = (36, 26, 20)
	for y in range(H):
		ty = y / max(1, H - 1)
		base = _lerp(top, bot, ty * 0.85)
		for x in range(W):
			# Horizontal wood grain bias.
			grain = ((x + y * 3) % 23) - 11
			n = RNG.randint(-8, 8) + grain // 3
			nx = abs(x - W * 0.5) / (W * 0.5)
			ny = abs(y - H * 0.5) / (H * 0.5)
			vig = 1.0 - 0.14 * max(nx * 0.7, ny) ** 1.4
			r = max(0, min(255, int((base[0] + n) * vig)))
			g = max(0, min(255, int((base[1] + n * 0.85) * vig)))
			b = max(0, min(255, int((base[2] + n * 0.7) * vig)))
			px[x, y] = (r, g, b, 255)

	img = img.filter(ImageFilter.BoxBlur(0.5))

	# Soft corner warmth — no hard chrome.
	wash = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	wpx = wash.load()
	for y in range(H):
		for x in range(W):
			# Gentle ember-ish glow near left/right mid edges (inventory vibe, borderless).
			dl = ((x / W) - 0.08) ** 2 + ((y / H) - 0.55) ** 2
			dr = ((x / W) - 0.92) ** 2 + ((y / H) - 0.55) ** 2
			d = min(dl, dr) ** 0.5
			a = max(0, min(255, int(22 * (1.0 - min(1.0, d / 0.42)))))
			if a > 0:
				wpx[x, y] = (200, 140, 70, a)
	img = Image.alpha_composite(img, wash)

	OUT.parent.mkdir(parents=True, exist_ok=True)
	img.save(OUT)
	print(f"wrote {OUT}")


if __name__ == "__main__":
	main()
