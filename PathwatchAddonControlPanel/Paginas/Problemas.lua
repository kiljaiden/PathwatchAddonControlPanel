--[[ Pathwatch Addon Control Panel - Paginas/Problemas.lua
     Accesorios que no cargan y por qué, con arreglo de un clic; accesorios desfasados; y el buscador del culpable.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local P, UI, A, W = ns.P, ns.UI, ns.A, ns.W
local C, HEX = UI.C, UI.HEX

local Q = {
	title = "Problemas",
	icon = "Interface\\Icons\\Spell_Holy_DispelMagic",
	sub = "Lo que no carga, por qué, y cómo encontrar el accesorio que da guerra",
}
W:Page("problemas", Q)

--- Lista de problemas: { e, text, fix = { label, fn } }
function Q:Collect()
	local out = {}
	for _, e in ipairs(P.addons) do
		local on = P:IsEnabled(e, "me")
		if on and not A.IsLoaded(e.name) then
			local missing, off = P:DepIssues(e, "me")
			local _, _, _, _, reason = A.Info(e.i)
			if missing then
				out[#out + 1] = { e = e, kind = "bad", text = "Le falta instalar: " .. table.concat(missing, ", ") }
			elseif off then
				local names = {}
				for _, n in ipairs(off) do local x = P:Get(n); names[#names + 1] = x and x.clean or n end
				out[#out + 1] = { e = e, kind = "bad", text = "Necesita activar: " .. table.concat(names, ", "),
					fix = { "Activarlas", function() local c = P.char; P.char = A.PERCHAR and P.Me() or nil; P:Enable(e.name, true); P.char = c; P:Changed() end } }
			elseif reason == "INTERFACE_VERSION" then
				out[#out + 1] = { e = e, kind = "warn", text = "Desfasado: es de otra versión del juego.", desfasado = true }
			elseif reason and P.REASONS[reason] and reason ~= "DISABLED" and reason ~= "DEMAND_LOADED" then
				out[#out + 1] = { e = e, kind = "bad", text = P.ReasonText(reason),
					fix = { "Desactivar", function() P:Disable(e.name); P:Changed() end } }
			end
		end
	end
	table.sort(out, function(a, b) return a.e.clean:lower() < b.e.clean:lower() end)
	return out
end

function Q:Count()
	local ok, list = pcall(self.Collect, self)
	return ok and #list or 0
end

local function MakeRow(r)
	r.bg = UI.Tex(r, "BACKGROUND", C.card); r.bg:SetPoint("TOPLEFT", 0, -2); r.bg:SetPoint("BOTTOMRIGHT", 0, 2)
	r.edge = UI.Tex(r, "ARTWORK", C.bad); r.edge:SetPoint("TOPLEFT", 0, -2); r.edge:SetPoint("BOTTOMLEFT", 0, 2); r.edge:SetWidth(3)
	r.name = UI.Text(r, 12); r.name:SetPoint("TOPLEFT", 14, -9); r.name:SetPoint("RIGHT", -130, 0)
	r.text = UI.Text(r, 10, C.dim); r.text:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4); r.text:SetPoint("RIGHT", -130, 0)
	r.fix = UI.Button(r, "", 110, 24); r.fix:SetPoint("RIGHT", -10, 0)
	r.fix:SetScript("OnClick", function() local it = r.item; if it and it.fix then it.fix[2]() end end)
	r:SetScript("OnClick", function(self) if self.item then W:Goto(self.item.e.name) end end)
end

local function UpdateRow(r, it)
	local c = C[it.kind] or C.bad
	r.edge:SetVertexColor(c[1], c[2], c[3])
	r.name:SetText(it.e.clean .. HEX.faint .. "  " .. it.e.name .. "|r")
	r.text:SetText(it.text)
	if it.fix then r.fix:SetLabel(it.fix[1]); r.fix:SetWidth(110); r.fix:Show() else r.fix:Hide() end
end

function Q:Build(f)
	-- buscador del culpable
	local b = CreateFrame("Frame", nil, f)
	b:SetPoint("TOPLEFT", 16, -12); b:SetPoint("RIGHT", -16, 0); b:SetHeight(104)
	b.bg = UI.Tex(b, "BACKGROUND", C.card); b.bg:SetAllPoints()
	UI.Border(b, C.accentDim)
	local icon = b:CreateTexture(nil, "ARTWORK"); icon:SetSize(40, 40); icon:SetPoint("TOPLEFT", 14, -14)
	icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_02"); icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local t = UI.Text(b, 14); t:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -2); t:SetText("Buscar al culpable")
	b.desc = UI.Text(b, 10, C.dim); b.desc:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -6); b.desc:SetPoint("RIGHT", -170, 0)
	b.go = UI.Button(b, "Empezar", 140, 28, "accent"); b.go:SetPoint("TOPRIGHT", -14, -16)
	b.go:SetScript("OnClick", function()
		if P.db.bisect then P:BisectAsk(); return end
		local n = 0
		for _, e in ipairs(P.addons) do if e.name ~= ADDON and not P:IsProtected(e.name) and P:IsEnabled(e, "me") then n = n + 1 end end
		UI.Dialog("Buscar al culpable",
			("Se probará con la mitad de tus %d accesorios activos, recargando cada vez, y tú dirás si el problema sigue. Serán unas %d recargas.\n\nLos protegidos se quedan siempre activos. Al terminar se deja todo como estaba."):format(n, P.BisectSteps(n)),
			{ { "Empezar (recarga)", function() P:BisectStart() end, "accent" }, { "Cancelar" } })
	end)
	b.cancel = UI.Button(b, "Cancelar y restaurar", 140, 24, "ghost"); b.cancel:SetPoint("TOPRIGHT", b.go, "BOTTOMRIGHT", 0, -6)
	b.cancel:SetScript("OnClick", function() P:BisectRestore(false) end)
	self.bis = b

	-- desfasados
	local vc = A.VersionCheck()
	if vc ~= nil then
		self.vt = UI.Toggle(f, "Cargar accesorios desfasados",
			"Deja cargar los accesorios hechos para otra versión del juego (se aplica al recargar).",
			function() return not A.VersionCheck() end,
			function(v) A.SetVersionCheck(not v); P:Changed() end, 420)
		self.vt:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 2, -12)
	end

	local list = UI.List(f, 50, MakeRow, UpdateRow)
	list:SetPoint("TOPLEFT", 16, vc ~= nil and -172 or -128); list:SetPoint("BOTTOMRIGHT", -16, 10)
	self.list = list
	self.ok = UI.Text(f, 13, C.good); self.ok:SetPoint("TOP", list, "TOP", 0, -40)
	self.ok:SetText("Todo en orden: todos los accesorios activados se han cargado.")
end

function Q:Update()
	if not self.list then return end
	local b = self.bis
	local s = P.db.bisect
	if s then
		b.desc:SetText(("En marcha: paso %d, quedan %d sospechosos de %d. Pulsa «Responder» para seguir."):format(s.paso or 0, s.cand and #s.cand or 0, s.total or 0))
		b.go:SetLabel("Responder"); b.cancel:Show()
	else
		b.desc:SetText("¿Errores, cierres o algo raro y no sabes qué accesorio es? Se desactiva la mitad, recargas, dices si sigue pasando, y se repite hasta dar con él.")
		b.go:SetLabel("Empezar"); b.cancel:Hide()
	end
	if self.vt then self.vt:Refresh() end
	local items = self:Collect()
	self.list:SetItems(items, true)
	UI.Show(self.ok, #items == 0)
end
