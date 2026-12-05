	-- each crew's name / tag / size, all read at once (with a cold cache this is up to Top.Count store reads, which one
	-- after another would keep the player waiting several seconds)
	local infos, left = {}, #list
	for k, e in list do
		task.spawn(function()
			local okI, i = pcall(infoOf, tostring(e.key))
			infos[k] = if okI then i else nil
			left -= 1
		end)
	end
	local giveUp = os.clock() + 15
	while left > 0 and os.clock() < giveUp do
		task.wait()
	end
	local rows = {}
	for k, e in list do
		local i = infos[k]
		if i then
			table.insert(rows, { rank = #rows + 1, id = tostring(e.key), name = i.name, tag = i.tag, n = i.n, total = tonumber(e.value) or 0 })
		end
	end
	top.rows, top.at = rows, os.clock()
