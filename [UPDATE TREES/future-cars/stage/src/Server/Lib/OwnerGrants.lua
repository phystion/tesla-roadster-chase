--!strict
-- OwnerGrants: items named accounts own on every join (owned, never equipped). SERVER ONLY. CodeService gives them each time the
-- player's profile loads (DataService:OnProfileReady), live and in Studio tests (where every join is a fresh profile).
-- Rows: [UserId] = { { slot, item id }, ... } (Config.Cosmetics).
-- 2026-11-07, user: "make me have Cedar_rb both of the admin paints so i can see what it looks like" (read as the Admin Blue paint
-- and the new Admin Blue trail: the two Admin Blue items).
return {
	[79943553] = { -- Cedar_RB
		{ "Paint", "Blaze" }, -- Admin Blue (Admin Abuse's run prize)
		{ "Trail", "AdminBlue" }, -- Admin Blue trail (reward code ROADSTERADMIN1)
	},
}
