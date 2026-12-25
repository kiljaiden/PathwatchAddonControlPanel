--[[ Pathwatch Addon Control Panel - Paginas/Conjuntos.lua
     Conjuntos con nombre (usar solo, añadir, quitar, exportar, importar, automático por personaje)
     y las copias automáticas que se guardan antes de cada cambio grande.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local P, UI, A, W = ns.P, ns.UI, ns.A, ns.W
local C, HEX = UI.C, UI.HEX

local S = {
	title = "Conjuntos",
	icon = "Interface\\Icons\\INV_Misc_Book_09",
	sub = "Guarda combinaciones de accesorios y cámbialas en un momento (bandas, JcJ, subir de nivel...)",
}
W:Page("conjuntos", S)

local function Trim(s) return ((s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function When(t)
	if not t then return "" end
	return date("%d/%m %H:%M", t)
end

function S:Items()
	local items = {}
	items[#items + 1] = { head = "Mis conjuntos" }
	if #P.db.conjuntos == 0 then items[#items + 1] = { note = "Todavía no hay ninguno." } end
	for _, s in ipairs(P.db.conjuntos) do items[#items + 1] = { set = s } end
	items[#items + 1] = { head = "Copias automáticas" }
	if #P.db.copias == 0 then items[#items + 1] = { note = "Se crean solas antes de cada cambio grande." } end
	for _, c in ipairs(P.db.copias) do items[#items + 1] = { copy = c } end
	return items
end

local function MakeRow(r)
	r.bg = UI.Tex(r, "BACKGROUND", C.cardHi); r.bg:SetAllPoints(); r.bg:Hide()
	r.selbar = UI.Tex(r, "ARTWORK", C.accent); r.selbar:SetPoint("TOPLEFT"); r.selbar:SetPoint("BOTTOMLEFT"); r.selbar:SetWidth(2); r.selbar:Hide()
	r.name = UI.Text(r, 12); r.name:SetPoint("TOPLEFT", 12, -6); r.name:SetPoint("RIGHT", -60, 0)
	r.sub = UI.Text(r, 10, C.dim); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.sub:SetPoint("RIGHT", -8, 0)
	r.badge = UI.Text(r, 9, C.accent); r.badge:SetPoint("TOPRIGHT", -8, -7)
	r:SetScript("OnEnter", function(self) if self.item and (self.item.set or self.item.copy) then self.bg:Show() end end)
	r:SetScript("OnLeave", function(self) if not (self.item and S.sel == (self.item.set or self.item.copy)) then self.bg:Hide() end end)
	r:SetScript("OnClick", function(self)
		local it = self.item
		if it and (it.set or it.copy) then S.sel = it.set or it.copy; S.selKind = it.set and "set" or "copy"; S:Update() end
	end)
end

local function UpdateRow(r, it)
	r.bg:Hide(); r.selbar:Hide(); r.badge:SetText("")
	if it.head then
		r.name:SetText(it.head:upper()); UI.Color(r.name, C.accent); r.name:SetFont(UI.FONT, 10, "")
		r.sub:SetText("")
		return
	end
	r.name:SetFont(UI.FONT, 12, "")
	if it.note then r.name:SetText(it.note); UI.Color(r.name, C.faint); r.sub:SetText(""); return end
	UI.Color(r.name, C.text)
	local list
	if it.set then
		list = it.set.list
		r.name:SetText(it.set.name)
		if P:AutoSet() == it.set.name then r.badge:SetText("AUTOMÁTICO") end
	else
		list = it.copy.list
		r.name:SetText(it.copy.label or "Copia")
	end
	local miss = P:Missing(list)
	local sub = ("%d accesorios"):format(#list)
	if miss > 0 then sub = sub .. HEX.warn .. (" · %d sin instalar|r"):format(miss) end
	if it.copy then sub = When(it.copy.t) .. " · " .. sub end
	r.sub:SetText(sub)
	if S.sel == (it.set or it.copy) then r.bg:Show(); r.selbar:Show() end
end

-------------------------------------------------------------------------------
-- Ficha del conjunto o copia
-------------------------------------------------------------------------------
local function MakeAddonRow(r)
	r.dot = UI.Tex(r, "ARTWORK", C.good); r.dot:SetSize(6, 6); r.dot:SetPoint("LEFT", 6, 0)
	r.name = UI.Text(r, 11); r.name:SetPoint("LEFT", 18, 0); r.name:SetPoint("RIGHT", -30, 0)
	r.x = UI.Link(r, "x", 12, C.faint); r.x:SetPoint("RIGHT", -4, 0)
	r.x.tip = { "Quitar del conjunto" }
	r.x:SetScript("OnClick", function()
		local s = S.sel
		if S.selKind ~= "set" or not r.item then return end
		for i = #s.list, 1, -1 do if s.list[i] == r.item then table.remove(s.list, i) end end
		P:Changed()
	end)
	r:SetScript("OnClick", function(self) if self.item and P:Get(self.item) then W:Goto(self.item) end end)
end

local function UpdateAddonRow(r, name)
	local e = P:Get(name)
	if not e then
		r.name:SetText(name .. HEX.faint .. "  no instalado|r"); UI.Color(r.name, C.dim)
		r.dot:SetVertexColor(C.bad[1], C.bad[2], C.bad[3])
	else
		r.name:SetText(e.clean); UI.Color(r.name, C.text)
		local on = P:IsEnabled(e, "me")
		local c = on and C.good or C.faint
		r.dot:SetVertexColor(c[1], c[2], c[3])
	end
	UI.Show(r.x, S.selKind == "set")
end

function S:Build(f)
	local new = UI.Button(f, "Guardar lo activado como conjunto", nil, 26, "accent")
	new:SetPoint("TOPLEFT", 16, -12)
	new:SetScript("OnClick", function()
		UI.Dialog("Conjunto nuevo", "Se guardan los accesorios activados ahora mismo. Nombre:",
			{ { "Guardar", function(v)
				v = Trim(v)
				if v == "" then return end
				local function save() S.sel = P:SaveSet(v); S.selKind = "set"; S:Update() end
				if P:FindSet(v) then
					UI.Dialog("Ya existe", ("Ya hay un conjunto «%s». ¿Sustituirlo?"):format(v), { { "Sustituir", save, "danger" }, { "Cancelar" } })
				else save() end
			end, "accent" }, { "Cancelar" } }, { edit = "" })
	end)
	local imp = UI.Button(f, "Importar", nil, 26)
	imp:SetPoint("LEFT", new, "RIGHT", 8, 0)
	imp.tip = { "Importar", "Pega el texto que te pasó otro jugador (empieza por PACP1~) o una lista de carpetas separadas por comas." }
	imp:SetScript("OnClick", function()
		UI.Dialog("Importar conjunto", "Pega aquí el texto del conjunto:", { { "Importar", function(v)
			local name, list = P:Import(v)
			if not name then P.Print("No se entiende ese texto."); return end
			local base, n = name, 1
			while P:FindSet(name) do n = n + 1; name = base .. " " .. n end
			S.sel = P:SaveSet(name, list); S.selKind = "set"
			local miss = P:Missing(list)
			P.Print(("Conjunto «%s» importado (%d accesorios%s)."):format(name, #list, miss > 0 and (", " .. miss .. " sin instalar") or ""))
			S:Update()
		end, "accent" }, { "Cancelar" } }, { multi = "" })
	end)
	if type(ACP_Data) == "table" then
		local acp = UI.Button(f, "Traer de Addon Control Panel", nil, 26, "ghost")
		acp:SetPoint("LEFT", imp, "RIGHT", 8, 0)
		acp:SetScript("OnClick", function() P:ImportACP(ACP_Data); S:Update() end)
	end

	local list = UI.List(f, 40, MakeRow, UpdateRow)
	list:SetPoint("TOPLEFT", 16, -50); list:SetPoint("BOTTOMLEFT", 16, 10); list:SetWidth(280)
	self.list = list

	-- ficha
	local d = CreateFrame("Frame", nil, f)
	d:SetPoint("TOPLEFT", list, "TOPRIGHT", 12, 0); d:SetPoint("BOTTOMRIGHT", -16, 10)
	d.bg = UI.Tex(d, "BACKGROUND", C.card); d.bg:SetAllPoints()
	UI.Border(d, C.line)
	self.d = d
	d.empty = UI.Text(d, 11, C.faint); d.empty:SetPoint("CENTER"); d.empty:SetWidth(300); d.empty:SetJustifyH("CENTER")
	d.empty:SetText("Elige un conjunto o una copia.\n\n«Usar solo este» deja activos exactamente sus accesorios (más sus dependencias y los protegidos).")
	local c = CreateFrame("Frame", nil, d); c:SetAllPoints(); d.c = c
	d.title = UI.Text(c, 15); d.title:SetPoint("TOPLEFT", 16, -14); d.title:SetPoint("RIGHT", -16, 0)
	d.info = UI.Text(c, 10, C.dim); d.info:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -5); d.info:SetPoint("RIGHT", -16, 0)

	local function apply(modo)
		local s = S.sel
		local label = (S.selKind == "set") and ("Antes de usar «" .. s.name .. "»") or "Antes de restaurar una copia"
		P:ApplyList(s.list, modo, label)
	end
	d.only = UI.Button(c, "Usar solo este", 130, 26, "accent"); d.only:SetPoint("TOPLEFT", d.info, "BOTTOMLEFT", 0, -12)
	d.only.tip = { "Usar solo este", "Desactiva lo que no está en el conjunto (salvo los protegidos) y activa lo que sí, con sus dependencias." }
	d.only:SetScript("OnClick", function() apply("solo") end)
	d.add = UI.Button(c, "Añadir", 90, 26); d.add:SetPoint("LEFT", d.only, "RIGHT", 6, 0)
	d.add.tip = { "Añadir", "Activa los accesorios del conjunto sin desactivar ningún otro." }
	d.add:SetScript("OnClick", function() apply("anadir") end)
	d.rem = UI.Button(c, "Quitar", 90, 26); d.rem:SetPoint("LEFT", d.add, "RIGHT", 6, 0)
	d.rem.tip = { "Quitar", "Desactiva los accesorios del conjunto (menos los protegidos)." }
	d.rem:SetScript("OnClick", function() apply("quitar") end)
	d.reload = UI.Button(c, "Usar solo este y recargar", nil, 24, "ghost"); d.reload:SetPoint("TOPLEFT", d.only, "BOTTOMLEFT", 0, -8)
	d.reload:SetScript("OnClick", function() apply("solo"); A.Reload() end)

	d.update = UI.Button(c, "Guardar lo activado aquí", nil, 24, "ghost"); d.update:SetPoint("LEFT", d.reload, "RIGHT", 6, 0)
	d.update:SetScript("OnClick", function()
		local s = S.sel
		if S.selKind == "set" then
			UI.Dialog("Actualizar conjunto", ("«%s» pasará a tener los accesorios activados ahora."):format(s.name),
				{ { "Actualizar", function() P:SaveSet(s.name); S:Update() end, "accent" }, { "Cancelar" } })
		else
			UI.Dialog("Guardar como conjunto", "Nombre del conjunto nuevo:", { { "Guardar", function(v)
				v = Trim(v); if v == "" then return end
				S.sel = P:SaveSet(v, { unpack(s.list) }); S.selKind = "set"; S:Update()
			end, "accent" }, { "Cancelar" } }, { edit = "" })
		end
	end)
	d.rename = UI.Button(c, "Renombrar", nil, 24, "ghost"); d.rename:SetPoint("TOPLEFT", d.reload, "BOTTOMLEFT", 0, -6)
	d.rename:SetScript("OnClick", function()
		local s = S.sel
		UI.Dialog("Renombrar", "Nombre nuevo:", { { "Renombrar", function(v)
			v = Trim(v); if v == "" or v == s.name then return end
			if not P:RenameSet(s.name, v) then P.Print("Ya hay un conjunto con ese nombre.") end
			S:Update()
		end, "accent" }, { "Cancelar" } }, { edit = s.name })
	end)
	d.export = UI.Button(c, "Exportar", nil, 24, "ghost"); d.export:SetPoint("LEFT", d.rename, "RIGHT", 6, 0)
	d.export:SetScript("OnClick", function()
		local s = S.sel
		local name = S.selKind == "set" and s.name or (s.label or "Copia")
		UI.Dialog("Exportar", "Copia este texto (Ctrl+C) y pásaselo a quien quieras. Se importa en la página Conjuntos.",
			{ { "Cerrar" } }, { multi = P:Export(name, s.list), readOnly = true })
	end)
	d.auto = UI.Button(c, "Automático aquí", nil, 24, "ghost"); d.auto:SetPoint("LEFT", d.export, "RIGHT", 6, 0)
	d.auto.tip = { "Automático en este personaje", "Al entrar con este personaje, si sus accesorios no coinciden con el conjunto, te pregunta si quieres aplicarlo y recargar." }
	d.auto:SetScript("OnClick", function()
		local s = S.sel
		P:SetAutoSet(P:AutoSet() == s.name and nil or s.name); S:Update()
	end)
	d.del = UI.Button(c, "Borrar", nil, 24, "danger"); d.del:SetPoint("LEFT", d.auto, "RIGHT", 6, 0)
	d.del:SetScript("OnClick", function()
		local s, kind = S.sel, S.selKind
		UI.Dialog("Borrar", ("¿Borrar «%s»?"):format(kind == "set" and s.name or (s.label or "la copia")), { { "Borrar", function()
			if kind == "set" then P:DeleteSet(s.name)
			else for i, x in ipairs(P.db.copias) do if x == s then table.remove(P.db.copias, i) break end end end
			S.sel = nil; S:Update()
		end, "danger" }, { "Cancelar" } })
	end)

	d.diff = UI.Text(c, 10, C.dim); d.diff:SetPoint("TOPLEFT", d.rename, "BOTTOMLEFT", 0, -12); d.diff:SetPoint("RIGHT", -16, 0)
	d.addons = UI.List(c, 20, MakeAddonRow, UpdateAddonRow)
	d.addons:SetPoint("TOPLEFT", d.diff, "BOTTOMLEFT", 0, -8); d.addons:SetPoint("BOTTOMRIGHT", -12, 12)
end

function S:Update()
	if not self.list then return end
	-- la selección puede haber desaparecido
	local found = false
	for _, s in ipairs(P.db.conjuntos) do if s == self.sel then found = true end end
	for _, s in ipairs(P.db.copias) do if s == self.sel then found = true end end
	if not found then self.sel = nil end
	self.list:SetItems(self:Items(), true)
	local d, s = self.d, self.sel
	UI.Show(d.c, s ~= nil); UI.Show(d.empty, s == nil)
	if not s then return end
	local isSet = self.selKind == "set"
	d.title:SetText(isSet and s.name or (s.label or "Copia automática"))
	local info = ("%d accesorios · %s"):format(#s.list, When(s.t))
	if isSet and P:AutoSet() == s.name then info = info .. HEX.accent .. " · automático en este personaje|r" end
	d.info:SetText(info)
	local n = P:DiffCount(s.list)
	d.diff:SetText(n == 0 and (HEX.good .. "Coincide con lo que tienes activado ahora.|r") or (("Usarlo cambiaría %s%d|r accesorio%s."):format(HEX.warn, n, n == 1 and "" or "s")))
	d.update:SetLabel(isSet and "Guardar lo activado aquí" or "Guardar como conjunto")
	UI.Show(d.rename, isSet); UI.Show(d.auto, isSet)
	d.auto:SetOn(isSet and P:AutoSet() == s.name)
	d.del:ClearAllPoints()
	if isSet then d.del:SetPoint("LEFT", d.auto, "RIGHT", 6, 0) else d.del:SetPoint("LEFT", d.export, "RIGHT", 6, 0) end
	d.export:ClearAllPoints()
	if isSet then d.export:SetPoint("LEFT", d.rename, "RIGHT", 6, 0) else d.export:SetPoint("TOPLEFT", d.reload, "BOTTOMLEFT", 0, -6) end
	d.reload:SetLabel(isSet and "Usar solo este y recargar" or "Restaurar y recargar")
	d.only:SetLabel(isSet and "Usar solo este" or "Restaurar")
	local sorted = {}
	for _, x in ipairs(s.list) do sorted[#sorted + 1] = x end
	table.sort(sorted, function(a, b)
		local ea, eb = P:Get(a), P:Get(b)
		return (ea and ea.clean or a):lower() < (eb and eb.clean or b):lower()
	end)
	d.addons:SetItems(sorted, true)
end
