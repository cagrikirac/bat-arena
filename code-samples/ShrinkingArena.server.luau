-- The arena shrinks: every few seconds the outermost ring falls, until only the centre is left.
-- Rings are marked in the map with the "Halka" (ring) attribute, DM8 = outermost, DM1 = innermost.
-- A falling ring becomes passable at once on the server; the fall itself is drawn smoothly on each client.
-- Clients get the timing through workspace attributes based on the shared server clock.
local DUSME_SURE = 2.0  -- how long a ring falls (seconds)

local A = require(game:GetService("ReplicatedStorage"):WaitForChild("GirisAyarlari"))
local Haritalar = require(game:GetService("ReplicatedStorage"):WaitForChild("Haritalar"))

workspace:SetAttribute("DusmeSuresi", DUSME_SURE)
workspace:SetAttribute("DaralmaAraligi", A.DM_DARALMA_ARALIK or 40)

-- original state of every part; the arena returns to it after each round
local original = {}
local orders = {} -- [map] = rings that will fall, from the outside in
for _, h in ipairs(Haritalar.LISTE) do
	local map = workspace:FindFirstChild(h.model)
	if map then
		local groups, order = {}, {}
		for _, p in ipairs(map:GetDescendants()) do
			local k = p:IsA("BasePart") and p:GetAttribute("Halka")
			if k then
				local g = groups[k]
				if not g then
					g = { name = k, parts = {}, idx = tonumber(k:match("%d+")) or 0 }
					groups[k] = g
				end
				table.insert(g.parts, p)
				original[p] = { cc = p.CanCollide, ct = p.CanTouch, cq = p.CanQuery, tr = p.Transparency }
			end
		end
		for _, g in pairs(groups) do
			if g.idx >= (A.DM_SON_HALKA or 4) then table.insert(order, g) end
		end
		table.sort(order, function(a, b) return a.idx > b.idx end)
		orders[map] = order
	end
end

local function state() return workspace:GetAttribute("OyunDurumu") end
local function resetArena()
	for p, o in pairs(original) do
		if p.Parent then
			p.CanCollide = o.cc p.CanTouch = o.ct p.CanQuery = o.cq p.Transparency = o.tr
		end
	end
	for _, k in ipairs({ "DaralmaZamani", "DaralmaRenk", "DusmeZamani", "DusenRenk", "DaralmaBitti" }) do
		workspace:SetAttribute(k, nil)
	end
end

while true do
	-- wait for the match to start
	while state() ~= "oyun" do workspace:GetAttributeChangedSignal("OyunDurumu"):Wait() end
	local list = orders[Haritalar.aktif()] or {}
	local aralik = A.DM_DARALMA_ARALIK or 40
	workspace:SetAttribute("DaralmaAraligi", aralik)
	for _, g in ipairs(list) do
		if state() ~= "oyun" then break end
		local at = workspace:GetServerTimeNow() + aralik
		workspace:SetAttribute("DaralmaRenk", g.name)
		workspace:SetAttribute("DaralmaZamani", at)
		local egitimSon, egitimYaz = workspace:GetServerTimeNow(), 0
		while workspace:GetServerTimeNow() < at and state() == "oyun" do
			task.wait()
			local simdi = workspace:GetServerTimeNow()
			if workspace:GetAttribute("EgitimSuruyor") then -- the timer pauses while the tutorial is talking
				at += simdi - egitimSon
				if simdi - egitimYaz > 0.25 then egitimYaz = simdi workspace:SetAttribute("DaralmaZamani", at) end
			elseif egitimYaz > 0 then
				egitimYaz = 0
				workspace:SetAttribute("DaralmaZamani", at)
			end
			egitimSon = simdi
		end
		if state() ~= "oyun" then break end
		-- the ring starts to fall: players pass through it
		for _, p in ipairs(g.parts) do
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
		end
		workspace:SetAttribute("DusenRenk", g.name)
		workspace:SetAttribute("DusmeZamani", workspace:GetServerTimeNow())
		task.delay(DUSME_SURE, function()
			if state() == "oyun" or state() == "bitis" then
				for _, p in ipairs(g.parts) do p.Transparency = 1 end
			end
		end)
	end
	if state() == "oyun" then
		workspace:SetAttribute("DaralmaZamani", nil)
		workspace:SetAttribute("DaralmaRenk", nil)
		workspace:SetAttribute("DaralmaBitti", true) -- only the centre ring is left
	end
	-- reset the arena when everyone is back in the lobby
	while state() ~= "lobi" do workspace:GetAttributeChangedSignal("OyunDurumu"):Wait() end
	resetArena()
end
