--[[
	Olho de Animador — 4. Rastro

	Desenha em 3D o caminho das mãos, pés e cabeça, com um ponto por quadro,
	no boneco de prévia (o boneco do player).
	  Pontos LONGE um do outro = membro RÁPIDO
	  Pontos PERTO um do outro = membro LENTO
	Pontos de keyframe são maiores. O quadro de impacto ganha um ponto vermelho.
]]

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)
local Velocidade = require(script.Parent.Velocidade)

local Rastro = {}

local MEMBROS_RASTRO = { MaoDireita = true, MaoEsquerda = true, PeDireito = true, PeEsquerdo = true, Cabeca = true }

function Rastro.mostrar(ctx, dados)
	dados = dados or Velocidade.calcular(ctx)
	Cena3D.apagar("Rastro")
	local pasta = Cena3D.pasta("Rastro")
	local esq = ctx.esq
	local fps = dados.fps
	local raizPrevia = Esqueleto.raizEm(esq, Vector3.new(Config.LadoPrevia, 0, 0))
	local mover = raizPrevia * esq.raizCF:Inverse()
	local n = dados.n
	local passo = math.max(1, math.ceil((n + 1) / Config.MaxPontosRastro))
	local linhas = { string.format("[Olho de Animador] Rastro — %s (1 ponto a cada %d quadro(s))", ctx.clip.nome, passo) }

	for _, m in ipairs(dados.membros) do
		if MEMBROS_RASTRO[m.id] then
			local anterior
			local comprimento, maiorPasso, qMaior = 0, 0, 0
			for q = 0, n, passo do
				local p = m.pos[q + 1]
				if p then
					local w = mover * p
					local key = Leitor.ehKeyframe(ctx.clip, q, fps)
					local ponto = Cena3D.bola(pasta, w, key and 0.2 or 0.11, m.cor)
					ponto.Name = m.id .. "_Q" .. q
					if anterior then
						Cena3D.linha(pasta, anterior, w, 0.05, m.cor)
						local d = (w - anterior).Magnitude
						comprimento = comprimento + d
						if d > maiorPasso then
							maiorPasso, qMaior = d, q
						end
					end
					anterior = w
				end
			end
			table.insert(linhas, string.format("  %s caminho %5.2f studs | maior distância entre pontos %.2f no Q%d (mais rápido)", Util.pad(m.nome, 13), comprimento, maiorPasso, qMaior))
		end
	end

	if dados.impacto and dados.principal then
		local p = dados.principal.pos[dados.impacto + 1]
		if p then
			local w = mover * p
			Cena3D.bola(pasta, w, 0.32, Config.Cores.Impacto).Name = "Impacto_Q" .. dados.impacto
			local rot = esq.base - esq.base.Position
			Cena3D.placa(pasta, CFrame.new(w + Vector3.new(0, 1.1, 0)) * rot, 2.6, 0.7, "IMPACTO Q" .. dados.impacto, Config.Cores.Impacto, Config.Cores.TextoClaro, "PlacaImpacto")
		end
	end

	-- legenda
	local rot = esq.base - esq.base.Position
	local textoLegenda = "RASTRO: longe = rápido, perto = lento\n"
	local nomes = {}
	for _, m in ipairs(dados.membros) do
		if MEMBROS_RASTRO[m.id] then
			table.insert(nomes, m.nome)
		end
	end
	textoLegenda = textoLegenda .. table.concat(nomes, " • ")
	Cena3D.placa(pasta, CFrame.new((raizPrevia * CFrame.new(0, -3.4, -2.5)).Position) * rot, 6, 1, textoLegenda, Config.Cores.Placa, Config.Cores.TextoClaro, "Legenda")

	print(table.concat(linhas, "\n"))
	return dados
end

function Rastro.apagar()
	Cena3D.apagar("Rastro")
end

Rastro.Util = Util
return Rastro
