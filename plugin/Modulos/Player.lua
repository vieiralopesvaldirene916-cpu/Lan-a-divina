--[[
	Olho de Animador — 2. Player

	Um boneco de prévia (ao lado do rig; olhando de frente, à sua esquerda) toca a animação:
	play, pause, quadro anterior/próximo e velocidade 1x, 0.5x, 0.25x, 0.1x.
	Uma placa em cima mostra o quadro, o tempo e a velocidade.

	Outras funções (fantasma, comparação, painel) podem "ouvir" o player
	com Player.aoMudar(funcao).
]]

local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)

local Player = {}

Player.VELOCIDADES = { 1, 0.5, 0.25, 0.1 }

local estado = {
	ctx = nil,
	tempo = 0,
	tocando = false,
	velocidade = 1,
	copia = nil,
	placa = nil,
	conexao = nil,
	ouvintes = {},
}

local function fps()
	return estado.ctx and estado.ctx.fps or Config.FPS
end

local function raizPrevia(ctx)
	return Esqueleto.raizEm(ctx.esq, Vector3.new(Config.LadoPrevia, 0, 0))
end
Player.raizPrevia = raizPrevia

local function atualizar()
	local ctx = estado.ctx
	if not ctx or not estado.copia or not estado.copia.modelo.Parent then
		return
	end
	local pose = Leitor.poseEm(ctx.clip, estado.tempo)
	local raizCF = raizPrevia(ctx)
	local mundo = Esqueleto.posar(estado.copia, ctx.esq, pose, raizCF)
	local q = Player.quadro()
	local total = Leitor.totalQuadros(ctx.clip, fps())
	local key = Leitor.ehKeyframe(ctx.clip, q, fps())
	if estado.placa then
		local topo = Esqueleto.topo(mundo, ctx.esq)
		local rot = ctx.esq.base - ctx.esq.base.Position
		estado.placa.CFrame = CFrame.new(raizCF.Position.X, topo + 1.2, raizCF.Position.Z) * rot
		Cena3D.mudarTexto(
			estado.placa,
			string.format("%sQ%d / %d\n%.3fs  %sx  %s", key and "KEY " or "", q, total, estado.tempo, tostring(estado.velocidade), estado.tocando and "tocando" or "pausado"),
			key and Config.Cores.Keyframe or Config.Cores.Placa,
			key and Config.Cores.TextoEscuro or Config.Cores.TextoClaro
		)
	end
	for _, f in ipairs(estado.ouvintes) do
		task.spawn(f, estado.tempo, q)
	end
end

function Player.iniciar(ctx)
	Player.parar()
	estado.ctx = ctx
	estado.tempo = 0
	local pasta = Cena3D.pasta("Previa")
	estado.copia = Esqueleto.copiaEstatica(ctx.esq, pasta, "Previa_" .. ctx.clip.nome)
	estado.placa = Cena3D.placa(pasta, CFrame.new(), 5, 1.4, "", Config.Cores.Placa, Config.Cores.TextoClaro, "PlacaPlayer")
	atualizar()
	return estado
end

function Player.ativo()
	return estado.ctx ~= nil and estado.copia ~= nil and estado.copia.modelo.Parent ~= nil
end

function Player.contexto()
	return estado.ctx
end

function Player.copia()
	return estado.copia
end

function Player.quadro()
	return Util.quadro(estado.tempo, fps())
end

function Player.tempo()
	return estado.tempo
end

function Player.tocando()
	return estado.tocando
end

function Player.velocidadeAtual()
	return estado.velocidade
end

function Player.irParaTempo(t)
	if not estado.ctx then
		return
	end
	local dur = estado.ctx.clip.duracao
	if dur <= 0 then
		estado.tempo = 0
	else
		estado.tempo = Util.clamp(t, 0, dur)
	end
	atualizar()
end

function Player.irPara(q)
	Player.irParaTempo(Util.tempo(q, fps()))
end

function Player.proximo()
	Player.pause()
	local total = estado.ctx and Leitor.totalQuadros(estado.ctx.clip, fps()) or 0
	local q = Player.quadro() + 1
	if q > total then
		q = 0
	end
	Player.irPara(q)
end

function Player.anterior()
	Player.pause()
	local total = estado.ctx and Leitor.totalQuadros(estado.ctx.clip, fps()) or 0
	local q = Player.quadro() - 1
	if q < 0 then
		q = total
	end
	Player.irPara(q)
end

function Player.definirVelocidade(v)
	estado.velocidade = v
	atualizar()
end

function Player.play()
	if not estado.ctx or estado.tocando then
		return
	end
	estado.tocando = true
	estado.conexao = RunService.Heartbeat:Connect(function(dt)
		local dur = estado.ctx and estado.ctx.clip.duracao or 0
		if dur <= 0 then
			return
		end
		local t = estado.tempo + dt * estado.velocidade
		if t > dur then
			t = t % dur
		end
		estado.tempo = t
		atualizar()
	end)
	atualizar()
end

function Player.pause()
	estado.tocando = false
	if estado.conexao then
		estado.conexao:Disconnect()
		estado.conexao = nil
	end
	-- encaixa no quadro exato
	if estado.ctx then
		estado.tempo = Util.tempo(Player.quadro(), fps())
		if estado.tempo > estado.ctx.clip.duracao then
			estado.tempo = estado.ctx.clip.duracao
		end
		atualizar()
	end
end

function Player.alternar()
	if estado.tocando then
		Player.pause()
	else
		Player.play()
	end
end

-- Atualiza a prévia (por exemplo depois de mudar uma curva)
function Player.redesenhar()
	atualizar()
end

function Player.aoMudar(funcao)
	table.insert(estado.ouvintes, funcao)
	return function()
		for i, f in ipairs(estado.ouvintes) do
			if f == funcao then
				table.remove(estado.ouvintes, i)
				break
			end
		end
	end
end

function Player.parar()
	if estado.conexao then
		estado.conexao:Disconnect()
		estado.conexao = nil
	end
	estado.tocando = false
	if estado.copia and estado.copia.modelo then
		estado.copia.modelo:Destroy()
	end
	if estado.placa then
		estado.placa:Destroy()
	end
	estado.copia = nil
	estado.placa = nil
	estado.ctx = nil
	estado.tempo = 0
end

return Player
