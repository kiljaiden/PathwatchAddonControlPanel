--[[ Pathwatch Addon Control Panel - Paginas/Lista.lua
     La lista de accesorios: buscador, filtros, grupos plegables, casillas con dependencias, ficha del elegido
     y menú del clic derecho.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local P, UI, A, W = ns.P, ns.UI, ns.A, ns.W
local C, HEX = UI.C, UI.HEX

local L = {
	title = "Accesorios",
	icon = "Interface\\Icons\\INV_Misc_Gear_01",
	filtro = "todos",
	busca = "",
}
L.sub = function()
	local on, total = 0, #P.addons
	for _, e in ipairs(P.addons) do if P:IsEnabled(e) then on = on + 1 end end
	local who = A.PERCHAR and (P.char and ("para " .. P.char) or "para todos los personajes") or ("para " .. P.Me())
	return ("%d de %d activados %s"):format(on, total, who)
end
W:Page("lista", L)

local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local MODES = {
	{ "familia", "Familia" }, { "categoria", "Categoría" }, { "autor", "Autor" }, { "estado", "Estado" }, { "ninguna", "Sin grupos" },
}
local FILTERS = {
	{ "todos", "Todos" }, { "activos", "Activados" }, { "inactivos", "Desactivados" }, { "demanda", "A demanda" },
	{ "problemas", "Con problemas" }, { "cambiados", "Cambiados" }, { "protegidos", "Protegidos" },
}
local BUCKETS = {
	cargado = { 1, "Cargados" }, quita = { 2, "Se quitan al recargar" }, recargar = { 3, "Se cargan al recargar" },
	demanda = { 4, "A demanda" }, problema = { 5, "Con problemas" }, off = { 6, "Desactivados" },
}

local function Name(e) return (P.db.orden == "carpeta") and e.name or (P.db.sinColores and e.clean or e.title) end
local function SortKey(e) return ((P.db.orden == "carpeta") and e.name or e.clean):lower() end

local function FormatMem(kb)
	if not kb then return "" end
	if kb >= 1024 then return ("%.1f MB"):format(kb / 1024) end
	return ("%d KB"):format(kb)
end
L.FormatMem = FormatMem

P.mem = P.mem or {}
function L:UpdateMemory()
	if not A.HAS_MEM then return end
	A.UpdateMemory()
	for _, e in ipairs(P.addons) do P.mem[e.name] = A.IsLoaded(e.name) and A.Memory(e.name) or nil end
end

-------------------------------------------------------------------------------
-- Construcción de la lista
-------------------------------------------------------------------------------
local function Matches(e, q)
	if q == "" then return true end
	return e.name:lower():find(q, 1, true) or e.clean:lower():find(q, 1, true)
		or (e.author ~= "" and e.author:lower():find(q, 1, true)) or (e.notes and P.Strip(e.notes):lower():find(q, 1, true))
end

local function Passes(e, st)
	local f = L.filtro
	if f == "todos" then return true end
	local on = P:IsEnabled(e)
	if f == "activos" then return on end
	if f == "inactivos" then return not on end
	if f == "demanda" then return e.lod end
	if f == "problemas" then return st == "problema" end
	if f == "cambiados" then return P.initial[e.name] ~= nil and P.initial[e.name] ~= (P:IsEnabled(e, "me") and true or false) end
	if f == "protegidos" then return P:IsProtected(e.name) end
	return true
end

function L:GroupOf(e, st)
	local m = P.db.agrupar
	if m == "familia" then
		if e.lib and P.db.librerias then return "~lib", "Bibliotecas" end
		if e.solo then return nil end
		local head = P:Get(e.family)
		return "f:" .. e.family:lower(), head and Name(head) or e.family
	elseif m == "categoria" then
		local c = e.cat or "Sin categoría"
		return "c:" .. c:lower(), c
	elseif m == "autor" then
		local a = (e.author ~= "" and e.author) or "Sin autor"
		if a:len() > 40 then a = a:sub(1, 40) .. "..." end
		return "a:" .. a:lower(), a
	elseif m == "estado" then
		local b = BUCKETS[st] or BUCKETS.off
		return "s:" .. b[1], b[2]
	end
end

function L:IsCollapsed(key)
	local v = P.db.plegados[P.db.agrupar .. ":" .. key]
	if v == nil then return P.db.agrupar == "familia" end
	return v
end

function L:Build_Items()
	local q = (self.busca or ""):lower()
	local groups, flat = {}, {}
	self.counts = {}
	for _, f in ipairs(FILTERS) do self.counts[f[1]] = 0 end
	self.st = self.st or {}
	for _, e in ipairs(P.addons) do
		local key, text, color = P:Status(e)
		self.st[e.name] = { key, text, color }
		if Matches(e, q) then
			local save = self.filtro
			for _, f in ipairs(FILTERS) do self.filtro = f[1]; if Passes(e, key) then self.counts[f[1]] = self.counts[f[1]] + 1 end end
			self.filtro = save
			if Passes(e, key) then
				local gk, gt = self:GroupOf(e, key)
				if gk then
					local g = groups[gk]
					if not g then g = { group = true, key = gk, text = gt, members = {} }; groups[gk] = g; flat[#flat + 1] = g end
					g.members[#g.members + 1] = e
				else
					flat[#flat + 1] = { e = e }
				end
			end
		end
	end
	local function k(it)
		if it.group then
			if it.key == "~lib" then return "\255" end
			if it.key:sub(1, 2) == "s:" then return it.key end
			return it.text:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		end
		return SortKey(it.e)
	end
	table.sort(flat, function(a, b) return k(a) < k(b) end)
	local items = {}
	local searching = q ~= ""
	for _, it in ipairs(flat) do
		if it.group then
			table.sort(it.members, function(a, b)
				-- el accesorio principal de la familia primero
				local ah, bh = a.name:lower() == it.key:sub(3), b.name:lower() == it.key:sub(3)
				if ah ~= bh then return ah end
				return SortKey(a) < SortKey(b)
			end)
			it.collapsed = (not searching) and self:IsCollapsed(it.key)
			items[#items + 1] = it
			if not it.collapsed then
				for _, e in ipairs(it.members) do items[#items + 1] = { e = e, indent = true } end
			end
		else
			items[#items + 1] = it
		end
	end
	return items
end

-------------------------------------------------------------------------------
-- Acciones
-------------------------------------------------------------------------------
function L:ToggleAddon(e, on)
	if on then
		P:Toggle(e.name, true, P.db.recursivo and not IsShiftKeyDown())
		return
	end
	if e.name == ADDON then P.Print("Pathwatch Addon Control Panel no se puede desactivar desde aquí."); return end
	local deps = P.db.avisarDependientes and not IsShiftKeyDown() and P:Dependents(e.name) or {}
	if #deps == 0 then P:Toggle(e.name, false); return end
	local names = {}
	for i, n in ipairs(deps) do
		if i > 8 then names[#names + 1] = ("y %d más"):format(#deps - 8); break end
		local x = P:Get(n); names[#names + 1] = x and x.clean or n
	end
	UI.Dialog("Lo necesitan otros accesorios",
		("%s%s|r es necesario para:\n%s\n\nSin él no se cargarán."):format(HEX.warn, e.clean, table.concat(names, ", ")),
		{
			{ "Desactivar todos", function() P:Disable(e.name); for _, n in ipairs(deps) do P:Disable(n) end; P:Changed() end, "danger" },
			{ "Solo este", function() P:Toggle(e.name, false) end },
			{ "Cancelar" },
		})
end

function L:ToggleGroup(g)
	local any = false
	for _, e in ipairs(g.members) do if P:IsEnabled(e) then any = true break end end
	for _, e in ipairs(g.members) do
		if any then if e.name ~= ADDON then P:Disable(e.name) end else P:Enable(e.name, P.db.recursivo and not IsShiftKeyDown()) end
	end
	P:Changed()
end

function L:SetMenu(anchor, e)
	local items = { { text = "Añadir a un conjunto", title = true } }
	for _, s in ipairs(P.db.conjuntos) do
		local has = false
		for _, n in ipairs(s.list) do if n:lower() == e.name:lower() then has = true break end end
		items[#items + 1] = { text = s.name, checked = has, func = function()
			if has then
				for i = #s.list, 1, -1 do if s.list[i]:lower() == e.name:lower() then table.remove(s.list, i) end end
				P.Print(("%s quitado de «%s»."):format(e.clean, s.name))
			else
				s.list[#s.list + 1] = e.name; table.sort(s.list, function(a, b) return a:lower() < b:lower() end)
				P.Print(("%s añadido a «%s»."):format(e.clean, s.name))
			end
			P:Changed()
		end }
	end
	items[#items + 1] = { text = "Conjunto nuevo...", color = C.accent, func = function()
		UI.Dialog("Conjunto nuevo", "Nombre del conjunto:", { { "Crear", function(v)
			v = (v or ""):gsub("^%s+", ""):gsub("%s+$", "")
			if v ~= "" then P:SaveSet(v, { e.name }) end
		end, "accent" }, { "Cancelar" } }, { edit = "" })
	end }
	UI.Menu(anchor, items)
end

function L:ContextMenu(anchor, e)
	local on = P:IsEnabled(e)
	local items = {
		{ text = e.clean, title = true },
		{ text = on and "Desactivar" or "Activar", func = function() L:ToggleAddon(e, not on) end },
		{ text = "Activar con sus dependencias", disabled = on and #e.deps == 0, func = function() P:Toggle(e.name, true, true) end },
		{ text = "Aislar (solo este, sus dependencias y los protegidos)", func = function()
			UI.Dialog("Aislar " .. e.clean, "Se desactivan todos los accesorios menos este, sus dependencias y los protegidos. Se guarda una copia para volver atrás.",
				{ { "Aislar", function() P:Isolate(e.name) end, "accent" }, { "Cancelar" } })
		end },
		{ text = "Cargar ahora", disabled = not e.lod or A.IsLoaded(e.name), func = function() P:LoadNow(e.name) end },
		{ text = P:IsProtected(e.name) and "Quitar protección" or "Proteger (no se desactiva con «Desactivar todo»)", disabled = e.name == ADDON, func = function() P:Protect(e.name, not P:IsProtected(e.name)) end },
		{ text = "Añadir a un conjunto...", func = function() L:SetMenu(anchor, e) end },
	}
	UI.Menu(anchor, items, 220)
end

-------------------------------------------------------------------------------
-- Filas
-------------------------------------------------------------------------------
local function MakeRow(r)
	r.bg = UI.Tex(r, "BACKGROUND", C.cardHi); r.bg:SetAllPoints(); r.bg:Hide()
	r.selbar = UI.Tex(r, "ARTWORK", C.accent); r.selbar:SetPoint("TOPLEFT"); r.selbar:SetPoint("BOTTOMLEFT"); r.selbar:SetWidth(2); r.selbar:Hide()
	r.arrow = UI.Text(r, 13, C.accent); r.arrow:SetWidth(12); r.arrow:SetJustifyH("CENTER")
	r.check = UI.Check(r, 14)
	r.name = UI.Text(r, 12)
	r.sub = UI.Text(r, 10, C.faint)
	r.status = UI.Text(r, 10, C.dim); r.status:SetPoint("RIGHT", -96, 0); r.status:SetJustifyH("RIGHT")
	r.mem = UI.Text(r, 10, C.dim, nil, UI.NUM); r.mem:SetPoint("RIGHT", -26, 0); r.mem:SetJustifyH("RIGHT")
	r.star = CreateFrame("Button", nil, r); r.star:SetSize(14, 14); r.star:SetPoint("RIGHT", -6, 0)
	r.star.t = r.star:CreateTexture(nil, "ARTWORK"); r.star.t:SetAllPoints(); r.star.t:SetTexture(STAR)
	r.sep = UI.Tex(r, "BORDER", C.line, 0.5); r.sep:SetPoint("BOTTOMLEFT"); r.sep:SetPoint("BOTTOMRIGHT"); r.sep:SetHeight(1)
	r.name:SetPoint("RIGHT", r.status, "LEFT", -8, 0)
	r:SetScript("OnEnter", function(self)
		self.bg:Show()
		if self.item and self.item.e then L:Tooltip(self, self.item.e) end
	end)
	r:SetScript("OnLeave", function(self) if L.sel ~= (self.item and self.item.e) then self.bg:Hide() end; GameTooltip:Hide() end)
	r:SetScript("OnClick", function(self, btn)
		local it = self.item
		if not it then return end
		if it.group then
			if btn == "RightButton" then return end
			local k = P.db.agrupar .. ":" .. it.key
			P.db.plegados[k] = not it.collapsed
			L:Update()
		elseif btn == "RightButton" then
			L:ContextMenu(self, it.e)
		else
			L:Select(it.e.name)
		end
	end)
	r:SetScript("OnDoubleClick", nil)
	r.check:SetScript("OnClick", function()
		local it = r.item
		if not it then return end
		if it.group then L:ToggleGroup(it) else L:ToggleAddon(it.e, not P:IsEnabled(it.e)) end
	end)
	r.star:SetScript("OnClick", function()
		local it = r.item
		if it and it.e then P:Protect(it.e.name, not P:IsProtected(it.e.name)) end
	end)
	r.star:SetScript("OnEnter", function(self) UI.Tip(self, "Protegido", "Los protegidos no se desactivan con «Desactivar todo», los conjuntos ni el buscador del culpable.") end)
	r.star:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function UpdateRow(r, it)
	r.selbar:Hide(); r.bg:Hide()
	if it.group then
		local on, total = 0, #it.members
		for _, e in ipairs(it.members) do if P:IsEnabled(e) then on = on + 1 end end
		r.arrow:Show(); r.arrow:SetText(it.collapsed and "+" or "-")
		r.arrow:ClearAllPoints(); r.arrow:SetPoint("LEFT", 6, 0)
		r.check:ClearAllPoints(); r.check:SetPoint("LEFT", 22, 0)
		r.check:SetState(on == 0 and false or (on == total and true or "half"))
		r.check.tip = nil
		r.name:ClearAllPoints(); r.name:SetPoint("LEFT", r.check, "RIGHT", 8, 0); r.name:SetPoint("RIGHT", r.status, "LEFT", -8, 0)
		r.name:SetText(it.text); UI.Color(r.name, C.text)
		r.sub:Hide()
		r.status:SetText(("%d/%d"):format(on, total)); UI.Color(r.status, C.dim)
		r.mem:SetText("")
		if A.HAS_MEM then
			local sum = 0
			for _, e in ipairs(it.members) do sum = sum + (P.mem[e.name] or 0) end
			r.mem:SetText(sum > 0 and FormatMem(sum) or "")
		end
		r.star:Hide()
		return
	end
	local e = it.e
	r.arrow:Hide()
	local x = it.indent and 40 or 10
	r.check:ClearAllPoints(); r.check:SetPoint("LEFT", x, 0)
	local on, partial = P:IsEnabled(e)
	local st = L.st[e.name] or { "off", "", "dim" }
	r.check:SetState(partial and "half" or on, st[1] == "problema" and C.bad or nil)
	r.name:ClearAllPoints(); r.name:SetPoint("LEFT", r.check, "RIGHT", 8, 0)
	r.name:SetText(Name(e))
	UI.Color(r.name, on and C.text or C.dim)
	local sub = ""
	if P.db.orden ~= "carpeta" and e.clean:lower() ~= e.name:lower() then sub = e.name end
	if e.version then sub = (sub ~= "" and (sub .. " · ") or "") .. e.version end
	r.name:SetWidth(0)
	local maxw = math.max(40, (r:GetWidth() - x - 30 - 170))
	local nw = math.min(maxw, r.name:GetStringWidth() + 2)
	r.name:SetWidth(nw)
	r.sub:ClearAllPoints(); r.sub:SetPoint("LEFT", r.name, "RIGHT", 6, 0); r.sub:SetPoint("RIGHT", r.status, "LEFT", -8, 0)
	r.sub:SetText(sub); UI.Show(r.sub, sub ~= "" and nw < maxw)
	r.status:SetText(st[2]); UI.Color(r.status, C[st[3]] or C.dim)
	r.mem:SetText(FormatMem(P.mem[e.name]))
	r.star:Show()
	local prot = P:IsProtected(e.name)
	r.star.t:SetDesaturated(not prot); r.star.t:SetAlpha(prot and 1 or 0.18)
	if L.sel == e then r.selbar:Show(); r.bg:Show() end
end

function L:Tooltip(owner, e)
	GameTooltip:SetOwner(owner, "ANCHOR_NONE")
	GameTooltip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
	GameTooltip:AddLine(e.title, 1, 1, 1)
	if e.notes then GameTooltip:AddLine(e.notes, C.dim[1], C.dim[2], C.dim[3], true) end
	local st = self.st[e.name]
	if st then local c = C[st[3]] or C.dim; GameTooltip:AddLine(st[2], c[1], c[2], c[3]) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("Clic: ficha · Clic derecho: más opciones", C.faint[1], C.faint[2], C.faint[3])
	GameTooltip:AddLine("Mayús + casilla: sin tocar dependencias", C.faint[1], C.faint[2], C.faint[3])
	GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- Ficha del accesorio elegido
-------------------------------------------------------------------------------
local function DepLine(list, color)
	local out = {}
	for i, n in ipairs(list) do
		if i > 10 then out[#out + 1] = HEX.faint .. ("y %d más"):format(#list - 10) .. "|r"; break end
		local x = P:Get(n)
		local c
		if not x then c = HEX.bad .. n .. " (no instalado)|r"
		elseif P:IsEnabled(x) then c = HEX.good .. x.clean .. "|r"
		else c = HEX.warn .. x.clean .. " (desactivado)|r" end
		out[#out + 1] = c
	end
	return table.concat(out, ", ")
end

function L:BuildDetail(parent)
	local d = CreateFrame("Frame", nil, parent)
	d.bg = UI.Tex(d, "BACKGROUND", C.card); d.bg:SetAllPoints()
	UI.Border(d, C.line)
	d.empty = UI.Text(d, 11, C.faint); d.empty:SetPoint("CENTER"); d.empty:SetWidth(220); d.empty:SetJustifyH("CENTER")
	d.empty:SetText("Elige un accesorio de la lista para ver su ficha.\n\nClic derecho en una fila: más opciones.")
	local c = CreateFrame("Frame", nil, d); c:SetAllPoints(); d.c = c
	d.title = UI.Text(c, 14); d.title:SetPoint("TOPLEFT", 14, -14); d.title:SetPoint("RIGHT", -14, 0)
	d.folder = UI.Text(c, 10, C.faint); d.folder:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4); d.folder:SetPoint("RIGHT", -14, 0)
	d.status = UI.Text(c, 11); d.status:SetPoint("TOPLEFT", d.folder, "BOTTOMLEFT", 0, -8); d.status:SetPoint("RIGHT", -14, 0)
	d.meta = UI.Text(c, 10, C.dim); d.meta:SetPoint("TOPLEFT", d.status, "BOTTOMLEFT", 0, -6); d.meta:SetPoint("RIGHT", -14, 0)
	d.notes = UI.Text(c, 11, C.dim); d.notes:SetPoint("TOPLEFT", d.meta, "BOTTOMLEFT", 0, -10); d.notes:SetPoint("RIGHT", -14, 0)
	d.deps = UI.Text(c, 10, C.dim); d.deps:SetPoint("TOPLEFT", d.notes, "BOTTOMLEFT", 0, -10); d.deps:SetPoint("RIGHT", -14, 0)
	d.toggle = UI.Button(c, "Activar", 116, 26, "accent"); d.toggle:SetPoint("BOTTOMLEFT", 14, 78)
	d.load = UI.Button(c, "Cargar ahora", 116, 26); d.load:SetPoint("LEFT", d.toggle, "RIGHT", 8, 0)
	d.isolate = UI.Button(c, "Aislar", 116, 26); d.isolate:SetPoint("BOTTOMLEFT", 14, 46)
	d.isolate.tip = { "Aislar", "Deja activos solo este accesorio, sus dependencias y los protegidos. Útil para comprobar si falla por culpa de otro." }
	d.protect = UI.Button(c, "Proteger", 116, 26); d.protect:SetPoint("LEFT", d.isolate, "RIGHT", 8, 0)
	d.protect.tip = { "Proteger", "Un accesorio protegido no se desactiva con «Desactivar todo», los conjuntos ni el buscador del culpable." }
	d.sets = UI.Button(c, "Añadir a un conjunto...", 240, 26); d.sets:SetPoint("BOTTOMLEFT", 14, 14)
	d.toggle:SetScript("OnClick", function() if L.sel then L:ToggleAddon(L.sel, not P:IsEnabled(L.sel)) end end)
	d.load:SetScript("OnClick", function() if L.sel then P:LoadNow(L.sel.name) end end)
	d.isolate:SetScript("OnClick", function() if L.sel then
		local e = L.sel
		UI.Dialog("Aislar " .. e.clean, "Se desactivan todos los accesorios menos este, sus dependencias y los protegidos. Se guarda una copia para volver atrás.",
			{ { "Aislar", function() P:Isolate(e.name) end, "accent" }, { "Cancelar" } })
	end end)
	d.protect:SetScript("OnClick", function() if L.sel then P:Protect(L.sel.name, not P:IsProtected(L.sel.name)) end end)
	d.sets:SetScript("OnClick", function(self) if L.sel then L:SetMenu(self, L.sel) end end)
	return d
end

function L:UpdateDetail()
	local d, e = self.detail, self.sel
	if e and not P:Get(e.name) then e = nil; self.sel = nil end
	UI.Show(d.c, e ~= nil); UI.Show(d.empty, e == nil)
	if not e then return end
	d.title:SetText(e.title)
	d.folder:SetText(e.name .. (e.lod and "  ·  carga a demanda" or ""))
	local st = self.st[e.name] or { "", "", "dim" }
	d.status:SetText(st[2]); UI.Color(d.status, C[st[3]] or C.dim)
	local meta = {}
	if e.version then meta[#meta + 1] = "Versión " .. e.version end
	if e.author ~= "" then meta[#meta + 1] = "Autor: " .. e.author end
	if e.cat then meta[#meta + 1] = "Categoría: " .. e.cat end
	if P.mem[e.name] then meta[#meta + 1] = "Memoria: " .. FormatMem(P.mem[e.name]) end
	if e.web then meta[#meta + 1] = e.web end
	d.meta:SetText(table.concat(meta, "\n"))
	local notes = e.notes or ""
	if notes:len() > 300 then notes = notes:sub(1, 300) .. "..." end
	d.notes:SetText(notes)
	local deps = {}
	if #e.deps > 0 then deps[#deps + 1] = HEX.text .. "Necesita:|r " .. DepLine(e.deps) end
	if #e.opt > 0 then deps[#deps + 1] = HEX.text .. "Opcionales:|r " .. DepLine(e.opt) end
	if #e.needed > 0 then deps[#deps + 1] = HEX.text .. "Lo necesitan:|r " .. DepLine(e.needed) end
	if e.reason and e.reason ~= "DISABLED" and e.reason ~= "DEMAND_LOADED" then deps[#deps + 1] = HEX.text .. "El juego dice:|r " .. HEX.warn .. P.ReasonText(e.reason) .. "|r" end
	d.deps:SetText(table.concat(deps, "\n\n"))
	local on = P:IsEnabled(e)
	d.toggle:SetLabel(on and "Desactivar" or "Activar"); d.toggle:SetKind(on and "normal" or "accent")
	d.toggle:SetActive(e.name ~= ADDON)
	d.load:SetActive(e.lod and not A.IsLoaded(e.name))
	d.protect:SetLabel(P:IsProtected(e.name) and "Desproteger" or "Proteger")
	d.protect:SetActive(e.name ~= ADDON)
end

function L:Select(name, scroll)
	local e = P:Get(name)
	self.sel = e
	if scroll and e then
		-- que se vea aunque esté en un grupo plegado o filtrado
		self.filtro = "todos"; self.busca = ""; if self.search then self.search:SetText("") end
		local gk = self:GroupOf(e, (self.st[e.name] or {})[1])
		if gk then P.db.plegados[P.db.agrupar .. ":" .. gk] = false end
	end
	self:Update()
	if scroll and e then
		for i, it in ipairs(self.list.items) do if it.e == e then self.list:ScrollTo(i) break end end
	end
end

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
function L:Build(f)
	local search = UI.Edit(f, 230, 26, "Buscar por nombre, autor o nota...")
	search:SetPoint("TOPLEFT", 16, -12)
	search.onChange = function(v) L.busca = v or ""; L:Update() end
	self.search = search

	self.group = UI.Dropdown(f, 170, function()
		for _, m in ipairs(MODES) do if m[1] == P.db.agrupar then return m[2] end end
	end, function()
		local t = {}
		for _, m in ipairs(MODES) do t[#t + 1] = { text = m[2], checked = P.db.agrupar == m[1], func = function() P.db.agrupar = m[1]; L.group:Refresh(); L:Update() end } end
		t[#t + 1] = { text = "Bibliotecas en su grupo", checked = P.db.librerias, func = function() P.db.librerias = not P.db.librerias; L:Update() end }
		return t
	end, "Agrupar:")
	self.group:SetPoint("LEFT", search, "RIGHT", 8, 0)

	if A.PERCHAR then
		self.charDD = UI.Dropdown(f, 190, function() return P.char or "Todos los personajes" end, function()
			return {
				{ text = P.Me() .. " (este personaje)", checked = P.char ~= nil, func = function() P.char = P.Me(); L.charDD:Refresh(); P:Changed() end },
				{ text = "Todos los personajes", checked = P.char == nil, func = function() P.char = nil; L.charDD:Refresh(); P:Changed() end },
			}
		end, "Para:")
		self.charDD:SetPoint("LEFT", self.group, "RIGHT", 8, 0)
	end

	local off = UI.Button(f, "Desactivar todo", nil, 26, "ghost")
	off:SetPoint("TOPRIGHT", -16, -12)
	off.tip = { "Desactivar todo", "Desactiva todos los accesorios menos los protegidos y este. Se guarda una copia automática." }
	off:SetScript("OnClick", function()
		UI.Dialog("Desactivar todo", "Se desactivan todos los accesorios menos los protegidos. Se guarda una copia automática para volver atrás.",
			{ { "Desactivar todo", function() P:SetAll(false) end, "danger" }, { "Cancelar" } })
	end)
	local on = UI.Button(f, "Activar todo", nil, 26, "ghost")
	on:SetPoint("RIGHT", off, "LEFT", -6, 0)
	on:SetScript("OnClick", function() P:SetAll(true) end)

	-- filtros
	self.chips = {}
	local prev
	for _, fl in ipairs(FILTERS) do
		local b = UI.Button(f, fl[2], nil, 20, "ghost")
		b.txt:SetFont(UI.FONT, 10, "")
		if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 16, -46) end
		b:SetScript("OnClick", function() L.filtro = fl[1]; L:Update() end)
		b.key, b.label = fl[1], fl[2]
		self.chips[#self.chips + 1] = b
		prev = b
	end

	local DW = 272
	local list = UI.List(f, 24, MakeRow, UpdateRow)
	list:SetPoint("TOPLEFT", 16, -74)
	list:SetPoint("BOTTOMRIGHT", -(16 + DW + 10), 10)
	self.list = list
	self.empty = UI.Text(f, 12, C.faint); self.empty:SetPoint("CENTER", list, "CENTER"); self.empty:SetText("Ningún accesorio coincide.")
	self.detail = self:BuildDetail(f)
	self.detail:SetPoint("TOPRIGHT", -16, -74); self.detail:SetPoint("BOTTOMRIGHT", -16, 10); self.detail:SetWidth(DW)
	self:UpdateMemory()
end

function L:Update()
	if not self.list then return end
	-- tras volver a leer los accesorios, la ficha elegida es otra tabla con el mismo nombre
	if self.sel then self.sel = P:Get(self.sel.name) end
	local items = self:Build_Items()
	self.list:SetItems(items, true)
	UI.Show(self.empty, #items == 0)
	for _, b in ipairs(self.chips) do
		b:SetLabel(("%s %s%d|r"):format(b.label, HEX.faint, self.counts[b.key] or 0))
		b:SetOn(self.filtro == b.key)
	end
	self:UpdateDetail()
	if self.charDD then self.charDD:Refresh() end
end

function L:OnHide() end
