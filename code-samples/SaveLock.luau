-- Stops a player from loading old data while teleporting between servers.
--  * The old server keeps the lock until its last saves are done; the new server loads only after that.
--  * Every script that saves calls  if not Kilit.al(player) then return end  before loading (acquire)
--    and  Kilit.son(player, "Name", saveFunction)  on leave and on shutdown (finish, runs once per player).
--  * If a server crashes, the lock expires by itself.
-- Words: kilit = lock, durum = status, kaydet = save, birak = release, BEKLENEN = expected savers
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local BEKLENEN = { "Skin", "Seviye", "Gorev", "Pass", "Ayar", "Noel" }
local OMUR = 180       -- seconds until the lock of a crashed server expires
local EN_COK_BEKLE = 30 -- wait at most this long, then treat the old server as crashed

local M = {}
local harita
if not RunService:IsStudio() then
	local ok, h = pcall(function() return game:GetService("MemoryStoreService"):GetHashMap("KayitKilidi_v1") end)
	if ok then harita = h end
end
local durum = {}  -- [player] = "bekliyor" (waiting) | "bizde" (ours) | "kilitsiz" (no lock) | "gitti" (left)
local sonlar = {} -- [player] = { [name] = "suruyor" (running) | "bitti" (done) }
local cikan = {}  -- [userId] = leaves whose last saves are still running (for a quick rejoin to the same server)

local function birak(id)
	if not harita then return end
	for i = 1, 3 do
		if pcall(harita.UpdateAsync, harita, tostring(id), function(v)
			if v and v.job == game.JobId then return { job = "" } end
			return nil
		end, 5) then return end
		task.wait(0.5)
	end
end
local function kilitle(p)
	local id = p.UserId
	local t0 = os.clock()
	while (cikan[id] or 0) > 0 and os.clock() - t0 < EN_COK_BEKLE do task.wait(0.1) end
	if not harita then return "kilitsiz" end
	local hata = 0
	while p.Parent == Players do
		local ok, v = pcall(harita.UpdateAsync, harita, tostring(id), function(v)
			if v and v.job ~= "" and v.job ~= game.JobId then return nil end -- another server is still saving
			return { job = game.JobId }
		end, OMUR)
		if ok and v and v.job == game.JobId then return "bizde" end
		if not ok then
			hata += 1
			if hata >= 4 then warn("[Kilit] MemoryStore çalışmıyor, kilitsiz devam:", v) return "kilitsiz" end
		end
		if os.clock() - t0 > EN_COK_BEKLE then
			warn("[Kilit] eski sunucu kilidi bırakmadı, alınıyor:", p.Name)
			pcall(harita.SetAsync, harita, tostring(id), { job = game.JobId }, OMUR)
			return "bizde"
		end
		task.wait(1)
	end
	return "gitti"
end
-- Waits until data may be loaded; false if the player left meanwhile
function M.al(p)
	if durum[p] == nil then
		durum[p] = "bekliyor"
		local ok, d = pcall(kilitle, p)
		d = ok and d or "kilitsiz"
		if p.Parent ~= Players then -- left while waiting
			if d == "bizde" then birak(p.UserId) end
			durum[p] = "gitti"
			task.delay(60, function() durum[p] = nil end)
			return false
		end
		durum[p] = d
	end
	while durum[p] == "bekliyor" do task.wait(0.05) end
	return p.Parent == Players and (durum[p] == "bizde" or durum[p] == "kilitsiz")
end
-- Final save: runs once per name (PlayerRemoving and BindToClose may both call it); the lock is released after all of them
function M.son(p, ad, kaydet)
	local s = sonlar[p]
	if not s then
		s = {}
		sonlar[p] = s
		cikan[p.UserId] = (cikan[p.UserId] or 0) + 1
	end
	if s[ad] then
		while s[ad] == "suruyor" do task.wait(0.05) end
		return
	end
	s[ad] = "suruyor"
	local ok, err = pcall(kaydet)
	if not ok then warn("[Kilit] son kayıt hatası:", ad, err) end
	s[ad] = "bitti"
	for _, b in ipairs(BEKLENEN) do if s[b] ~= "bitti" then return end end
	if s.birakildi then return end
	s.birakildi = true
	if durum[p] == "bizde" then birak(p.UserId) end
	cikan[p.UserId] -= 1
	if cikan[p.UserId] <= 0 then cikan[p.UserId] = nil end
	task.delay(60, function() sonlar[p], durum[p] = nil, nil end)
end
-- On shutdown: let every final save finish
game:BindToClose(function()
	local t = os.clock()
	while os.clock() - t < 26 and (next(cikan) ~= nil or os.clock() - t < 2) do task.wait(0.1) end
end)
-- Keep the lock alive while the player is here
if harita then
	task.spawn(function()
		while true do
			task.wait(60)
			for p, d in pairs(table.clone(durum)) do
				if d == "bizde" and p.Parent == Players and not sonlar[p] then
					task.spawn(function()
						pcall(harita.UpdateAsync, harita, tostring(p.UserId), function(v)
							if sonlar[p] or (v and v.job ~= "" and v.job ~= game.JobId) then return nil end
							return { job = game.JobId }
						end, OMUR)
					end)
				end
			end
		end
	end)
end
return M
