--[[
	Olho de Animador — 7. Comparar

	Mostra duas animações lado a lado, alinhadas pelo quadro de impacto:
	  A = animação atual (no boneco do player, à sua esquerda olhando o rig de frente)
	  B = outra animação (ainda mais à esquerda)
	O player comanda as duas. Imprime uma tabela comparando as fases.
]]

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)
local Player = require(script.Parent.Player)
local Velocidade = require(script.Parent.Velocidade)
local Relatorio = require(script.Parent.Relatorio)

local Comparar = {}

local estado = { copia = nil, placa = nil, desligar = nil, ctxB = nil, delta = 0 }

local function atualizar(tA)
	local ctxB = estado.ctxB
	if not ctxB or not estado.copia then
		return
	end
	local tB = Util.clamp(tA + estado.delta, 0, ctxB.clip.duracao)
	local raizCF = Esqueleto.raizEm(ctxB.esq, Vector3.new(Config.LadoComparar, 0, 0))
	local mundo = Esqueleto.posar(estado.copia, ctxB.esq, Leitor.poseEm(ctxB.clip, tB), raizCF)
	if estado.placa then
		local rot = ctxB.esq.base - ctxB.esq.base.Position
		local topo = Esqueleto.topo(mundo, ctxB.esq)
		estado.placa.CFrame = CFrame.new(raizCF.Position.X, topo + 1.2, raizCF.Position.Z) * rot
		Cena3D.mudarTexto(estado.placa, string.format("B: %s\nQ%d  %.3fs", ctxB.clip.nome, Util.quadro(tB, ctxB.fps), tB))
	end
end

--[[
	ctxA: contexto atual; animB: KeyframeSequence/CurveAnimation (usa o mesmo rig)
]]
function Comparar.iniciar(ctxA, animB)
	Comparar.parar()
	local clipB = Leitor.carregar(animB)
	local ctxB = { rig = ctxA.rig, esq = ctxA.esq, clip = clipB, fps = ctxA.fps }
	local dadosA = Velocidade.calcular(ctxA)
	local dadosB = Velocidade.calcular(ctxB)
	local impA = dadosA.impacto or 0
	local impB = dadosB.impacto or 0
	local fps = ctxA.fps or Config.FPS
	estado.delta = (impB - impA) / fps
	estado.ctxB = ctxB

	if not Player.ativo() or Player.contexto() ~= ctxA then
		Player.iniciar(ctxA)
	end
	local pasta = Cena3D.pasta("Comparar")
	estado.copia = Esqueleto.copiaEstatica(ctxA.esq, pasta, "Comparar_B_" .. clipB.nome)
	Esqueleto.colorir(estado.copia, Color3.fromRGB(120, 200, 255))
	estado.placa = Cena3D.placa(pasta, CFrame.new(), 5, 1.4, "", Color3.fromRGB(20, 60, 90), Config.Cores.TextoClaro, "PlacaB")
	estado.desligar = Player.aoMudar(atualizar)
	-- vai para o impacto: as duas poses de impacto aparecem juntas
	Player.irPara(impA)
	atualizar(Player.tempo())

	-- tabela no Output
	local rA = Relatorio.analisar(ctxA, dadosA)
	local rB = Relatorio.analisar(ctxB, dadosB)
	local function linhaTabela(rotulo, a, b)
		return Util.pad(rotulo, 22) .. " " .. Util.pad(a, 12) .. " " .. b
	end
	local function fase(r, campo)
		return r.fases and string.format("%.3fs", r.fases[campo]) or "-"
	end
	local linhas = {
		"========== OLHO DE ANIMADOR — COMPARAÇÃO ==========",
		string.format("A: %s   |   B: %s", rA.nome, rB.nome),
		string.format("Alinhadas pelo impacto: A Q%d  ↔  B Q%d", impA, impB),
		Util.pad("", 22) .. " " .. Util.pad("A", 12) .. " B",
		linhaTabela("Duração", string.format("%.3fs", rA.duracao), string.format("%.3fs", rB.duracao)),
		linhaTabela("Preparação", fase(rA, "preparacao"), fase(rB, "preparacao")),
		linhaTabela("Golpe", fase(rA, "golpe"), fase(rB, "golpe")),
		linhaTabela("Volta", fase(rA, "volta"), fase(rB, "volta")),
		linhaTabela("Pausa no impacto", rA.fases and (rA.fases.pausaImpacto .. " q") or "-", rB.fases and (rB.fases.pausaImpacto .. " q") or "-"),
		"Velocidade máxima (studs/s):",
	}
	for _, m in ipairs(dadosA.membros) do
		local mb = Velocidade.membro(dadosB, m.id)
		table.insert(linhas, linhaTabela("  " .. m.nome, string.format("%.1f", m.max), mb and string.format("%.1f", mb.max) or "-"))
	end
	table.insert(linhas, string.format("Avisos: A = %d, B = %d (gere o relatório de cada uma para ver os detalhes)", #rA.avisos, #rB.avisos))
	table.insert(linhas, "===================================================")
	local texto = table.concat(linhas, "\n")
	print(texto)
	return { delta = estado.delta, impactoA = impA, impactoB = impB, texto = texto }
end

function Comparar.ativo()
	return estado.copia ~= nil
end

function Comparar.parar()
	if estado.desligar then
		estado.desligar()
		estado.desligar = nil
	end
	if estado.copia then
		estado.copia.modelo:Destroy()
	end
	if estado.placa then
		estado.placa:Destroy()
	end
	estado.copia, estado.placa, estado.ctxB = nil, nil, nil
	Cena3D.apagar("Comparar")
end

return Comparar
