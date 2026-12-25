--[[ Pathwatch Addon Control Panel - Paginas/Rendimiento.lua
     Memoria (y CPU donde el cliente lo mide) de cada accesorio cargado, con barras y recolector de basura.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local P, UI, A, W = ns.P, ns.UI, ns.A, ns.W
local C, HEX = UI.C, UI.HEX

local R = {
	title = "Rendimiento",
	icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
	sub = "Cuánta memoria y CPU usa cada accesorio cargado",
	orden = "mem",
}
W:Page("rendimiento", R)

local function Fmt(kb) return ns.Pages.lista.FormatMem(kb) end
local function FmtCPU(ms)
	if not ms then return "" end
	if A.CPUMode() == "nuevo" then return ("%.2f ms"):format(ms) end
	if ms >= 1000 then return ("%.1f s"):format(ms / 1000) end
	return ("%d ms"):format(ms)
end

function R:Collect()
	A.UpdateMemory(); A.UpdateCPU()
	local rows, total, totalCPU = {}, 0, 0
	for _, e in ipairs(P.addons) do
		if A.IsLoaded(e.name) then
			local m = A.Memory(e.name) or 0
			local c = A.CPU(e.name)
			P.mem[e.name] = m
			total = total + m
			totalCPU = totalCPU + (c or 0)
			rows[#rows + 1] = { e = e, mem = m, cpu = c }
		end
	end
	local key = self.orden
	table.sort(rows, function(a, b)
		if key == "cpu" then return (a.cpu or 0) > (b.cpu or 0) end
		if key == "nombre" then return a.e.clean:lower() < b.e.clean:lower() end
		return a.mem > b.mem
	end)
	self.total, self.totalCPU = total, totalCPU
	self.max = 0
	for _, r in ipairs(rows) do self.max = math.max(self.max, key == "cpu" and (r.cpu or 0) or r.mem) end
	return rows
end

local function MakeRow(r)
	r.bg = UI.Tex(r, "BACKGROUND", C.cardHi); r.bg:SetAllPoints(); r.bg:Hide()
	r.rank = UI.Text(r, 10, C.faint, nil, UI.NUM); r.rank:SetPoint("LEFT", 6, 0); r.rank:SetWidth(24); r.rank:SetJustifyH("RIGHT")
	r.name = UI.Text(r, 12); r.name:SetPoint("LEFT", 38, 0); r.name:SetWidth(220)
	r.track = UI.Tex(r, "ARTWORK", C.input); r.track:SetPoint("LEFT", 266, 0); r.track:SetPoint("RIGHT", -190, 0); r.track:SetHeight(8)
	r.fill = UI.Tex(r, "OVERLAY", C.accentDim); if ns.Letra and ns.Letra.Barra then ns.Letra:Barra(r.fill) end; r.fill:SetPoint("LEFT", r.track, "LEFT"); r.fill:SetHeight(8)
	r.mem = UI.Text(r, 11, C.text, nil, UI.NUM); r.mem:SetPoint("RIGHT", -100, 0); r.mem:SetWidth(80); r.mem:SetJustifyH("RIGHT")
	r.cpu = UI.Text(r, 11, C.dim, nil, UI.NUM); r.cpu:SetPoint("RIGHT", -10, 0); r.cpu:SetWidth(80); r.cpu:SetJustifyH("RIGHT")
	r:SetScript("OnEnter", function(self) self.bg:Show() end)
	r:SetScript("OnLeave", function(self) self.bg:Hide() end)
	r:SetScript("OnClick", function(self) if self.item then W:Goto(self.item.e.name) end end)
end

local function UpdateRow(r, it, idx)
	r.rank:SetText(idx)
	r.name:SetText(it.e.clean)
	r.mem:SetText(Fmt(it.mem))
	r.cpu:SetText(FmtCPU(it.cpu))
	local v = (R.orden == "cpu") and (it.cpu or 0) or it.mem
	local w = r.track:GetWidth() or 0
	local frac = (R.max and R.max > 0) and (v / R.max) or 0
	r.fill:SetWidth(math.max(1, w * frac))
	local c = frac > 0.66 and C.warn or (frac > 0.33 and C.accent or C.accentDim)
	r.fill:SetVertexColor(c[1], c[2], c[3], 0.85)
end

function R:Build(f)
	local refresh = UI.Button(f, "Actualizar", nil, 26, "accent"); refresh:SetPoint("TOPLEFT", 16, -12)
	refresh:SetScript("OnClick", function() R:Update() end)
	local gc = UI.Button(f, "Liberar memoria", nil, 26); gc:SetPoint("LEFT", refresh, "RIGHT", 8, 0)
	gc.tip = { "Liberar memoria", "Pide a Lua que recoja la basura ahora. Puede dar un pequeño tirón." }
	gc:SetScript("OnClick", function()
		local before = collectgarbage("count")
		collectgarbage("collect")
		local freed = before - collectgarbage("count")
		P.Print(("Memoria liberada: %s."):format(Fmt(math.max(0, freed))))
		R:Update()
	end)
	self.autoT = UI.Toggle(f, "Actualizar cada 5 s", nil, function() return P.db.autoMemoria end, function(v) P.db.autoMemoria = v end, 160)
	self.autoT:SetPoint("LEFT", gc, "RIGHT", 14, -2)

	local mode = A.CPUMode()
	if mode == "viejo" then
		local cpu = UI.Button(f, "", nil, 26, "ghost"); cpu:SetPoint("TOPRIGHT", -16, -12)
		local function lbl() cpu:SetLabel(A.CPUOn() and "Dejar de medir CPU" or "Medir CPU") end
		cpu.tip = { "Medir CPU", "Activa el perfilado de scripts del juego (scriptProfile). Hace falta recargar y el juego va algo más lento mientras está activo: desactívalo al terminar." }
		cpu:SetScript("OnClick", function()
			local on = not A.CPUOn()
			A.SetCVar("scriptProfile", on and "1" or "0")
			UI.Dialog("Medir CPU", "El cambio se aplica al recargar la interfaz.", { { "Recargar ahora", function() A.Reload() end, "accent" }, { "Más tarde" } })
			lbl()
		end)
		lbl()
	end

	-- cabecera de columnas
	local hdr = CreateFrame("Frame", nil, f); hdr:SetPoint("TOPLEFT", 16, -50); hdr:SetPoint("RIGHT", -16, 0); hdr:SetHeight(20)
	local function col(text, key, point, x, w, just)
		local b = UI.Link(hdr, text, 10, C.dim)
		b:ClearAllPoints(); b:SetPoint(point, x, 0)
		b:SetScript("OnClick", function() R.orden = key; R:Update() end)
		return b
	end
	self.cols = {
		nombre = col("ACCESORIO", "nombre", "LEFT", 34),
		mem = col("MEMORIA", "mem", "RIGHT", -108),
		cpu = col("CPU", "cpu", "RIGHT", -18),
	}
	local list = UI.List(f, 24, MakeRow, UpdateRow)
	list:SetPoint("TOPLEFT", 16, -72); list:SetPoint("BOTTOMRIGHT", -16, 40)
	self.list = list
	self.foot = UI.Text(f, 11, C.dim); self.foot:SetPoint("BOTTOMLEFT", 20, 14); self.foot:SetPoint("RIGHT", -16, 0)
	if not A.HAS_MEM then self.foot:SetText("Este cliente no deja medir la memoria de los accesorios.") end

	local acc = 0
	f:SetScript("OnUpdate", function(_, el)
		if not P.db.autoMemoria then return end
		acc = acc + el
		if acc >= 5 then acc = 0; R:Update() end
	end)
end

function R:Update()
	if not self.list or not A.HAS_MEM then return end
	local rows = self:Collect()
	self.list:SetItems(rows, true)
	for k, b in pairs(self.cols) do UI.Color(b.txt, self.orden == k and C.accent or C.dim); b.color = self.orden == k and C.accent or C.dim end
	local lua = collectgarbage("count")
	local txt = ("%d accesorios cargados · %s en accesorios · %s en total de Lua"):format(#rows, HEX.text .. Fmt(self.total) .. "|r", HEX.text .. Fmt(lua) .. "|r")
	local mode = A.CPUMode()
	if mode == "nuevo" then txt = txt .. " · CPU: media reciente por fotograma"
	elseif mode == "viejo" then txt = txt .. (A.CPUOn() and (" · CPU total: " .. FmtCPU(self.totalCPU)) or " · CPU sin medir") end
	self.foot:SetText(txt)
end
