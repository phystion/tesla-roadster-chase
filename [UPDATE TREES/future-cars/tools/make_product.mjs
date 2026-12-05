// Devlo X's Robux developer product on the game's universe, through Open Cloud. Node 22 (fetch + FormData + Blob).
// The key comes ONLY from the environment variable ROBLOX_OPEN_CLOUD_API_KEY of the shell that runs this (never a file, never an
// argument); it needs developer-product read + write for the experience.
//   node make_product.mjs            lists the universe's products as Roblox returns them (no change)
//   node make_product.mjs --create   creates "Devlo X" at 1,250 Robux, for sale, with the car's card picture, ONCE: refused if a product
//                                    of that name exists. One POST, never retried: on any failure it stops and prints the answer.
// Then: ProgressConfig.Products.Body_Devlo.id = the printed productId.
import { readFile } from "node:fs/promises";
import { fileURLToPath } from "node:url";

const UNIVERSE = 10772217708; // Tesla Roadster Chase
const NAME = "Devlo X";
const PRICE = 1250;
const IMAGE = fileURLToPath(new URL("../../../assets/icons/cardart/body_devlo.png", import.meta.url));
const BASE = `https://apis.roblox.com/developer-products/v2/universes/${UNIVERSE}/developer-products`;
const key = process.env.ROBLOX_OPEN_CLOUD_API_KEY;
if (!key) {
	console.error("ROBLOX_OPEN_CLOUD_API_KEY is not set in this shell.");
	process.exit(1);
}

async function list() {
	const all = [];
	let token = "";
	do {
		const res = await fetch(`${BASE}/creator?pageSize=100${token ? `&pageToken=${encodeURIComponent(token)}` : ""}`, { headers: { "x-api-key": key } });
		if (!res.ok) {
			console.error("list failed:", res.status, await res.text());
			process.exit(1);
		}
		const body = await res.json();
		all.push(...(body.developerProducts ?? []));
		token = body.nextPageToken ?? "";
	} while (token);
	return all;
}

const products = await list();
for (const p of products) console.log(JSON.stringify(p));
console.log(products.length, "products");

if (process.argv.includes("--create")) {
	if (products.some((p) => p.name === NAME)) {
		console.error(`STOP: a product named "${NAME}" already exists; nothing created.`);
		process.exit(1);
	}
	const form = new FormData();
	form.set("name", NAME);
	form.set("description", "The Devlo X car.");
	form.set("price", String(PRICE));
	form.set("isForSale", "true");
	// regional pricing on, as on the game's other products (their priceInformation.enabledFeatures in the listing above)
	form.set("isRegionalPricingEnabled", "true");
	form.set("imageFile", new Blob([await readFile(IMAGE)], { type: "image/png" }), "body_devlo.png");
	const res = await fetch(BASE, { method: "POST", headers: { "x-api-key": key }, body: form });
	const text = await res.text();
	if (!res.ok) {
		console.error("STOP: create failed:", res.status, text);
		process.exit(1);
	}
	console.log("CREATED", text);
	const made = (await list()).find((p) => p.name === NAME);
	console.log("READ BACK", JSON.stringify(made));
}
