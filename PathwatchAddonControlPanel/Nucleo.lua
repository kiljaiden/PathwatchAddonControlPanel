--[[ Pathwatch Addon Control Panel - Nucleo.lua
     Datos de los accesorios, activar y desactivar con dependencias, conjuntos, copias automáticas,
     conjunto automático por personaje y el buscador del culpable (búsqueda por mitades entre recargas).
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local A = ns.A
local P = { addons = {}, byLower = {}, initial = {} }
ns.P = P
P.ADDON = ADDON
P.VERSION = A.Meta(ADDON, "Version") or "1.0.0"
P.HEX = "|cff40dcc8"

function P.Print(msg) DEFAULT_CHAT_FRAME:AddMessage(P.HEX .. "Pathwatch ACP|r: " .. tostring(msg)) end

-------------------------------------------------------------------------------
-- Temporizador propio (3.3.5 no tiene C_Timer)
-------------------------------------------------------------------------------
local timers = {}
local tf = CreateFrame("Frame")
tf:SetScript("OnUpdate", function(_, el)
	if #timers == 0 then return end
	for i = #timers, 1, -1 do
		local t = timers[i]
		t.t = t.t - el
		if t.t <= 0 then table.remove(timers, i); t.fn() end
	end
end)
function P.After(s, fn) timers[#timers + 1] = { t = s, fn = fn } end

-------------------------------------------------------------------------------
-- Datos guardados
-------------------------------------------------------------------------------
local DEFAULTS = {
	recursivo = true,       -- al activar, activar sus dependencias
	avisarDependientes = true,
	sinColores = false,     -- títulos sin colores
	orden = "titulo",       -- titulo | carpeta
	agrupar = "familia",    -- familia | categoria | autor | estado | ninguna
	librerias = true,       -- bibliotecas en su propio grupo
	menuJuego = true,
	sustituirAcp = true,
	autoMemoria = false,
	plegados = {},
	protegidos = {},
	conjuntos = {},
	copias = {},
	auto = {},
	noPreguntarAuto = {},
	letra = { font = "", letra = 1, escala = 1 },
}

local function Fill(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then dst[k] = {}; Fill(dst[k], v) else dst[k] = v end
		end
	end
end

function P:InitDB()
	if type(PathwatchACPDB) ~= "table" then PathwatchACPDB = {} end
	self.db = PathwatchACPDB
	Fill(self.db, DEFAULTS)
	self.db.protegidos[ADDON] = true
end

-------------------------------------------------------------------------------
-- Utilidades
-------------------------------------------------------------------------------
function P.Strip(s)
	if not s then return "" end
	s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

function P:Get(name)
	if not name then return nil end
	return self.byLower[name:lower()]
end

function P.Me() return A.Player() end

--- Personaje que se está gestionando (nil = todos los personajes)
P.char = nil

local LIBCATS = { library = true, libraries = true, libs = true, ["development tools"] = true, ["bibliotecas"] = true }
local function IsLib(e)
	local n = e.name:gsub("^[!_%+]+", "")
	if n:match("^Lib") or n:match("^Ace%d") or n:match("^CallbackHandler") or n:match("^LibStub") then return true end
	if e.cat and LIBCATS[e.cat:lower()] then return true end
	return false
end

local function Family(e)
	local n = (e.partOf or e.name):gsub("^[!_%+]+", "")
	if n == "DBM-Core" then return "DBM" end
	return n:match("^([^_%-%.]+)[_%-%.]") or n
end

-------------------------------------------------------------------------------
-- Lectura de los accesorios
-------------------------------------------------------------------------------
function P:Scan()
	wipe(self.addons); wipe(self.byLower)
	for i = 1, A.Num() do
		local name, title, notes, _, _, security = A.Info(i)
		if name then
			local e = { i = i, name = name, title = title or name, notes = notes, security = security, needed = {} }
			e.clean = P.Strip(title or name); if e.clean == "" then e.clean = name end
			e.author = P.Strip(A.Meta(name, "Author") or "")
			e.version = A.Meta(name, "Version")
			e.cat = A.Meta(name, "X-Category")
			e.partOf = A.Meta(name, "X-Part-Of")
			e.web = A.Meta(name, "X-Website") or A.Meta(name, "X-URL")
			e.deps = { A.Deps(name) }
			e.opt = { A.OptDeps(name) }
			e.lod = A.IsLoD(name)
			e.lib = IsLib(e)
			e.family = Family(e)
			self.addons[#self.addons + 1] = e
			self.byLower[name:lower()] = e
		end
	end
	for _, e in ipairs(self.addons) do
		for _, d in ipairs(e.deps) do
			local x = self:Get(d)
			if x then x.needed[#x.needed + 1] = e.name end
		end
	end
	-- familias con un solo miembro: sin grupo
	local count = {}
	for _, e in ipairs(self.addons) do count[e.family] = (count[e.family] or 0) + 1 end
	for _, e in ipairs(self.addons) do e.solo = count[e.family] == 1 end
end

function P:IsEnabled(e, char)
	if char == "me" then char = P.Me() elseif char == nil then char = self.char end
	return A.Enabled(e.name, char)
end

local BAD = {
	MISSING = "No está instalado", DEP_MISSING = "Falta una dependencia", DEP_DISABLED = "Dependencia desactivada",
	INCOMPATIBLE = "Incompatible", INTERFACE_VERSION = "Desfasado", CORRUPT = "Dañado", BANNED = "Bloqueado por el juego",
	DEP_INCOMPATIBLE = "Dependencia incompatible", DEP_INTERFACE_VERSION = "Dependencia desfasada", DEP_CORRUPT = "Dependencia dañada",
	DEP_BANNED = "Dependencia bloqueada", NOT_DEMAND_LOADED = "No se puede cargar a demanda",
	DEP_NOT_DEMAND_LOADED = "Una dependencia no se puede cargar a demanda", DEP_DEMAND_LOADED = "Dependencia a demanda",
	SECURE = "Protegido por el juego", UNKNOWN = "Error desconocido", USER_ADDONS_DISABLED = "Accesorios desactivados",
}
P.REASONS = BAD
function P.ReasonText(r)
	if not r then return "" end
	return BAD[r] or _G["ADDON_" .. r] or r
end

--- Comprueba las dependencias que exige: faltan (no instaladas) y apagadas (instaladas pero desactivadas).
function P:DepIssues(e, char)
	local missing, off
	for _, d in ipairs(e.deps) do
		local x = self:Get(d)
		if not x then missing = missing or {}; missing[#missing + 1] = d
		elseif not self:IsEnabled(x, char) then off = off or {}; off[#off + 1] = x.name end
	end
	return missing, off
end

--- Estado de un accesorio: clave, texto, color ("good", "warn", "bad", "dim", "violet", "faint")
function P:Status(e)
	local on = self:IsEnabled(e)
	local loaded = A.IsLoaded(e.name)
	e.loaded = loaded
	local _, _, _, _, reason = A.Info(e.i)
	e.reason = reason
	if loaded then
		if not on then return "quita", "Se quita al recargar", "warn" end
		return "cargado", "Cargado", "good"
	end
	if not on then
		return "off", e.lod and "Desactivado · a demanda" or "Desactivado", "faint"
	end
	local missing, off = self:DepIssues(e)
	if missing then return "problema", "Falta " .. missing[1], "bad" end
	if off then return "problema", "Necesita " .. off[1], "bad" end
	if reason and reason ~= "DISABLED" and reason ~= "DEMAND_LOADED" and BAD[reason] then
		return "problema", P.ReasonText(reason), "bad"
	end
	if e.lod then return "demanda", "A demanda", "violet" end
	return "recargar", "Al recargar", "warn"
end

-------------------------------------------------------------------------------
-- Cambios de esta sesión
-------------------------------------------------------------------------------
function P:Snapshot()
	wipe(self.initial)
	for _, e in ipairs(self.addons) do self.initial[e.name] = self:IsEnabled(e, "me") and true or false end
end

function P:Changes()
	local list = {}
	for _, e in ipairs(self.addons) do
		local now = self:IsEnabled(e, "me") and true or false
		if self.initial[e.name] ~= nil and self.initial[e.name] ~= now then list[#list + 1] = e end
	end
	return list
end

function P:Undo()
	local me = A.PERCHAR and P.Me() or nil
	for _, e in ipairs(self:Changes()) do
		if self.initial[e.name] then A.Enable(e.name, me) else A.Disable(e.name, me) end
	end
	self:Changed()
end

--- Avisa a la ventana de que algo cambió
function P:Changed() if ns.W and ns.W.Update then ns.W:Update() end end

-------------------------------------------------------------------------------
-- Activar y desactivar
-------------------------------------------------------------------------------
function P:IsProtected(name) return self.db.protegidos[name] and true or false end

function P:Enable(name, deep, seen)
	local e = self:Get(name)
	if not e then return end
	seen = seen or {}
	if seen[e.name] then return end
	seen[e.name] = true
	A.Enable(e.name, self.char)
	if deep then
		for _, d in ipairs(e.deps) do
			local x = self:Get(d)
			if x and not self:IsEnabled(x) then self:Enable(x.name, true, seen) end
		end
	end
end

function P:Disable(name)
	local e = self:Get(name)
	if not e or e.name == ADDON then return end
	A.Disable(e.name, self.char)
end

--- Activados que dependen (en cadena) de este
function P:Dependents(name, out, seen)
	out = out or {}; seen = seen or {}
	local e = self:Get(name)
	if not e then return out end
	for _, n in ipairs(e.needed) do
		local x = self:Get(n)
		if x and not seen[x.name] then
			seen[x.name] = true
			if self:IsEnabled(x) then out[#out + 1] = x.name end
			self:Dependents(x.name, out, seen)
		end
	end
	return out
end

--- Clic en la casilla: deep = activar también sus dependencias
function P:Toggle(name, on, deep)
	if on then self:Enable(name, deep) else self:Disable(name) end
	self:Changed()
end

function P:SetAll(on)
	self:Backup(on and "Antes de activar todo" or "Antes de desactivar todo")
	for _, e in ipairs(self.addons) do
		if on then A.Enable(e.name, self.char)
		elseif e.name ~= ADDON and not self:IsProtected(e.name) then A.Disable(e.name, self.char) end
	end
	self:Changed()
end

--- Deja activos solo este accesorio, sus dependencias y los protegidos
function P:Isolate(name)
	self:Backup("Antes de aislar " .. name)
	for _, e in ipairs(self.addons) do
		if e.name ~= ADDON and not self:IsProtected(e.name) then A.Disable(e.name, self.char) end
	end
	self:Enable(name, true)
	self:Changed()
end

function P:LoadNow(name)
	local e = self:Get(name)
	if not e then return end
	if not self:IsEnabled(e) then self:Enable(e.name, true) end
	local ok, reason = A.Load(e.name)
	if ok then P.Print(e.clean .. " cargado.") else P.Print("No se pudo cargar " .. e.clean .. ": " .. P.ReasonText(reason)) end
	self:Changed()
end

function P:Protect(name, on)
	if name == ADDON then return end
	self.db.protegidos[name] = on and true or nil
	self:Changed()
end

-------------------------------------------------------------------------------
-- Conjuntos y copias
-------------------------------------------------------------------------------
--- Lista ordenada de los activados (char: nil = el que se gestiona, "me" = este personaje)
function P:CurrentList(char)
	local t = {}
	for _, e in ipairs(self.addons) do
		if e.name ~= ADDON and self:IsEnabled(e, char) then t[#t + 1] = e.name end
	end
	table.sort(t, function(a, b) return a:lower() < b:lower() end)
	return t
end

function P:FindSet(name)
	for i, s in ipairs(self.db.conjuntos) do if s.name:lower() == name:lower() then return s, i end end
end

function P:SaveSet(name, list)
	local s = self:FindSet(name)
	if not s then s = { name = name }; table.insert(self.db.conjuntos, s) end
	s.list = list or self:CurrentList()
	s.t = time()
	table.sort(self.db.conjuntos, function(a, b) return a.name:lower() < b.name:lower() end)
	self:Changed()
	return s
end

function P:DeleteSet(name)
	local s, i = self:FindSet(name)
	if not i then return end
	table.remove(self.db.conjuntos, i)
	for k, v in pairs(self.db.auto) do if v == s.name then self.db.auto[k] = nil end end
	self:Changed()
end

function P:RenameSet(old, new)
	local s = self:FindSet(old)
	if not s or self:FindSet(new) then return false end
	for k, v in pairs(self.db.auto) do if v == s.name then self.db.auto[k] = new end end
	s.name = new
	table.sort(self.db.conjuntos, function(a, b) return a.name:lower() < b.name:lower() end)
	self:Changed()
	return true
end

function P:Backup(label)
	local list = self:CurrentList("me")
	local last = self.db.copias[1]
	if last and table.concat(last.list, ",") == table.concat(list, ",") then return end
	table.insert(self.db.copias, 1, { t = time(), label = label, list = list })
	while #self.db.copias > 15 do table.remove(self.db.copias) end
end

--- Aplica una lista. modo: "solo" (exactamente esta lista + dependencias + protegidos), "anadir", "quitar"
function P:ApplyList(list, modo, label)
	self:Backup(label or "Antes de aplicar un conjunto")
	local want = {}
	for _, n in ipairs(list) do want[n:lower()] = true end
	if modo == "solo" then
		for _, e in ipairs(self.addons) do
			if e.name ~= ADDON and not self:IsProtected(e.name) and not want[e.name:lower()] then A.Disable(e.name, self.char) end
		end
	end
	if modo == "quitar" then
		for _, n in ipairs(list) do
			local e = self:Get(n)
			if e and e.name ~= ADDON and not self:IsProtected(e.name) then A.Disable(e.name, self.char) end
		end
	else
		local seen = {}
		for _, n in ipairs(list) do self:Enable(n, self.db.recursivo, seen) end
	end
	self:Changed()
end

--- Cuántos accesorios cambiarían al usar «solo» esta lista (para este personaje)
function P:DiffCount(list)
	local want, seen = {}, {}
	local function add(n)
		local e = self:Get(n)
		if not e or seen[e.name] then return end
		seen[e.name] = true; want[e.name] = true
		for _, d in ipairs(e.deps) do add(d) end
	end
	for _, n in ipairs(list) do add(n) end
	local n = 0
	for _, e in ipairs(self.addons) do
		if e.name ~= ADDON and not self:IsProtected(e.name) then
			if (want[e.name] or false) ~= (self:IsEnabled(e, "me") and true or false) then n = n + 1 end
		end
	end
	return n
end

function P:Missing(list)
	local n = 0
	for _, x in ipairs(list) do if not self:Get(x) then n = n + 1 end end
	return n
end

--- Texto para compartir: PACP1~nombre~a,b,c
function P:Export(name, list)
	return "PACP1~" .. name:gsub("~", "-") .. "~" .. table.concat(list, ",")
end

function P:Import(text)
	text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local name, body = text:match("^PACP1~([^~]*)~(.*)$")
	if not name then
		-- también vale una lista suelta separada por comas, espacios o saltos de línea
		if text == "" then return nil end
		name, body = "Importado", text
	end
	local list = {}
	for n in body:gmatch("[^,%s]+") do list[#list + 1] = n end
	if #list == 0 then return nil end
	if name == "" then name = "Importado" end
	return name, list
end

-------------------------------------------------------------------------------
-- Conjunto automático por personaje
-------------------------------------------------------------------------------
function P:AutoSet() return self.db.auto[A.CharKey()] end
function P:SetAutoSet(name) self.db.auto[A.CharKey()] = name; self:Changed() end

function P:CheckAutoSet()
	local name = self:AutoSet()
	if not name or self.db.bisect then return end
	local s = self:FindSet(name)
	if not s then return end
	local n = self:DiffCount(s.list)
	if n == 0 then return end
	if ns.UI and ns.UI.Dialog then
		ns.UI.Dialog("Conjunto de este personaje",
			("Este personaje usa el conjunto «%s» y hay %d accesorio%s distinto%s.\n¿Aplicarlo y recargar la interfaz?"):format(name, n, n == 1 and "" or "s", n == 1 and "" or "s"),
			{
				{ "Aplicar y recargar", function() local c = self.char; self.char = A.PERCHAR and P.Me() or nil; self:ApplyList(s.list, "solo", "Antes del conjunto automático"); self.char = c; A.Reload() end, "accent" },
				{ "Ahora no" },
				{ "Quitar el automático", function() self:SetAutoSet(nil) end, "ghost" },
			})
	end
end

-------------------------------------------------------------------------------
-- Buscador del culpable (por mitades, con una recarga en cada paso)
-------------------------------------------------------------------------------
function P:BisectStart()
	local cand = {}
	for _, e in ipairs(self.addons) do
		if e.name ~= ADDON and not self:IsProtected(e.name) and self:IsEnabled(e, "me") then cand[#cand + 1] = e.name end
	end
	if #cand < 2 then P.Print("Hacen falta al menos dos accesorios activos (no protegidos) para buscar."); return end
	table.sort(cand, function(a, b) return a:lower() < b:lower() end)
	self.db.bisect = { orig = self:CurrentList("me"), cand = cand, paso = 0, total = #cand }
	self:Backup("Antes de buscar al culpable")
	self:BisectStep()
end

local function Steps(n) local s = 0; while n > 1 do n = math.ceil(n / 2); s = s + 1 end; return s end
P.BisectSteps = Steps

function P:BisectStep()
	local b = self.db.bisect
	local half = math.ceil(#b.cand / 2)
	b.test = {}
	for i = 1, half do b.test[i] = b.cand[i] end
	b.paso = b.paso + 1
	local me = A.PERCHAR and P.Me() or nil
	for _, n in ipairs(b.cand) do A.Disable(n, me) end
	local c = self.char; self.char = me
	local seen = {}
	for _, n in ipairs(b.test) do self:Enable(n, true, seen) end
	self.char = c
	A.Reload()
end

function P:BisectAnswer(sigue)
	local b = self.db.bisect
	if not b then return end
	if sigue then
		b.cand = b.test
	else
		local inTest, rest = {}, {}
		for _, n in ipairs(b.test) do inTest[n] = true end
		for _, n in ipairs(b.cand) do if not inTest[n] then rest[#rest + 1] = n end end
		b.cand = rest
	end
	if #b.cand <= 1 then
		b.culpable = b.cand[1] or false
		b.test = nil
		self:BisectResult()
	else
		self:BisectStep()
	end
end

function P:BisectRestore(dejarApagado)
	local b = self.db.bisect
	if not b then return end
	self.db.bisect = nil
	local c = self.char; self.char = A.PERCHAR and P.Me() or nil
	local list = {}
	for _, n in ipairs(b.orig) do if not (dejarApagado and n == b.culpable) then list[#list + 1] = n end end
	self:ApplyList(list, "solo", "Antes de terminar la búsqueda")
	self.char = c
	A.Reload()
end

function P:BisectResult()
	local b = self.db.bisect
	local UI = ns.UI
	if b.culpable then
		local e = self:Get(b.culpable)
		UI.Dialog("Culpable encontrado",
			("El problema viene de |cffffbd42%s|r (%s).\n\nSi el problema solo pasa con dos accesorios juntos, el otro puede ser una de sus dependencias."):format(e and e.clean or b.culpable, b.culpable),
			{
				{ "Restaurar y dejarlo desactivado", function() self:BisectRestore(true) end, "accent" },
				{ "Restaurar todo", function() self:BisectRestore(false) end },
			}, { noClose = true })
	else
		UI.Dialog("Sin culpable", "No quedó ningún sospechoso: el problema no parece venir de los accesorios probados (puede ser de uno protegido o de la propia partida).",
			{ { "Restaurar todo", function() self:BisectRestore(false) end, "accent" } }, { noClose = true })
	end
end

function P:BisectAsk()
	local b = self.db.bisect
	if not b then return end
	if b.culpable ~= nil and not b.test then return self:BisectResult() end
	local left = math.max(1, Steps(#b.test))
	ns.UI.Dialog(("Buscar al culpable · paso %d"):format(b.paso),
		("Ahora están activos |cff40dcc8%d|r de los |cff40dcc8%d|r sospechosos (más los protegidos y sus dependencias).\n\nHaz lo que provocaba el problema y responde.\nQuedan unos %d pasos."):format(#b.test, #b.cand, left),
		{
			{ "Sigue pasando", function() self:BisectAnswer(true) end, "danger" },
			{ "Ya no pasa", function() self:BisectAnswer(false) end, "accent" },
			{ "Cancelar y restaurar", function() self:BisectRestore(false) end, "ghost" },
		}, { noClose = true })
end

-------------------------------------------------------------------------------
-- Importar de Addon Control Panel (ACP_Data cargado o pasado por el instalador)
-------------------------------------------------------------------------------
function P:ImportACP(data, silent)
	if type(data) ~= "table" then return 0 end
	local n = 0
	if type(data.AddonSet) == "table" then
		for k, set in pairs(data.AddonSet) do
			if type(set) == "table" then
				local list = {}
				for _, v in ipairs(set) do if type(v) == "string" and v ~= "ACP" then list[#list + 1] = v end end
				if #list > 0 then
					local name = set.name or ("ACP " .. tostring(k))
					if self:FindSet(name) then name = name .. " (ACP)" end
					if not self:FindSet(name) then self:SaveSet(name, list); n = n + 1 end
				end
			end
		end
	end
	if type(data.ProtectedAddons) == "table" then
		for k, v in pairs(data.ProtectedAddons) do if v and k ~= "ACP" then self.db.protegidos[k] = true end end
	end
	if not silent then P.Print(n > 0 and (n .. " conjunto(s) importado(s) de Addon Control Panel.") or "Addon Control Panel no tenía conjuntos guardados.") end
	return n
end

-------------------------------------------------------------------------------
-- Arranque
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" and arg == ADDON then
		P:InitDB()
		ns.Letra.hayBarras = true
		ns.Letra:Init(function() return P.db.letra end)
	elseif event == "PLAYER_LOGIN" then
		P.char = A.PERCHAR and P.Me() or nil
		P:Scan()
		P:Snapshot()
		if type(PathwatchACP_Importar) == "table" then
			P:ImportACP(PathwatchACP_Importar, true)
			PathwatchACP_Importar = nil
			P.db.importadoACP = true
		end
		if not P.db.importadoACP and type(ACP_Data) == "table" then
			P:ImportACP(ACP_Data, true); P.db.importadoACP = true
		end
		if ns.Menu then ns.Menu:Init() end
		P.After(2.5, function()
			if P.db.bisect then P:BisectAsk() else P:CheckAutoSet() end
		end)
	end
end)
