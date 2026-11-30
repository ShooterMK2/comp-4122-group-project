"""Generate a borderless portrait-plate backdrop for the Player Card avatar.

Worn leather fill only — no stitch frame or rivets. The host UI (or panel)
owns chrome; this plate is just the textured field behind the character.
"""
from __future__ import annotations

import random
from pathlib import Path

from PIL import Image, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui" / "inventory" / "player_portrait_plate.png"
# Matches Player Card AVATAR_SIZE aspect (~120x148) at 2x for crisp nearest scaling.
W, H = 240, 296
RNG = random.Random(4122)


def _lerp(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
	return (
		int(a[0] + (b[0] - a[0]) * t),
		int(a[1] + (b[1] - a[1]) * t),
		int(a[2] + (b[2] - a[2]) * t),
	)


def main() -> None:
	img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	px = img.load()
	top = (92, 68, 48)
	bot = (48, 34, 24)
	for y in range(H):
		ty = y / max(1, H - 1)
		base = _lerp(top, bot, ty)
		for x in range(W):
			scrape = ((x * 3 + y * 5) % 17) - 8
			n = RNG.randint(-10, 10) + scrape // 2
			nx = abs(x - W * 0.5) / (W * 0.5)
			ny = abs(y - H * 0.5) / (H * 0.5)
			vig = 1.0 - 0.18 * max(nx, ny) ** 1.6
			r = max(0, min(255, int((base[0] + n) * vig)))
			g = max(0, min(255, int((base[1] + n * 0.85) * vig)))
			b = max(0, min(255, int((base[2] + n * 0.7) * vig)))
			px[x, y] = (r, g, b, 255)

	img = img.filter(ImageFilter.BoxBlur(0.6))

	# Soft upper-right warmth (no hard edge chrome).
	wash = Image.new("RGBA", (W, H), (0, 0, 0, 0))
	wpx = wash.load()
	for y in range(H):
		for x in range(W):
			dx = (x / W) - 0.72
			dy = (y / H) - 0.18
			d = (dx * dx + dy * dy) ** 0.5
			a = max(0, min(255, int(36 * (1.0 - min(1.0, d / 0.75)))))
			if a > 0:
				wpx[x, y] = (210, 170, 90, a)
	img = Image.alpha_composite(img, wash)

	OUT.parent.mkdir(parents=True, exist_ok=True)
	img.save(OUT)
	print(f"wrote {OUT}")


if __name__ == "__main__":
	main()
