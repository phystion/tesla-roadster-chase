// The Neon Rider game pass on the game's universe, through Open Cloud. Node 22 (fetch + FormData).
// The key comes ONLY from the environment variable ROBLOX_OPEN_CLOUD_API_KEY of the shell that runs this (never a file, never an
// argument); it needs game-pass read + write for the experience.
//   node make_pass.mjs            lists the universe's passes (no change)
//   node make_pass.mjs --create   creates "Neon Rider" at 1,250 Robux, NOT for sale (it goes on sale when the bike ships), once:
//                                 refused if a pass of that name exists
const UNIVERSE = 10772217708; // Tesla Roadster Chase
const NAME = "Neon Rider";
const PRICE = 1250;
const BASE = `https://apis.roblox.com/game-passes/v1/universes/${UNIVERSE}/game-passes`;
const key = process.env.ROBLOX_OPEN_CLOUD_API_KEY;
if (!key) {
	console.error("ROBLOX_OPEN_CLOUD_API_KEY is not set in this shell.");
	process.exit(1);
}

const list = await fetch(`${BASE}/creator?pageSize=100`, { headers: { "x-api-key": key } });
if (!list.ok) {
	console.error("list failed:", list.status, await list.text());
	process.exit(1);
}
const passes = (await list.json()).gamePasses ?? [];
for (const p of passes) console.log(p.gamePassId ?? p.id, JSON.stringify(p.name), p.priceInformation?.defaultPriceInRobux ?? p.price, p.isForSale);

if (process.argv.includes("--create")) {
	if (passes.some((p) => p.name === NAME)) {
		console.error(`STOP: a pass named "${NAME}" already exists; nothing created.`);
		process.exit(1);
	}
	const form = new FormData();
	form.set("name", NAME);
	form.set("description", "The Neon Rider bike.");
	form.set("price", String(PRICE));
	form.set("isForSale", "false");
	const res = await fetch(BASE, { method: "POST", headers: { "x-api-key": key }, body: form });
	const text = await res.text();
	if (!res.ok) {
		console.error("STOP: create failed:", res.status, text);
		process.exit(1);
	}
	console.log("CREATED", text);
}
