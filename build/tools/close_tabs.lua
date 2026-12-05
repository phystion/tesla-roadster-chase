local SES = game:GetService("ScriptEditorService")
local n = 0
for _, d in SES:GetScriptDocuments() do
	if not d:IsCommandBar() then
		pcall(function() d:CloseAsync() end)
		n += 1
	end
end
return "closed " .. n
