--[[ Pathwatch Addon Control Panel - Menu.lua
     Acceso: botón «Accesorios» del menú del juego (según el cliente), órdenes /pacp y /acp, y lanzador LDB.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local P, UI, A, W = ns.P, ns.UI, ns.A, ns.W
local M = {}
ns.M = M
ns.Menu = M

local LABEL = ADDONS or "Accesorios"

local function Open()
	A.PlayClick()
	if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
	W:Show(W.cur or "lista")
end

local function OpenBlizzard()
	if AddonList then
		if GameMenuFrame and GameMenuFrame:IsShown() then HideUIPanel(GameMenuFrame) end
		ShowUIPanel(AddonList)
		return true
	end
end

local function Click()
	if IsShiftKeyDown() and OpenBlizzard() then return end
	Open()
end

--- Recoloca el alto del menú según el botón visible más bajo
local function FitMenu()
	local top, low = GameMenuFrame:GetTop(), nil
	if not top then return end
	for _, c in ipairs({ GameMenuFrame:GetChildren() }) do
		if c:IsShown() and c:GetObjectType() == "Button" and c:GetBottom() then
			low = low and math.min(low, c:GetBottom()) or c:GetBottom()
		end
	end
	if low then GameMenuFrame:SetHeight(top - low + 16) end
end

function M:GameMenu()
	if not P.db.menuJuego or not GameMenuFrame then return end
	if GameMenuFrame.InitButtons then
		-- Retail, Classic Era, Anniversary y MoP Classic: los botones se rehacen (InitButtons) cada vez que se abre
		-- el menú y AddButton les pone el clic de nuevo, así que se cambia después de cada InitButtons.
		-- (Retail tiene además un GameMenuButtonAddons oculto, el de WoW Labs: no sirve.)
		hooksecurefunc(GameMenuFrame, "InitButtons", function(self)
			for _, b in ipairs(self.buttons or {}) do
				if b.GetText and b:GetText() == LABEL then b:SetScript("OnClick", Click) end
			end
		end)
	elseif GameMenuButtonAddons then
		-- 6.x a 8.x y Classic 2.5.2, 3.4.5 y 4.4.2: ya hay botón «Accesorios»; se le cambia el clic
		GameMenuButtonAddons:SetScript("OnClick", Click)
	elseif GameMenuButtonMacros then
		-- 1.12 a 3.3.5: se añade un botón debajo de «Macros»
		local b = CreateFrame("Button", "PathwatchACPGameMenuButton", GameMenuFrame, "GameMenuButtonTemplate")
		b:SetText(LABEL)
		local anchored = {}
		for _, c in ipairs({ GameMenuFrame:GetChildren() }) do
			if c ~= b and c.GetNumPoints and c:GetNumPoints() > 0 then
				local p, rel, rp, x, y = c:GetPoint(1)
				if rel == GameMenuButtonMacros then anchored[#anchored + 1] = { c, p, rp, x, y } end
			end
		end
		b:SetPoint("TOP", GameMenuButtonMacros, "BOTTOM", 0, -1)
		for _, a in ipairs(anchored) do a[1]:ClearAllPoints(); a[1]:SetPoint(a[2], b, a[3], a[4], a[5]) end
		b:SetScript("OnClick", Click)
		GameMenuFrame:HookScript("OnShow", function() P.After(0, FitMenu) end)  -- después de ElvUI y compañía
	end
end

-------------------------------------------------------------------------------
-- Órdenes
-------------------------------------------------------------------------------
local HELP = {
	"/pacp - abre o cierra el panel",
	"/pacp conjuntos | rendimiento | problemas | ajustes - abre esa página",
	"/pacp usar <conjunto> - deja activo solo ese conjunto",
	"/pacp añadir <conjunto> | quitar <conjunto>",
	"/pacp guardar <conjunto> - guarda lo activado ahora",
	"/pacp desactivar - desactiva todo menos los protegidos",
	"/pacp deshacer - vuelve a como estaba al entrar",
	"/pacp culpable - empieza o sigue la búsqueda del accesorio culpable",
	"/pacp recargar - recarga la interfaz",
}

local PAGES = { lista = "lista", accesorios = "lista", conjuntos = "conjuntos", rendimiento = "rendimiento", memoria = "rendimiento", problemas = "problemas", ajustes = "ajustes", opciones = "ajustes" }

local function Slash(msg)
	msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local cmd, rest = msg:match("^(%S+)%s*(.-)$")
	cmd = (cmd or ""):lower()
	if cmd == "" then W:Toggle(); return end
	if PAGES[cmd] then W:Show(PAGES[cmd]); return end
	if cmd == "ayuda" or cmd == "help" or cmd == "?" then
		for _, l in ipairs(HELP) do P.Print(l) end
		return
	end
	local function set()
		local s = P:FindSet(rest or "")
		if not s then P.Print(("No hay ningún conjunto «%s»."):format(rest or "")) end
		return s
	end
	if cmd == "usar" or cmd == "solo" then local s = set(); if s then P:ApplyList(s.list, "solo", "Antes de usar «" .. s.name .. "»"); P.Print(("Conjunto «%s» listo: recarga para aplicarlo."):format(s.name)) end
	elseif cmd == "añadir" or cmd == "anadir" or cmd == "add" then local s = set(); if s then P:ApplyList(s.list, "anadir"); P.Print("Hecho: recarga para aplicarlo.") end
	elseif cmd == "quitar" then local s = set(); if s then P:ApplyList(s.list, "quitar"); P.Print("Hecho: recarga para aplicarlo.") end
	elseif cmd == "guardar" then
		if rest == "" then P.Print("Falta el nombre del conjunto."); return end
		P:SaveSet(rest); P.Print(("Conjunto «%s» guardado."):format(rest))
	elseif cmd == "desactivar" then P:SetAll(false); P.Print("Todo desactivado menos los protegidos: recarga para aplicarlo.")
	elseif cmd == "deshacer" then P:Undo(); P.Print("Cambios deshechos.")
	elseif cmd == "culpable" then if P.db.bisect then P:BisectAsk() else W:Show("problemas") end
	elseif cmd == "recargar" or cmd == "rl" then A.Reload()
	else P.Print("Orden desconocida. /pacp ayuda") end
end

function M:Init()
	SLASH_PATHWATCHACP1 = "/pacp"
	SLASH_PATHWATCHACP2 = "/pathwatchacp"
	SlashCmdList.PATHWATCHACP = Slash
	if P.db.sustituirAcp and not SlashCmdList.ACP then
		SLASH_PATHWATCHACPALT1 = "/acp"
		SlashCmdList.PATHWATCHACPALT = Slash
	end
	local ok, err = pcall(self.GameMenu, self)
	if not ok then P.Print("No se pudo poner el botón en el menú del juego: " .. tostring(err)) end
	-- lanzador para barras de datos (Titan, ElvUI, ChocolateBar...)
	local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
	if LDB then
		LDB:NewDataObject("Pathwatch ACP", {
			type = "launcher", label = "Accesorios", icon = UI.MEDIA .. "Emblema",
			OnClick = function(_, btn) if btn == "RightButton" then W:Show("rendimiento") else W:Toggle() end end,
			OnTooltipShow = function(tt)
				tt:AddLine("Pathwatch Addon Control Panel")
				local ch = #P:Changes()
				if ch > 0 then tt:AddLine(ch .. " cambio(s) sin aplicar", 1, 0.74, 0.26) end
				tt:AddLine("Clic: abrir · Clic derecho: rendimiento", 0.55, 0.6, 0.66)
			end,
		})
	end
end

-- compartimento de accesorios de Retail (botón del minimapa de Blizzard)
function PathwatchACP_OnAddonCompartmentClick() W:Toggle() end
