--!strict
-- ChatTagController (2026-11-22; user: "make it so in chat for testers only theres a [TESTER] to left of name when player
-- chats"): in Roblox's chat window a message from a tester (the server's player attribute Tester: Shared/Roles,
-- Services/RoleService) reads "[TESTER] Name: text", the tag in the role's green; everyone else's messages are as Roblox
-- draws them. Each client draws it for the messages it shows (TextChatService.OnIncomingMessage: the one place a message's
-- name part can be changed; nothing else in the game sets that callback). Chat's rich text has no moving gradient, so the
-- tag is one still green (the first of Roles.Tester.Palette), not the flowing greens of the name plates.
--   ChatTagController.prefix(userId, prefixText) -> string?   the name part with the tag before it; nil = leave it alone
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Roles = require(Shared:WaitForChild("Roles"))

local ChatTagController = {}

local function hex(c: Color3): string
	return string.format("#%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

-- (Roles.testerShown: the attribute while that player is in this server, which a chatting player is)
function ChatTagController.prefix(userId: any, prefixText: any): string?
	if type(prefixText) ~= "string" or prefixText == "" or not Roles.testerShown(userId) then
		return nil
	end
	local tag = string.format('<font color="%s">%s</font> ', hex(Roles.Tester.Palette[1]), Roles.Tester.Text)
	if string.sub(prefixText, 1, #tag) == tag then
		return nil -- (already there)
	end
	return tag .. prefixText
end

function ChatTagController:Init() end

function ChatTagController:Start()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		if not source then
			return nil -- (a system line: as it is)
		end
		local tagged = ChatTagController.prefix(source.UserId, message.PrefixText)
		if not tagged then
			return nil
		end
		local props = Instance.new("TextChatMessageProperties")
		props.PrefixText = tagged
		return props
	end
end

return ChatTagController
