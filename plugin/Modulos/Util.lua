--[[
	Olho de Animador — Utilidades matemáticas
]]

local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)

local Util = {}

function Util.clamp(x, a, b)
	if x < a then
		return a
	elseif x > b then
		return b
	end
	return x
end

function Util.round(x, casas)
	local m = 10 ^ (casas or 0)
	return math.floor(x * m + 0.5) / m
end

function Util.quadro(t, fps)
	return Util.round(t * (fps or Config.FPS))
end

function Util.tempo(q, fps)
	return q / (fps or Config.FPS)
end

-- Completa com espaços até n letras (conta acentos como 1 letra)
function Util.pad(s, n)
	s = tostring(s)
	local len = utf8.len(s) or #s
	if len >= n then
		return s
	end
	return s .. string.rep(" ", n - len)
end

function Util.fmt(x, casas)
	return string.format("%." .. (casas or 2) .. "f", x)
end

---------------------------------------------------------------------------
-- Bezier cúbica (estilo CapCut / CSS): pontos (0,0), (x1,y1), (x2,y2), (1,1)
---------------------------------------------------------------------------
local function bez(a, b, t)
	-- curva 1D com pontos 0, a, b, 1
	local u = 1 - t
	return 3 * u * u * t * a + 3 * u * t * t * b + t * t * t
end

local function bezDeriv(a, b, t)
	local u = 1 - t
	return 3 * u * u * a + 6 * u * t * (b - a) + 3 * t * t * (1 - b)
end

-- Dado x (0..1, o tempo), devolve y (o progresso, pode passar de 1)
function Util.bezier(x1, y1, x2, y2, x)
	if x <= 0 then
		return 0
	elseif x >= 1 then
		return 1
	end
	x1 = Util.clamp(x1, 0, 1)
	x2 = Util.clamp(x2, 0, 1)
	-- Newton, com bisseção de reserva
	local t = x
	for _ = 1, 8 do
		local err = bez(x1, x2, t) - x
		if math.abs(err) < 1e-6 then
			break
		end
		local d = bezDeriv(x1, x2, t)
		if math.abs(d) < 1e-6 then
			break
		end
		t = t - err / d
	end
	if t < 0 or t > 1 or math.abs(bez(x1, x2, t) - x) > 1e-4 then
		local lo, hi = 0, 1
		t = x
		for _ = 1, 40 do
			local v = bez(x1, x2, t)
			if v < x then
				lo = t
			else
				hi = t
			end
			t = (lo + hi) / 2
		end
	end
	return bez(y1, y2, t)
end

---------------------------------------------------------------------------
-- Interpolação de CFrame que aceita passar do ponto (alpha > 1 ou < 0)
---------------------------------------------------------------------------
function Util.lerpCF(a, b, e)
	if e >= 0 and e <= 1 then
		return a:Lerp(b, e)
	end
	local pos = a.Position + (b.Position - a.Position) * e
	local rel = a.Rotation:Inverse() * b.Rotation
	local axis, angle = rel:ToAxisAngle()
	local rot = a.Rotation
	if angle == angle and axis.Magnitude > 1e-6 then
		rot = a.Rotation * CFrame.fromAxisAngle(axis, angle * e)
	end
	return CFrame.new(pos) * rot
end

---------------------------------------------------------------------------
-- Suavização dos Poses de KeyframeSequence
---------------------------------------------------------------------------
local estilos = {
	Linear = Enum.EasingStyle.Linear,
	Cubic = Enum.EasingStyle.Cubic,
	CubicV2 = Enum.EasingStyle.Cubic,
	Elastic = Enum.EasingStyle.Elastic,
	Bounce = Enum.EasingStyle.Bounce,
}

local inverter = {
	[Enum.EasingDirection.In] = Enum.EasingDirection.Out,
	[Enum.EasingDirection.Out] = Enum.EasingDirection.In,
	[Enum.EasingDirection.InOut] = Enum.EasingDirection.InOut,
}

function Util.suavizar(alpha, poseEstilo, poseDirecao)
	local nomeEstilo = poseEstilo and poseEstilo.Name or "Linear"
	if nomeEstilo == "Constant" then
		return 0
	end
	local estilo = estilos[nomeEstilo] or Enum.EasingStyle.Linear
	if estilo == Enum.EasingStyle.Linear then
		return alpha
	end
	local direcao = Enum.EasingDirection[poseDirecao and poseDirecao.Name or "In"] or Enum.EasingDirection.In
	if Config.InverterDirecaoLegada and nomeEstilo ~= "CubicV2" then
		direcao = inverter[direcao]
	end
	local ok, valor = pcall(function()
		return TweenService:GetValue(alpha, estilo, direcao)
	end)
	if ok and type(valor) == "number" then
		return valor
	end
	return alpha
end

---------------------------------------------------------------------------
-- Estatística
---------------------------------------------------------------------------
function Util.media(lista, de, ate)
	de = de or 1
	ate = ate or #lista
	local s, n = 0, 0
	for i = de, ate do
		s = s + lista[i]
		n = n + 1
	end
	if n == 0 then
		return 0
	end
	return s / n
end

function Util.desvio(lista, de, ate)
	local m = Util.media(lista, de, ate)
	de = de or 1
	ate = ate or #lista
	local s, n = 0, 0
	for i = de, ate do
		s = s + (lista[i] - m) ^ 2
		n = n + 1
	end
	if n == 0 then
		return 0
	end
	return math.sqrt(s / n)
end

-- Junta quadros em intervalos: {1,2,3,7,8} -> "Q1–Q3, Q7–Q8"
function Util.intervalos(lista)
	if #lista == 0 then
		return "nenhum"
	end
	table.sort(lista)
	local partes = {}
	local ini, ant = lista[1], lista[1]
	for i = 2, #lista + 1 do
		local v = lista[i]
		if v ~= ant + 1 then
			if ini == ant then
				table.insert(partes, "Q" .. ini)
			else
				table.insert(partes, "Q" .. ini .. "–Q" .. ant)
			end
			ini = v
		end
		ant = v
	end
	return table.concat(partes, ", ")
end

return Util
