--[[ Pathwatch Addon Control Panel - Ventana.lua
     Ventana principal: barra lateral con las páginas, cabecera, contenido y barra de cambios pendientes.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, UI, A = ns.P, ns.UI, ns.A
local C, HEX = UI.C, UI.HEX
local W = { pages = {}, order = {} }
ns.W = W
ns.Pages = W.pages

--- Cada página: W:Page(clave, { title, sub, icon, Build(self, parent), Update(self) })
function W:Page(key, def)
	def.key = key
	self.pages[key] = def
	self.order[#self.order + 1] = key
end

local RAIL = 168

function W:Build()
	if self.f then return self.f end
	local db = P.db
	local f = CreateFrame("Frame", "PathwatchACPFrame", UIParent)
	self.f = f
	f:SetSize(db.w or 920, db.h or 580)
	f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true)
	f:EnableMouse(true); f:SetMovable(true); f:SetResizable(true)
	if f.SetResizeBounds then f:SetResizeBounds(780, 460) elseif f.SetMinResize then f:SetMinResize(780, 460) end
	if db.pos then f:SetPoint(db.pos[1], UIParent, db.pos[3], db.pos[4], db.pos[5]) else f:SetPoint("CENTER") end
	f.bg = UI.Tex(f, "BACKGROUND", C.bg, 0.97); f.bg:SetAllPoints()
	UI.Border(f, C.line)
	UI.Shadow(f, 18)
	tinsert(UISpecialFrames, "PathwatchACPFrame")

	local function save()
		local p, _, rp, x, y = f:GetPoint(1)
		db.pos = { p, nil, rp, x, y }
		db.w, db.h = math.floor(f:GetWidth()), math.floor(f:GetHeight())
	end

	-- barra lateral
	local rail = CreateFrame("Frame", nil, f)
	rail:SetPoint("TOPLEFT"); rail:SetPoint("BOTTOMLEFT"); rail:SetWidth(RAIL)
	rail.bg = UI.Tex(rail, "BACKGROUND", C.rail); rail.bg:SetAllPoints()
	local sep = UI.Tex(rail, "BORDER", C.line); sep:SetPoint("TOPRIGHT"); sep:SetPoint("BOTTOMRIGHT"); sep:SetWidth(1)
	rail:EnableMouse(true); rail:RegisterForDrag("LeftButton")
	rail:SetScript("OnDragStart", function() f:StartMoving() end)
	rail:SetScript("OnDragStop", function() f:StopMovingOrSizing(); save() end)
	local logo = rail:CreateTexture(nil, "ARTWORK"); logo:SetTexture(UI.MEDIA .. "Logo"); logo:SetSize(44, 44); logo:SetPoint("TOPLEFT", 12, -12)
	local t1 = UI.Text(rail, 14, C.text); t1:SetPoint("TOPLEFT", logo, "TOPRIGHT", 8, -6); t1:SetText("Pathwatch")
	local t2 = UI.Text(rail, 10, C.accent); t2:SetPoint("TOPLEFT", t1, "BOTTOMLEFT", 0, -3); t2:SetText("Addon Control Panel")
	self.nav = {}
	local y = -76
	for _, key in ipairs(self.order) do
		local pg = self.pages[key]
		local b = CreateFrame("Button", nil, rail)
		b:SetSize(RAIL - 16, 30); b:SetPoint("TOPLEFT", 8, y)
		b.hl = UI.Tex(b, "BACKGROUND", C.cardHi); b.hl:SetAllPoints(); b.hl:Hide()
		b.sel = UI.Tex(b, "ARTWORK", C.accent); b.sel:SetPoint("TOPLEFT"); b.sel:SetPoint("BOTTOMLEFT"); b.sel:SetWidth(3); b.sel:Hide()
		b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(16, 16); b.icon:SetPoint("LEFT", 12, 0)
		b.icon:SetTexture(pg.icon); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b.txt = UI.Text(b, 12, C.dim); b.txt:SetPoint("LEFT", 36, 0); b.txt:SetText(pg.title)
		b.badge = UI.Text(b, 10, C.warn); b.badge:SetPoint("RIGHT", -8, 0)
		b:SetScript("OnEnter", function(s) if W.cur ~= key then s.hl:Show() end end)
		b:SetScript("OnLeave", function(s) s.hl:Hide() end)
		b:SetScript("OnClick", function() W:Show(key) end)
		self.nav[key] = b
		y = y - 32
	end
	local foot = UI.Text(rail, 9, C.faint); foot:SetPoint("BOTTOMLEFT", 12, 30); foot:SetPoint("RIGHT", -8, 0)
	foot:SetText("Versión " .. P.VERSION .. " · cliente " .. A.BUILD)
	local foot2 = UI.Text(rail, 9, C.faint); foot2:SetPoint("BOTTOMLEFT", 12, 12); foot2:SetPoint("RIGHT", -8, 0)
	foot2:SetText("Creado por Don Arequipa")

	-- cabecera
	local head = CreateFrame("Frame", nil, f)
	head:SetPoint("TOPLEFT", RAIL, 0); head:SetPoint("TOPRIGHT"); head:SetHeight(52)
	head:EnableMouse(true); head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() f:StartMoving() end)
	head:SetScript("OnDragStop", function() f:StopMovingOrSizing(); save() end)
	self.title = UI.Text(head, 17, C.text); self.title:SetPoint("TOPLEFT", 20, -12)
	self.sub = UI.Text(head, 10, C.dim); self.sub:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -4)
	local close = UI.Link(head, "x", 16, C.dim); close:SetPoint("TOPRIGHT", -8, -6)
	close:SetScript("OnClick", function() f:Hide() end)
	local aa = ns.Letra:Button(head, { acento = C.accent, fondo = C.card, texto = C.text, tenue = C.dim, panel = C.bg }, true, "Letra y escala")
	aa:SetPoint("TOPRIGHT", -34, -12)
	local hl = UI.Tex(head, "BORDER", C.line); hl:SetPoint("BOTTOMLEFT"); hl:SetPoint("BOTTOMRIGHT"); hl:SetHeight(1)

	-- contenido
	local body = CreateFrame("Frame", nil, f)
	body:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0)
	body:SetPoint("BOTTOMRIGHT", 0, 46)
	self.body = body

	-- barra de cambios pendientes
	local bar = CreateFrame("Frame", nil, f)
	bar:SetPoint("BOTTOMLEFT", RAIL, 0); bar:SetPoint("BOTTOMRIGHT"); bar:SetHeight(46)
	bar.bg = UI.Tex(bar, "BACKGROUND", C.rail); bar.bg:SetAllPoints()
	local bl = UI.Tex(bar, "BORDER", C.line); bl:SetPoint("TOPLEFT"); bl:SetPoint("TOPRIGHT"); bl:SetHeight(1)
	bar.dot = UI.Tex(bar, "ARTWORK", C.good); bar.dot:SetSize(8, 8); bar.dot:SetPoint("LEFT", 20, 0)
	bar.txt = UI.Text(bar, 12, C.text); bar.txt:SetPoint("LEFT", bar.dot, "RIGHT", 10, 0)
	bar.reload = UI.Button(bar, "Recargar interfaz", nil, 28, "accent"); bar.reload:SetPoint("RIGHT", -24, 0)
	bar.reload:SetScript("OnClick", function() A.Reload() end)
	bar.undo = UI.Button(bar, "Deshacer cambios", nil, 28); bar.undo:SetPoint("RIGHT", bar.reload, "LEFT", -8, 0)
	bar.undo:SetScript("OnClick", function() P:Undo() end)
	bar.undo.tip = { "Deshacer cambios", "Vuelve a dejar los accesorios como estaban al entrar en esta sesión." }
	bar.txt:SetPoint("RIGHT", bar.undo, "LEFT", -10, 0)
	bar:EnableMouse(true)
	bar:SetScript("OnEnter", function(s)
		local ch = P:Changes()
		if #ch == 0 then return end
		GameTooltip:SetOwner(s, "ANCHOR_TOP")
		GameTooltip:AddLine("Cambios desde que entraste", 1, 1, 1)
		for i, e in ipairs(ch) do
			if i > 20 then GameTooltip:AddLine(("... y %d más"):format(#ch - 20), C.dim[1], C.dim[2], C.dim[3]); break end
			local on = P:IsEnabled(e, "me")
			GameTooltip:AddLine((on and (HEX.good .. "+ ") or (HEX.bad .. "- ")) .. e.clean .. "|r")
		end
		GameTooltip:Show()
	end)
	bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
	self.bar = bar

	-- asa para cambiar el tamaño
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(14, 14); grip:SetPoint("BOTTOMRIGHT", -2, 2); grip:SetFrameLevel(bar:GetFrameLevel() + 5)
	for i = 1, 3 do
		local t = UI.Tex(grip, "OVERLAY", C.lineHi); t:SetSize(i * 4, 1); t:SetPoint("BOTTOMRIGHT", -2, 2 + (i - 1) * 4)
	end
	grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); save() end)

	f:SetScript("OnShow", function()
		P:Scan()
		W:Show(W.cur or "lista")
		if P.db.bisect then P.After(0.2, function() P:BisectAsk() end) end
	end)
	f:SetScript("OnHide", function() if W.cur and W.pages[W.cur].OnHide then W.pages[W.cur]:OnHide() end end)
	ns.Letra:Add(f, { escala = true })
	f:Hide()
	return f
end

function W:Show(key)
	local f = self:Build()
	if self.cur and self.cur ~= key then
		local old = self.pages[self.cur]
		if old.frame then old.frame:Hide() end
		if old.OnHide then old:OnHide() end
	end
	self.cur = key
	local pg = self.pages[key]
	if not pg.frame then
		pg.frame = CreateFrame("Frame", nil, self.body)
		pg.frame:SetAllPoints(self.body)
		pg:Build(pg.frame)
	end
	pg.frame:Show()
	for k, b in pairs(self.nav) do
		local on = k == key
		UI.Show(b.sel, on); b.hl:Hide()
		UI.Color(b.txt, on and C.text or C.dim)
		b.icon:SetDesaturated(not on)
		b.icon:SetAlpha(on and 1 or 0.7)
	end
	self.title:SetText(pg.title)
	self.sub:SetText(type(pg.sub) == "function" and pg.sub() or pg.sub or "")
	if not f:IsShown() then f:Show() return end
	self:Update()
end

--- Repinta la página abierta y la barra de cambios
function W:Update()
	if not self.f or not self.f:IsShown() then return end
	local pg = self.pages[self.cur]
	if pg and pg.Update then pg:Update() end
	if pg then self.sub:SetText(type(pg.sub) == "function" and pg.sub() or pg.sub or "") end
	local ch = #P:Changes()
	local bar = self.bar
	if ch > 0 then
		bar.dot:SetVertexColor(C.warn[1], C.warn[2], C.warn[3])
		bar.txt:SetText(("%s%d cambio%s|r sin aplicar · se aplica%s al recargar la interfaz"):format(HEX.warn, ch, ch == 1 and "" or "s", ch == 1 and "" or "n"))
		bar.undo:Show(); bar.reload:SetKind("accent")
	else
		bar.dot:SetVertexColor(C.good[1], C.good[2], C.good[3])
		bar.txt:SetText("Sin cambios pendientes")
		bar.undo:Hide(); bar.reload:SetKind("normal")
	end
	-- avisos en la barra lateral
	local probs = ns.Pages.problemas and ns.Pages.problemas.Count and ns.Pages.problemas:Count() or 0
	if self.nav.problemas then self.nav.problemas.badge:SetText(probs > 0 and tostring(probs) or "") end
end

function W:Toggle(key)
	local f = self:Build()
	if f:IsShown() and (not key or key == self.cur) then f:Hide() else self:Show(key or self.cur or "lista") end
end

--- Abre la lista con un accesorio elegido
function W:Goto(name)
	local L = self.pages.lista
	self:Show("lista")
	if L and L.Select then L:Select(name, true) end
end
