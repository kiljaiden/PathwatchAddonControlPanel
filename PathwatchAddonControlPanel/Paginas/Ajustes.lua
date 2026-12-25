--[[ Pathwatch Addon Control Panel - Paginas/Ajustes.lua
     Opciones, letra y escala, y créditos.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, UI, A, W = ns.P, ns.UI, ns.A, ns.W
local C, HEX = UI.C, UI.HEX

local O = {
	title = "Ajustes",
	icon = "Interface\\Icons\\INV_Misc_Wrench_01",
	sub = "Cómo se comporta y cómo se ve el panel",
}
W:Page("ajustes", O)

function O:Build(f)
	local col = CreateFrame("Frame", nil, f); col:SetPoint("TOPLEFT", 20, -14); col:SetSize(420, 400)
	local y = 0
	local function head(text)
		local t = UI.Text(col, 10, C.accent); t:SetPoint("TOPLEFT", 0, y); t:SetText(text:upper())
		y = y - 20
	end
	self.toggles = {}
	local function tog(label, desc, key, after)
		local t = UI.Toggle(col, label, desc, function() return P.db[key] end, function(v) P.db[key] = v; if after then after(v) end; P:Changed() end, 420)
		t:SetPoint("TOPLEFT", 0, y)
		y = y - (desc and 42 or 26)
		self.toggles[#self.toggles + 1] = t
	end
	head("Al activar y desactivar")
	tog("Activar también sus dependencias", "Al marcar un accesorio se activan las bibliotecas y piezas que necesita. Mayús + clic lo salta.", "recursivo")
	tog("Avisar si otros lo necesitan", "Antes de desactivar algo que otros accesorios activados necesitan, pregunta qué hacer.", "avisarDependientes")
	y = y - 6
	head("Lista")
	tog("Títulos sin colores", "Muestra los nombres en un solo color, más fáciles de leer.", "sinColores")
	tog("Ordenar por carpeta", "Usa el nombre de la carpeta en vez del título del accesorio.", nil)
	-- este no es un booleano: se cambia aparte
	local last = self.toggles[#self.toggles]
	last:SetScript("OnClick", nil); last.check:SetScript("OnClick", nil)
	local function flip() P.db.orden = (P.db.orden == "carpeta") and "titulo" or "carpeta"; last.check:SetState(P.db.orden == "carpeta"); P:Changed() end
	last:SetScript("OnClick", flip); last.check:SetScript("OnClick", flip)
	last.Refresh = function(s) s.check:SetState(P.db.orden == "carpeta") end
	last:Refresh()
	y = y - 6
	head("Acceso")
	tog("Botón en el menú del juego", "El botón «Accesorios» del menú (Esc) abre este panel. Mayús + clic abre la lista de Blizzard si el cliente la tiene. Se aplica al recargar.", "menuJuego")
	tog("Usar también /acp", "Si Addon Control Panel no está cargado, /acp abre este panel. Se aplica al recargar.", "sustituirAcp")

	-- columna derecha: letra y créditos
	local right = CreateFrame("Frame", nil, f); right:SetPoint("TOPLEFT", col, "TOPRIGHT", 40, 0); right:SetPoint("BOTTOMRIGHT", -20, 14)
	local h = UI.Text(right, 10, C.accent); h:SetPoint("TOPLEFT", 0, 0); h:SetText("LETRA Y ESCALA")
	local used = ns.Letra:Controls(right, 0, -20, { texto = C.text, tenue = C.dim, acento = C.accent, fondo = C.card }, true, 220)
	local cr = UI.Text(right, 10, C.accent); cr:SetPoint("TOPLEFT", 0, -20 - used - 16); cr:SetText("CRÉDITOS")
	local logo = right:CreateTexture(nil, "ARTWORK"); logo:SetTexture(UI.MEDIA .. "Logo"); logo:SetSize(48, 48); logo:SetPoint("TOPLEFT", cr, "BOTTOMLEFT", 0, -10)
	local ct = UI.Text(right, 10, C.dim); ct:SetPoint("TOPLEFT", logo, "TOPRIGHT", 10, 0); ct:SetPoint("RIGHT", 0, 0)
	ct:SetText(("%sPathwatch Addon Control Panel %s|r\nCreado por Don Arequipa - Líder de la Comunidad Wargames.\n\nIdea original: Addon Control Panel de Sylvanaar (licencia MIT), basado en rMCP de Rophy y MCP de Saien. Código y diseño nuevos.\n\n/pacp · /pacp ayuda"):format(HEX.text, P.VERSION))
end

function O:Update()
	if not self.toggles then return end
	for _, t in ipairs(self.toggles) do t:Refresh() end
end
