				-- close the loop on the first boundary: shift the arrival there by d (> 0 slows the
				-- wrap stretch's lane middles, < 0 speeds them up) so its wait / moment fits
				if ok then
					local arr = phi[nb] + M(nb, tim[nb], tim[1])
					local r = room(nb, used)
					local fr = 0 -- (negative: how much sooner the wrap stretch can be driven)
					for _, k in segLanes[nb] do
						fr += G.lanes[k].fastCap
					end
					local cands = {}
					if tr1.ctl == "signal" then
						-- arrive any time it isn't green any more (or right at green's start), then wait
						-- for phi[1]: never in (phi1, phi1 + bad) (still green after the planned start)
						local G0 = (tr1.phase * HALF - tr1.offset) % CYCLE
						local rel = (phi[1] - G0) % CYCLE
						local bad = max(0, SG.Green - rel)
						local x = (arr - phi[1]) % CYCLE
						if x <= 1e-9 or x >= bad then
							table.insert(cands, 0)
						else
							table.insert(cands, bad - x + 1e-3) -- later: once its green is over
							table.insert(cands, -x) -- sooner: by the planned start
						end
					elseif tr1.ctl == "stop" then
						local SW = ST.SignWait
						local maxW = min(ST.SignMaxWait, h - SW - 0.05)
						local w0 = (phi[1] - arr) % h
						if w0 >= SW - 1e-9 and w0 <= SW + maxW then
							table.insert(cands, 0)
						else
							table.insert(cands, (w0 - SW - maxW) % h) -- later: the wait shrinks to SW + maxW
							table.insert(cands, (w0 - SW) % h - h) -- sooner: the wait grows to SW
						end
					else
						local d = (phi[1] - arr) % h
						table.insert(cands, d)
						table.insert(cands, d - h)
					end
					local pick = nil
					for _, d in cands do
						if (d >= 0 and d <= r + 1e-9) or (d < 0 and d >= fr - 1e-9) then
							if pick == nil or abs(d) < abs(pick) then
								pick = d
							end
						end
					end
					if pick == nil then
						ok = false
						fail(string.format("closing at %s (%s)", tr1.node, tr1.ctl or "turn"))
					else
						if pick > 0 then
							spend(nb, pick, used, slow)
						elseif pick < 0 then
							for _, k in segLanes[nb] do
								local c = G.lanes[k].fastCap
								if c < 0 then
									slow[k] = (slow[k] or 0) + pick * c / fr
								end
							end
						end
						if tr1.ctl then
							local w = (phi[1] - (arr + pick)) % h
							if tr1.ctl == "stop" and w < ST.SignWait - 1e-6 then
								w += h
							end
							stops[k1] = w
						end
					end
				end