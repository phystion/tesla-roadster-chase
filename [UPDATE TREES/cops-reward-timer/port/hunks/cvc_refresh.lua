		-- [TAG] (crews, ported 2026-11-06 from the cops reward timer local copy; user: crew tag "Over their car too"): the
		-- owner's crew tag right before the name, from the server's player attribute CrewTag; its brackets blue (user: "I
		-- dont like the nametag either should be [] brackets in blue": RichText, CrewConfig.tagRich)
		local tag = owner:GetAttribute("CrewTag")
		local tagged = type(tag) == "string" and tag ~= ""
		local lead = if aurora then AURORA_TAG else ""
		label.RichText = true
		label.Text = lead .. (if tagged then CrewConfig.tagRich(tag) .. " " else "") .. CrewConfig.richEscape(owner.DisplayName)
