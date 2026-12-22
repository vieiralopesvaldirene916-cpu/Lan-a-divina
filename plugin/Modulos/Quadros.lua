--[[
	Olho de Animador — 1. Mostrar quadros

	Clona o rig em fileiras no Workspace, uma cópia por quadro, com o número
	e o tempo numa placa em cima.
	  • Keyframe  → cópia AMARELA (placa e piso amarelos, escrito "KEY")
	  • Quadro do meio → cópia CINZA
	No máximo Config.MaxCopias (24) cópias por vez.

	ctx = { rig, esq, clip, fps }
]]

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)

local Quadros = {}

--[[
	opcoes: de (quadro inicial), ate (quadro final), passo (de quantos em quantos)
	Retorna a lista de quadros mostrados: { {quadro, tempo, keyframe} }
]]
function Quadros.mostrar(ctx, opcoes)
	opcoes = opcoes or {}
	local fps = ctx.fps or Config.FPS
	local total = Leitor.totalQuadros(ctx.clip, fps)
	local de = Util.clamp(math.floor(opcoes.de or 0), 0, total)
	local ate = Util.clamp(math.floor(opcoes.ate or total), de, total)
	local passo = math.max(1, math.floor(opcoes.passo or 1))

	local lista = {}
	for q = de, ate, passo do
		table.insert(lista, q)
	end
	local cortados = 0
	if #lista > Config.MaxCopias then
		cortados = #lista - Config.MaxCopias
		while #lista > Config.MaxCopias do
			table.remove(lista)
		end
	end

	Cena3D.apagar("Quadros")
	local pasta = Cena3D.pasta("Quadros")
	local esq = ctx.esq
	local rot = esq.base - esq.base.Position
	local resultado = {}

	-- título (à esquerda da primeira cópia)
	local porFileira = Config.CopiasPorFileira
	local centroTitulo = Esqueleto.raizEm(esq, Vector3.new(-(Config.LadoQuadros - Config.EspacoCopia * 0.84), 0.5, 0))
	Cena3D.placa(
		pasta,
		CFrame.new(centroTitulo.Position) * rot,
		3.6,
		3.2,
		string.format("%s\nQ%d a Q%d\na cada %d\n%d cópias", ctx.clip.nome, de, lista[#lista] or de, passo, #lista),
		Config.Cores.Placa,
		Config.Cores.TextoClaro,
		"Titulo"
	)

	for i, q in ipairs(lista) do
		local coluna = (i - 1) % porFileira
		local fileira = math.floor((i - 1) / porFileira)
		local desloc = Vector3.new(
			-(Config.LadoQuadros + coluna * Config.EspacoCopia), -- lado esquerdo do rig = sua direita
			fileira * Config.AlturaFileira,
			fileira * Config.EspacoFileira -- +Z = para trás do rig
		)
		local raizCF = Esqueleto.raizEm(esq, desloc)
		local t = Util.tempo(q, fps)
		local key = Leitor.ehKeyframe(ctx.clip, q, fps)
		local cor = key and Config.Cores.Keyframe or Config.Cores.Meio

		local copia = Esqueleto.copiaEstatica(esq, pasta, string.format("Q%03d", q))
		local pose = Leitor.poseEm(ctx.clip, t)
		local mundo = Esqueleto.posar(copia, esq, pose, raizCF)
		Esqueleto.colorir(copia, cor)
		copia.modelo:SetAttribute("Quadro", q)
		copia.modelo:SetAttribute("Tempo", t)
		copia.modelo:SetAttribute("Keyframe", key)

		-- placa com número e tempo em cima da cabeça
		local topo = Esqueleto.topo(mundo, esq)
		local pos = raizCF.Position
		Cena3D.placa(
			copia.modelo,
			CFrame.new(pos.X, topo + 0.9, pos.Z) * rot,
			3.2,
			1.3,
			string.format("%sQ%d\n%.3fs", key and "KEY " or "", q, t),
			cor,
			key and Config.Cores.TextoEscuro or Config.Cores.TextoClaro,
			"Rotulo"
		)
		-- piso colorido embaixo dos pés
		local pe = math.huge
		for _, cf in pairs(mundo) do
			pe = math.min(pe, cf.Position.Y)
		end
		Cena3D.ladrilho(copia.modelo, CFrame.new(pos.X, pe - 1.1, pos.Z) * rot, Config.EspacoCopia - 0.6, cor)

		table.insert(resultado, { quadro = q, tempo = t, keyframe = key })
	end

	local nomes = {}
	for _, r in ipairs(resultado) do
		table.insert(nomes, (r.keyframe and "[KEY]" or "") .. "Q" .. r.quadro)
	end
	print(string.format("[Olho de Animador] Quadros: %s", table.concat(nomes, " ")))
	if cortados > 0 then
		warn(string.format("[Olho de Animador] Limite de %d cópias: %d quadro(s) não mostrados. Aumente o passo ou diminua o intervalo.", Config.MaxCopias, cortados))
	end
	return resultado
end

function Quadros.apagar()
	Cena3D.apagar("Quadros")
end

return Quadros
