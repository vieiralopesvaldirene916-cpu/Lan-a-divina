--[[
	Olho de Animador — 6. Gráfico de velocidade

	Calcula a velocidade (studs por segundo) de mãos, pés, cabeça e tronco
	em cada quadro e acha o quadro de impacto.

	Como o impacto é escolhido (nesta ordem):
	  1. impacto marcado à mão (ctx.impactoManual)
	  2. marcador/keyframe com nome "Impacto", "Hit", "Acerto"...
	  3. automático: depois do pico de velocidade da mão/pé mais rápido,
	     o primeiro quadro em que a velocidade cai para 35% do pico
]]

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)

local Velocidade = {}

-- Posições de cada membro em cada quadro (q = 0..n)
function Velocidade.amostrar(ctx)
	local fps = ctx.fps or Config.FPS
	local n = Leitor.totalQuadros(ctx.clip, fps)
	local pos = {}
	local mundos = {}
	for _, m in ipairs(Config.Membros) do
		pos[m.id] = {}
	end
	for q = 0, n do
		local t = math.min(Util.tempo(q, fps), ctx.clip.duracao)
		local mundo = Esqueleto.mundo(ctx.esq, Leitor.poseEm(ctx.clip, t), ctx.esq.raizCF)
		mundos[q + 1] = mundo
		local pontos = Esqueleto.pontos(ctx.esq, mundo)
		for _, m in ipairs(Config.Membros) do
			pos[m.id][q + 1] = pontos[m.id]
		end
	end
	return { fps = fps, n = n, pos = pos, mundos = mundos }
end

local function velocidades(lista, fps)
	local v = {}
	local n = #lista
	for i = 1, n do
		local a = lista[math.max(1, i - 1)]
		local b = lista[math.min(n, i + 1)]
		local dq = math.min(n, i + 1) - math.max(1, i - 1)
		if a and b and dq > 0 then
			v[i] = (b - a).Magnitude / (dq / fps)
		else
			v[i] = 0
		end
	end
	return v
end

local function impactoPorMarcador(clip, fps)
	for _, m in ipairs(clip.marcadores) do
		local nome = string.lower(m.nome .. " " .. tostring(m.valor or ""))
		for _, chave in ipairs(Config.MarcadoresImpacto) do
			if string.find(nome, chave, 1, true) then
				return Util.quadro(m.tempo, fps), m.nome
			end
		end
	end
	return nil
end

function Velocidade.calcular(ctx, amostra)
	amostra = amostra or Velocidade.amostrar(ctx)
	local fps = amostra.fps
	local dados = {
		nome = ctx.clip.nome,
		fps = fps,
		n = amostra.n,
		membros = {},
		amostra = amostra,
	}
	local principal, picoPrincipal, quadroPico = nil, -1, 0
	for _, m in ipairs(Config.Membros) do
		local lista = amostra.pos[m.id]
		if lista and lista[1] then
			local vel = velocidades(lista, fps)
			local maior, qMaior = 0, 0
			for i, v in ipairs(vel) do
				if v > maior then
					maior, qMaior = v, i - 1
				end
			end
			local membro = { id = m.id, nome = m.nome, cor = m.cor, vel = vel, max = maior, quadroMax = qMaior, pos = lista }
			table.insert(dados.membros, membro)
			if m.id ~= "Cabeca" and m.id ~= "Tronco" and maior > picoPrincipal then
				principal, picoPrincipal, quadroPico = membro, maior, qMaior
			end
		end
	end
	dados.principal = principal
	dados.pico = quadroPico

	-- quadro de impacto
	local impacto, fonte
	if ctx.impactoManual then
		impacto, fonte = Util.clamp(ctx.impactoManual, 0, amostra.n), "marcado à mão"
	else
		local qm, nomeM = impactoPorMarcador(ctx.clip, fps)
		if qm then
			impacto, fonte = qm, "marcador \"" .. nomeM .. "\""
		elseif principal and picoPrincipal >= Config.Limites.MovendoMinimo then
			-- se a velocidade fica no máximo por vários quadros (golpe linear),
			-- começa a procurar no fim desse "platô"
			local fimPico = quadroPico
			while fimPico < amostra.n and principal.vel[fimPico + 2] >= picoPrincipal * 0.9 do
				fimPico = fimPico + 1
			end
			impacto = fimPico
			local limite = picoPrincipal * Config.Limites.FimImpacto
			local janela = math.floor(Config.Limites.JanelaImpacto * fps)
			for q = fimPico + 1, math.min(amostra.n, fimPico + janela) do
				if principal.vel[q + 1] < limite then
					impacto = q
					break
				end
			end
			fonte = "automático (velocidade da " .. string.lower(principal.nome) .. ")"
		else
			impacto, fonte = nil, "sem movimento forte"
		end
	end
	dados.impacto = impacto
	dados.fonteImpacto = fonte
	return dados
end

-- Membro pelo id
function Velocidade.membro(dados, id)
	for _, m in ipairs(dados.membros) do
		if m.id == id then
			return m
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Gráfico 3D (placa atrás e acima do boneco de prévia)
---------------------------------------------------------------------------
function Velocidade.grafico3D(ctx, dados)
	dados = dados or Velocidade.calcular(ctx)
	Cena3D.apagar("Grafico")
	local pasta = Cena3D.pasta("Grafico")
	local esq = ctx.esq
	local rot = esq.base - esq.base.Position
	local W, H = 16, 7
	local centro = Esqueleto.raizEm(esq, Vector3.new(Config.LadoPrevia + 3.5, 8, 6)).Position
	local placa = Cena3D.peca(pasta, {
		Name = "GraficoVelocidade",
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(18, 18, 22),
		Size = Vector3.new(W, H, 0.05),
		CFrame = CFrame.new(centro) * rot,
	})
	Cena3D.superficies(placa, function(sg)
		Cena3D.desenharGrafico(sg, dados, W * 40, H * 40, 14)
	end)
	print(Velocidade.texto(dados))
	return placa, dados
end

function Velocidade.texto(dados)
	local linhas = { string.format("[Olho de Animador] Velocidade — %s (impacto: %s, %s)", dados.nome, dados.impacto and ("Q" .. dados.impacto) or "-", dados.fonteImpacto or "") }
	for _, m in ipairs(dados.membros) do
		local noImpacto = dados.impacto and m.vel[dados.impacto + 1] or 0
		table.insert(linhas, string.format("  %s máx %6.1f studs/s no Q%-4d | no impacto %6.1f", Util.pad(m.nome, 13), m.max, m.quadroMax, noImpacto))
	end
	return table.concat(linhas, "\n")
end

return Velocidade
