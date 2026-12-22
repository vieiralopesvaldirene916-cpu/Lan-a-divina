--[[
	Olho de Animador — 5. Fantasma (onion skin)

	Mostra os quadros anteriores (AZUL) e os próximos (LARANJA) transparentes,
	em cima do boneco de prévia. Acompanha o player.
]]

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)
local Player = require(script.Parent.Player)

local Fantasma = {}

local estado = { copias = {}, desligarOuvinte = nil, ctx = nil }

local function atualizar(_, q)
	local ctx = estado.ctx
	if not ctx then
		return
	end
	local fps = ctx.fps or Config.FPS
	local total = Leitor.totalQuadros(ctx.clip, fps)
	local raizCF = Esqueleto.raizEm(ctx.esq, Vector3.new(Config.LadoPrevia, 0, 0))
	for _, f in ipairs(estado.copias) do
		local alvo = q + f.deslocamento
		local visivel = alvo >= 0 and alvo <= total
		if visivel then
			local pose = Leitor.poseEm(ctx.clip, Util.tempo(alvo, fps))
			Esqueleto.posar(f.copia, ctx.esq, pose, raizCF)
			Esqueleto.colorir(f.copia, nil, f.transparencia)
		else
			Esqueleto.colorir(f.copia, nil, 1)
		end
	end
end

--[[
	antes: quantos quadros anteriores; depois: quantos próximos;
	passo: de quantos em quantos quadros (padrão 2)
]]
function Fantasma.ligar(ctx, antes, depois, passo)
	Fantasma.desligar()
	antes = math.clamp(math.floor(antes or 2), 0, 6)
	depois = math.clamp(math.floor(depois or 2), 0, 6)
	passo = math.max(1, math.floor(passo or 2))
	if not Player.ativo() or Player.contexto() ~= ctx then
		Player.iniciar(ctx)
	end
	estado.ctx = ctx
	local pasta = Cena3D.pasta("Fantasmas")
	local function criar(deslocamento, cor, indice, quantos)
		local copia = Esqueleto.copiaEstatica(ctx.esq, pasta, string.format("Fantasma_%+d", deslocamento))
		-- mais perto do quadro atual = menos transparente
		local transparencia = 0.55 + 0.35 * ((indice - 1) / math.max(1, quantos))
		Esqueleto.colorir(copia, cor, transparencia)
		table.insert(estado.copias, { copia = copia, deslocamento = deslocamento, transparencia = transparencia })
	end
	for i = 1, antes do
		criar(-i * passo, Config.Cores.Anterior, i, antes)
	end
	for i = 1, depois do
		criar(i * passo, Config.Cores.Proximo, i, depois)
	end
	estado.desligarOuvinte = Player.aoMudar(atualizar)
	atualizar(Player.tempo(), Player.quadro())
	print(string.format("[Olho de Animador] Fantasma ligado: %d antes (azul), %d depois (laranja), a cada %d quadro(s)", antes, depois, passo))
end

function Fantasma.ligado()
	return #estado.copias > 0
end

function Fantasma.desligar()
	if estado.desligarOuvinte then
		estado.desligarOuvinte()
		estado.desligarOuvinte = nil
	end
	for _, f in ipairs(estado.copias) do
		f.copia.modelo:Destroy()
	end
	estado.copias = {}
	estado.ctx = nil
	Cena3D.apagar("Fantasmas")
end

return Fantasma
