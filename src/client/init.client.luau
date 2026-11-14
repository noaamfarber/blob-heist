-- Blob Heist client: starts every client module.

local ClientNet = require(script.ClientNet)
ClientNet.start() -- first, so no effects from the server are missed

for _, name in { "Prompts", "World", "Hud", "Menus" } do
	local ok, err = pcall(function()
		require(script:WaitForChild(name)).start()
	end)
	if not ok then
		warn("[Client] " .. name .. " failed to start: " .. tostring(err))
	end
end

print("[Client] Blob Heist UI ready")
