"""Convert generated stat-source icons to single-color transparent silhouettes."""
from __future__ import annotations

from pathlib import Path

from PIL import Image

SRC_DIR = Path(
	r"C:\Users\123\.cursor\projects\c-Users-123-Documents-GitHub-comp-4122-group-project\assets"
)
OUT_DIR = Path(__file__).resolve().parents[1] / "assets" / "icons" / "stats"
SIZE = 128

JOBS = [
	("stat_base_character.jpg", "base_character.png"),
	("stat_equip_gear.jpg", "equip_gear.png"),
	("stat_item_permanent.jpg", "item_permanent.png"),
]


def _to_silhouette(src: Path, dst_name: str) -> None:
	im = Image.open(src).convert("RGBA")
	px = im.load()
	w, h = im.size
	out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
	op = out.load()
	for y in range(h):
		for x in range(w):
			r, g, b, _a = px[x, y]
			# Drop near-white studio background.
			if r > 230 and g > 230 and b > 230:
				continue
			if r > 210 and g > 210 and b > 210 and abs(r - g) < 12 and abs(g - b) < 12:
				continue
			op[x, y] = (255, 255, 255, 255)
	bbox = out.split()[3].getbbox()
	if bbox:
		out = out.crop(bbox)
	ow, oh = out.size
	pad = int(SIZE * 0.08)
	scale = min((SIZE - 2 * pad) / max(1, ow), (SIZE - 2 * pad) / max(1, oh))
	nw, nh = max(1, int(ow * scale)), max(1, int(oh * scale))
	out = out.resize((nw, nh), Image.Resampling.NEAREST)
	canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
	canvas.paste(out, ((SIZE - nw) // 2, (SIZE - nh) // 2), out)
	OUT_DIR.mkdir(parents=True, exist_ok=True)
	path = OUT_DIR / dst_name
	canvas.save(path)
	print(f"wrote {path}")


def main() -> None:
	for src_name, dst_name in JOBS:
		_to_silhouette(SRC_DIR / src_name, dst_name)


if __name__ == "__main__":
	main()
