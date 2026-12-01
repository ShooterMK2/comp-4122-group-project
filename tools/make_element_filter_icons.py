"""Extract glyph-only element icons from board tiles for deck filter buttons."""
from __future__ import annotations

from collections import Counter, deque
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "assets" / "textures" / "tiles"
OUT = ROOT / "assets" / "icons" / "elements"
SIZE = 64


def _dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> int:
	return abs(a[0] - b[0]) + abs(a[1] - b[1]) + abs(a[2] - b[2])


def _save(name: str, img: Image.Image) -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	alpha = img.split()[3]
	bbox = alpha.getbbox()
	if bbox:
		img = img.crop(bbox)
	ow, oh = img.size
	side = max(ow, oh)
	canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
	canvas.paste(img, ((side - ow) // 2, (side - oh) // 2), img)
	canvas = canvas.resize((SIZE, SIZE), Image.Resampling.NEAREST)
	path = OUT / name
	canvas.save(path)
	print(f"wrote {path}")


def _extract_generic(src_name: str, dst_name: str) -> None:
	im = Image.open(SRC / src_name).convert("RGBA")
	w, h = im.size
	px = im.load()
	seeds: list[tuple[int, int]] = []
	for x in range(w):
		seeds.append((x, 0))
		seeds.append((x, h - 1))
	for y in range(h):
		seeds.append((0, y))
		seeds.append((w - 1, y))
	for fx in (0.12, 0.18, 0.22, 0.5, 0.78, 0.82, 0.88):
		for fy in (0.12, 0.18, 0.22, 0.5, 0.78, 0.82, 0.88):
			if abs(fx - 0.5) < 0.2 and abs(fy - 0.5) < 0.2:
				continue
			seeds.append((int(w * fx), int(h * fy)))
	uniq: list[tuple[int, int, int]] = []
	for x, y in seeds:
		r, g, b, a = px[x, y]
		if a < 10:
			continue
		c = (r, g, b)
		if not any(_dist(c, u) <= 18 for u in uniq):
			uniq.append(c)
	out = im.copy()
	op = out.load()
	seen = [[False] * w for _ in range(h)]
	q: deque[tuple[int, int]] = deque()
	for x, y in seeds:
		if not seen[y][x]:
			seen[y][x] = True
			q.append((x, y))
	while q:
		x, y = q.popleft()
		r, g, b, a = px[x, y]
		if a < 10 or any(_dist((r, g, b), sc) <= 32 for sc in uniq):
			op[x, y] = (0, 0, 0, 0)
			for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
				if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx]:
					seen[ny][nx] = True
					q.append((nx, ny))
	for y in range(h):
		for x in range(w):
			r, g, b, a = op[x, y]
			if a and _dist((r, g, b), (4, 14, 56)) <= 40 and r < 40 and b > r:
				op[x, y] = (0, 0, 0, 0)
	_save(dst_name, out)


def _extract_universal() -> None:
	im = Image.open(SRC / "tile_universal.png").convert("RGBA")
	w, h = im.size
	px = im.load()
	out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	op = out.load()
	star = [[False] * w for _ in range(h)]
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a < 10:
				continue
			if r > 180 and g > 180 and b > 180:
				star[y][x] = True
				op[x, y] = (r, g, b, 255)
	for y in range(h):
		for x in range(w):
			if not star[y][x]:
				continue
			for nx, ny in (
				(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1),
				(x - 1, y - 1), (x + 1, y - 1), (x - 1, y + 1), (x + 1, y + 1),
			):
				if 0 <= nx < w and 0 <= ny < h and op[nx, ny][3] == 0:
					r, g, b, a = px[nx, ny]
					if a > 10 and r < 80 and g < 80 and b < 100:
						op[nx, ny] = (r, g, b, 255)
	_save("universal.png", out)


def _extract_dark() -> None:
	im = Image.open(SRC / "tile_dark.png").convert("RGBA")
	w, h = im.size
	px = im.load()
	samples = []
	for fx, fy in (
		(0.18, 0.18), (0.82, 0.18), (0.18, 0.82), (0.82, 0.82),
	):
		samples.append(px[int(w * fx), int(h * fy)][:3])
	fill = Counter(samples).most_common(1)[0][0]
	navy = (4, 14, 56)
	seeds: list[tuple[int, int]] = []
	for y in range(int(h * 0.25), int(h * 0.75)):
		for x in range(int(w * 0.25), int(w * 0.75)):
			r, g, b, a = px[x, y]
			if a < 10:
				continue
			if _dist((r, g, b), fill) <= 30:
				continue
			if _dist((r, g, b), navy) <= 40:
				continue
			if b > 80 and r > 40 and g < 120:
				seeds.append((x, y))
	keep = [[False] * w for _ in range(h)]
	q: deque[tuple[int, int]] = deque()
	for x, y in seeds:
		if not keep[y][x]:
			keep[y][x] = True
			q.append((x, y))
	while q:
		x, y = q.popleft()
		for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
			if 0 <= nx < w and 0 <= ny < h and not keep[ny][nx]:
				r, g, b, a = px[nx, ny]
				if a < 10:
					continue
				if _dist((r, g, b), fill) <= 28:
					continue
				if _dist((r, g, b), navy) <= 35:
					continue
				dx = nx - w * 0.5
				dy = ny - h * 0.5
				if (dx * dx + dy * dy) ** 0.5 > w * 0.42:
					continue
				keep[ny][nx] = True
				q.append((nx, ny))
	out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	op = out.load()
	for y in range(h):
		for x in range(w):
			if keep[y][x]:
				op[x, y] = px[x, y]
	_save("dark.png", out)


def main() -> None:
	for name in ("fire", "ice", "earth", "wind", "lightning"):
		_extract_generic(f"tile_{name}.png", f"{name}.png")
	_extract_dark()
	_extract_universal()


if __name__ == "__main__":
	main()
