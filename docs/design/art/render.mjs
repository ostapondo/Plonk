// Renders the pictures in this directory to PNG with headless Chrome.
//
//   node docs/design/art/render.mjs            all of them
//   node docs/design/art/render.mjs card-menu  the ones whose name matches
//
// CHROME names another Chromium when Google Chrome is not in /Applications.
// No dependencies: the last step packs Chrome's PNG again with node's zlib,
// which loses nothing and saves a third or more.
import { execFileSync } from "node:child_process";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { constants, crc32, deflateSync, inflateSync } from "node:zlib";

const here = dirname(fileURLToPath(import.meta.url));
const docs = join(here, "../..");
const chrome = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";

// name, source, width, height, scale, output under docs/
const pictures = [
	["hero", "hero.html", 1600, 900, 2, "brand-hero.png"],
	["social", "hero.html#social", 1280, 640, 1, "social-preview.png"],
	["logo", "logo.html", 400, 400, 1, "logo-400.png"],
	["card-zones", "card-zones.html", 800, 560, 2, "card-zones.png"],
	["card-capture", "card-capture.html", 800, 560, 2, "card-capture.png"],
	["card-menu", "card-menu.html", 800, 560, 2, "card-menu.png"],
	["card-agents", "card-agents.html", 800, 560, 2, "card-agents.png"],
	["flow", "flow.html", 1200, 280, 2, "flow.png"],
];

function chunk(type, data) {
	const body = Buffer.concat([Buffer.from(type), data]);
	const out = Buffer.alloc(body.length + 8);
	out.writeUInt32BE(data.length, 0);
	body.copy(out, 4);
	out.writeUInt32BE(crc32(body), body.length + 4);
	return out;
}

const paeth = (a, b, c) => {
	const p = a + b - c;
	const [pa, pb, pc] = [Math.abs(p - a), Math.abs(p - b), Math.abs(p - c)];
	return pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
};
const predict = [() => 0, (a) => a, (a, b) => b, (a, b) => (a + b) >> 1, paeth];

/** Unfilters the pixels, drops an alpha channel nothing uses, filters and deflates again. */
function repack(png) {
	let [width, height, colour] = [0, 0, 0];
	const parts = [];
	for (let at = 8; at < png.length; ) {
		const size = png.readUInt32BE(at);
		const type = png.toString("latin1", at + 4, at + 8);
		const data = png.subarray(at + 8, at + 8 + size);
		if (type === "IHDR") [width, height, colour] = [data.readUInt32BE(0), data.readUInt32BE(4), data[9]];
		if (type === "IDAT") parts.push(data);
		at += size + 12;
	}
	let bytes = colour === 6 ? 4 : 3;
	const raw = inflateSync(Buffer.concat(parts));
	let pixels = Buffer.alloc(width * height * bytes);
	const stride = width * bytes;
	for (let y = 0; y < height; y++) {
		const filter = predict[raw[y * (stride + 1)]];
		for (let x = 0; x < stride; x++) {
			const i = y * stride + x;
			const a = x >= bytes ? pixels[i - bytes] : 0;
			const b = y ? pixels[i - stride] : 0;
			const c = x >= bytes && y ? pixels[i - stride - bytes] : 0;
			pixels[i] = raw[y * (stride + 1) + 1 + x] + filter(a, b, c);
		}
	}
	if (bytes === 4 && pixels.every((value, i) => i % 4 !== 3 || value === 255)) {
		pixels = pixels.filter((_, i) => i % 4 !== 3);
		bytes = 3;
	}
	const row = width * bytes;
	const encode = (choose) => {
		const out = Buffer.alloc(height * (row + 1));
		for (let y = 0; y < height; y++) {
			let best = null;
			for (const kind of choose) {
				const line = Buffer.alloc(row + 1);
				line[0] = kind;
				let cost = 0;
				for (let x = 0; x < row; x++) {
					const i = y * row + x;
					const a = x >= bytes ? pixels[i - bytes] : 0;
					const b = y ? pixels[i - row] : 0;
					const c = x >= bytes && y ? pixels[i - row - bytes] : 0;
					const value = (pixels[i] - predict[kind](a, b, c)) & 255;
					line[x + 1] = value;
					cost += value < 128 ? value : 256 - value;
				}
				if (!best || cost < best.cost) best = { cost, line };
			}
			best.line.copy(out, y * (row + 1));
		}
		return deflateSync(out, { level: 9, memLevel: 9, strategy: constants.Z_DEFAULT_STRATEGY });
	};
	const packed = [[0], [2], [0, 1, 2, 3, 4]].map(encode).sort((a, b) => a.length - b.length)[0];
	const header = Buffer.alloc(13);
	header.writeUInt32BE(width, 0);
	header.writeUInt32BE(height, 4);
	header.set([8, bytes === 4 ? 6 : 2, 0, 0, 0], 8);
	return Buffer.concat([
		png.subarray(0, 8),
		chunk("IHDR", header),
		chunk("IDAT", packed),
		chunk("IEND", Buffer.alloc(0)),
	]);
}

const wanted = process.argv.slice(2);
const profile = mkdtempSync(join(tmpdir(), "plonk-art-"));
try {
	for (const [name, source, width, height, scale, output] of pictures) {
		if (wanted.length && !wanted.some((word) => name.includes(word))) continue;
		const [file, hash] = source.split("#");
		const shot = join(profile, `${name}.png`);
		execFileSync(
			chrome,
			[
				"--headless=new",
				"--disable-gpu",
				"--hide-scrollbars",
				"--no-first-run",
				`--user-data-dir=${join(profile, "chrome")}`,
				"--default-background-color=00000000",
				`--force-device-scale-factor=${scale}`,
				`--window-size=${width},${height}`,
				`--screenshot=${shot}`,
				pathToFileURL(join(here, file)).href + (hash ? `#${hash}` : ""),
			],
			{ stdio: "ignore" },
		);
		const before = readFileSync(shot);
		const after = repack(before);
		writeFileSync(join(docs, output), after.length < before.length ? after : before);
		console.log(`${output} ${width * scale}x${height * scale} ${Math.round(after.length / 1024)} KB`);
	}
} finally {
	rmSync(profile, { recursive: true, force: true, maxRetries: 5 });
}
