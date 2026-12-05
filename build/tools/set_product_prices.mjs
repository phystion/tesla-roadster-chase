// Set developer product base prices through Open Cloud, then read them back.
// Usage (Node 18+; the key only ever comes from the environment, never a file):
//   ROBLOX_OPEN_CLOUD_API_KEY=... node build/tools/set_product_prices.mjs Engine_Sport=25 Engine_Race=75
// Product keys are ProgressConfig.Products keys; their ids are read from src/Shared/ProgressConfig.lua.
// Open Cloud allows about 5 writes a minute (memory: roblox-opencloud-dev-products), so writes are
// spaced; managed (regional) pricing stays as it is.
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const UNIVERSE = "10772217708";
const BASE = `https://apis.roblox.com/developer-products/v2/universes/${UNIVERSE}/developer-products`;
const key = process.env.ROBLOX_OPEN_CLOUD_API_KEY;
if (!key) {
	console.error("ROBLOX_OPEN_CLOUD_API_KEY is not set");
	process.exit(1);
}

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const lua = readFileSync(join(root, "src", "Shared", "ProgressConfig.lua"), "utf8");
const ids = {};
for (const m of lua.matchAll(/^\s*(\w+)\s*=\s*\{\s*id\s*=\s*(\d+)/gm)) {
	ids[m[1]] = m[2];
}

const wanted = process.argv.slice(2).map((a) => {
	const [name, price] = a.split("=");
	if (!ids[name] || !/^\d+$/.test(price || "")) {
		console.error(`bad argument ${a} (known products: ${Object.keys(ids).join(", ")})`);
		process.exit(1);
	}
	return { name, id: ids[name], price: Number(price) };
});

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

for (const [i, w] of wanted.entries()) {
	if (i > 0) await sleep(2500);
	const form = new FormData();
	form.append("price", String(w.price));
	const res = await fetch(`${BASE}/${w.id}`, { method: "PATCH", headers: { "x-api-key": key }, body: form });
	const body = await res.text();
	console.log(`PATCH ${w.name} (${w.id}) price=${w.price}: ${res.status} ${body.slice(0, 300)}`);
}

// read back
await sleep(1500);
const want = new Set(wanted.map((w) => w.id));
let token = "";
const seen = [];
for (let page = 0; page < 10; page++) {
	const url = `${BASE}/creator?pageSize=50${token ? `&pageToken=${encodeURIComponent(token)}` : ""}`;
	const res = await fetch(url, { headers: { "x-api-key": key } });
	if (!res.ok) {
		console.log(`GET list: ${res.status} ${(await res.text()).slice(0, 300)}`);
		break;
	}
	const data = await res.json();
	const list = data.developerProducts || data.developerProductConfigs || data.data || [];
	for (const p of list) {
		const pid = String(p.productId ?? p.id ?? "");
		if (want.has(pid)) {
			seen.push(pid);
			const { iconImageAssetId, ...rest } = p;
			console.log(`READ ${pid}: ${JSON.stringify(rest)}`);
		}
	}
	token = data.nextPageToken || "";
	if (!token) break;
}
for (const w of wanted) {
	if (!seen.includes(w.id)) console.log(`READ ${w.name} (${w.id}): not found in the list`);
}
