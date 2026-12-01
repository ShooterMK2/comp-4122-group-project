"""Convert generated slot icons into black transparent PNGs for inventory empty slots."""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

SRC_DIR = Path(
	r"C:\Users\123\.cursor\projects\c-Users-123-Documents-GitHub-comp-4122-group-project\assets"
)
OUT_DIR = Path(__file__).resolve().parents[1] / "assets" / "icons" / "slots"
SIZE = 128


def _save(name: str, img: Image.Image) -> None:
	OUT_DIR.mkdir(parents=True, exist_ok=True)
	path = OUT_DIR / name
	img.save(path)
	print(f"wrote {path}")


def _from_photo(src_name: str, dst_name: str, max_filter: int = 7) -> None:
	src = SRC_DIR / src_name
	im = Image.open(src).convert("L")
	mask = im.point(lambda v: 255 if v < 200 else 0)
	if max_filter > 1:
		mask = mask.filter(ImageFilter.MaxFilter(max_filter))
	bbox = mask.getbbox()
	if bbox:
		mask = mask.crop(bbox)
	pad = int(SIZE * 0.1)
	ow, oh = mask.size
	scale = min((SIZE - 2 * pad) / ow, (SIZE - 2 * pad) / oh)
	nw = max(1, int(ow * scale))
	nh = max(1, int(oh * scale))
	mask = mask.resize((nw, nh), Image.Resampling.NEAREST).point(
		lambda v: 255 if v > 128 else 0
	)
	canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
	solid = Image.new("RGBA", (nw, nh), (0, 0, 0, 255))
	canvas.paste(solid, ((SIZE - nw) // 2, (SIZE - nh) // 2), mask)
	_save(dst_name, canvas)


def _make_staff() -> None:
	"""Thick, readable wizard-staff silhouette (photo shaft is too thin at 128px)."""
	img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
	d = ImageDraw.Draw(img)
	cx = 64
	d.polygon([(cx, 10), (cx + 16, 28), (cx, 44), (cx - 16, 28)], fill=(0, 0, 0, 255))
	d.polygon([(cx - 16, 28), (cx - 26, 34), (cx - 10, 40)], fill=(0, 0, 0, 255))
	d.polygon([(cx + 16, 28), (cx + 26, 34), (cx + 10, 40)], fill=(0, 0, 0, 255))
	d.rectangle([cx - 5, 40, cx + 5, 108], fill=(0, 0, 0, 255))
	d.ellipse([cx - 10, 104, cx + 10, 120], fill=(0, 0, 0, 255))
	_save("weapon_staff.png", img)


def main() -> None:
	_make_staff()
	_from_photo("slot_armour_chest.jpg", "armour_chest.png", 7)
	_from_photo("slot_accessory_necklace.jpg", "accessory_necklace.png", 13)
	_from_photo("slot_alt_armour_gloves_shoes.jpg", "alt_armour_gloves_shoes.png", 7)


if __name__ == "__main__":
	main()
