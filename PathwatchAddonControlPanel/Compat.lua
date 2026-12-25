--[[ Pathwatch Addon Control Panel - Compat.lua
     Una sola API de accesorios para todos los clientes:
       - 1.12 a 5.4.8: funciones globales, GetAddOnInfo devuelve «enabled» en el 4.º valor y no hay estado por personaje.
       - 6.0 a 9.x (y Classic 2.5.2 de Stormforge): GetAddOnEnableState(personaje, nombre) global.
       - Classic moderno y Retail: C_AddOns, con GetAddOnEnableState(nombre, personaje) (orden al revés).
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = {}
ns.A = A

local CA = C_AddOns
local function pick(n) return (CA and CA[n]) or _G[n] end

local _Num      = pick("GetNumAddOns")
local _Info     = pick("GetAddOnInfo")
local _Enable   = pick("EnableAddOn")
local _Disable  = pick("DisableAddOn")
local _Deps     = pick("GetAddOnDependencies")
local _Opt      = pick("GetAddOnOptionalDependencies")
local _Loaded   = pick("IsAddOnLoaded")
local _LoD      = pick("IsAddOnLoadOnDemand")
local _Load     = pick("LoadAddOn")
local _Meta     = pick("GetAddOnMetadata")

local _GES
if GetAddOnEnableState then
	_GES = function(name, char) return GetAddOnEnableState(char, name) end
elseif CA and CA.GetAddOnEnableState then
	_GES = function(name, char) return CA.GetAddOnEnableState(name, char) end
end

--- true si el cliente guarda los accesorios activados por personaje y deja elegir «todos los personajes».
A.PERCHAR = _GES ~= nil
--- GetAddOnInfo con el 4.º valor «enabled» (clientes anteriores a 6.0)
local OLDINFO = not A.PERCHAR

A.TOC = select(4, GetBuildInfo()) or 0
A.BUILD = GetBuildInfo() or "?"
A.RETAIL = (WOW_PROJECT_ID ~= nil and WOW_PROJECT_MAINLINE ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE)

function A.Num() return _Num() or 0 end

--- nombre, título, notas, cargable, motivo, seguridad
function A.Info(i)
	if OLDINFO then
		local name, title, notes, _, loadable, reason, security = _Info(i)
		return name, title, notes, loadable, reason, security
	end
	local name, title, notes, loadable, reason, security = _Info(i)
	return name, title, notes, loadable, reason, security
end

--- Activado para un personaje (nil = todos). Devuelve activado, parcial (solo algunos personajes).
function A.Enabled(name, char)
	if _GES then
		local ok, s = pcall(_GES, name, char)
		s = ok and tonumber(s) or 0
		return s > 0, (char == nil and s == 1)
	end
	local _, _, _, enabled = _Info(name)
	return enabled and true or false, false
end

function A.Enable(name, char)
	if A.PERCHAR then _Enable(name, char) else _Enable(name) end
end

function A.Disable(name, char)
	if A.PERCHAR then _Disable(name, char) else _Disable(name) end
end

function A.Deps(name) if _Deps then return _Deps(name) end end
function A.OptDeps(name) if _Opt then return _Opt(name) end end
function A.IsLoaded(name) return _Loaded(name) and true or false end
function A.IsLoD(name) return _LoD(name) and true or false end

function A.Load(name)
	local loaded, reason = _Load(name)
	return loaded and true or false, reason
end

function A.Meta(name, field)
	if not _Meta then return nil end
	local ok, v = pcall(_Meta, name, field)
	if ok and v and v ~= "" then return v end
end

-------------------------------------------------------------------------------
-- Memoria y CPU
-------------------------------------------------------------------------------
A.HAS_MEM = (GetAddOnMemoryUsage ~= nil and UpdateAddOnMemoryUsage ~= nil)

function A.UpdateMemory() if UpdateAddOnMemoryUsage then pcall(UpdateAddOnMemoryUsage) end end
function A.Memory(name)
	if not GetAddOnMemoryUsage then return nil end
	local ok, v = pcall(GetAddOnMemoryUsage, name)
	return ok and v or nil
end

local GetCV = (C_CVar and C_CVar.GetCVar) or GetCVar
local SetCV = (C_CVar and C_CVar.SetCVar) or SetCVar
function A.GetCVar(k) local ok, v = pcall(GetCV, k); return ok and v or nil end
function A.SetCVar(k, v) return pcall(SetCV, k, v) end

local PROF = C_AddOnProfiler
--- «nuevo» (Retail: C_AddOnProfiler, siempre medido), «viejo» (scriptProfile) o nil
function A.CPUMode()
	if PROF and PROF.GetAddOnMetric and Enum and Enum.AddOnProfilerMetric then
		local ok, on = pcall(function() return (not PROF.IsEnabled) or PROF.IsEnabled() end)
		if ok and on then return "nuevo" end
	end
	if GetAddOnCPUUsage and UpdateAddOnCPUUsage then return "viejo" end
end
function A.CPUOn()
	local m = A.CPUMode()
	if m == "nuevo" then return true end
	if m == "viejo" then return A.GetCVar("scriptProfile") == "1" end
	return false
end
function A.UpdateCPU() if A.CPUMode() == "viejo" and A.CPUOn() then pcall(UpdateAddOnCPUUsage) end end
--- ms: total acumulado (viejo) o media reciente por fotograma (nuevo)
function A.CPU(name)
	local m = A.CPUMode()
	if m == "nuevo" then
		local ok, v = pcall(PROF.GetAddOnMetric, name, Enum.AddOnProfilerMetric.RecentAverageTime)
		return ok and v or nil
	elseif m == "viejo" and A.CPUOn() then
		local ok, v = pcall(GetAddOnCPUUsage, name)
		return ok and v or nil
	end
end

-------------------------------------------------------------------------------
-- Cargar accesorios desfasados
-------------------------------------------------------------------------------
function A.VersionCheck()
	local f = (CA and CA.IsAddonVersionCheckEnabled) or IsAddonVersionCheckEnabled
	if f then local ok, v = pcall(f); if ok then return v and true or false end end
	local v = A.GetCVar("checkAddonVersion")
	if v == nil then return nil end
	return v ~= "0"
end
function A.SetVersionCheck(on)
	local f = (CA and CA.SetAddonVersionCheck) or SetAddonVersionCheck
	if f then return pcall(f, on and true or false) end
	return A.SetCVar("checkAddonVersion", on and "1" or "0")
end

-------------------------------------------------------------------------------
-- Varios
-------------------------------------------------------------------------------
function A.Player() return UnitName("player") or "?" end
function A.CharKey() return (GetRealmName() or "?") .. " - " .. A.Player() end

function A.PlayClick()
	if SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION)
	else pcall(PlaySound, "igMainMenuOption") end
end

function A.Reload() ReloadUI() end
