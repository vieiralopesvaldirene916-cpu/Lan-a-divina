--[[
	Olho de Animador — API (para a IA e para o painel)

	Pela barra de comandos / run_luau:
	  local Olho = require(game.ServerStorage.OlhoDeAnimador.Api)
	  Olho.ajuda()
	  Olho.selecionar("Rig", "Soco1")      -- rig no Workspace e animação salva
	  Olho.mostrarQuadros(0, 30, 2)        -- 1
	  Olho.play() / Olho.pause() / Olho.proximo() / Olho.anterior() / Olho.velocidade(0.25)  -- 2
	  Olho.curva(2, "*", "estalo")         -- 3 (trecho 2 = K2→K3, "*" = corpo todo)
	  Olho.salvar()                        -- 3 (grava cópia a 60 fps)
	  Olho.rastro()                        -- 4
	  Olho.fantasma(2, 2)                  -- 5
	  Olho.grafico()                       -- 6
	  Olho.comparar("Soco2")               -- 7
	  Olho.relatorio()                     -- 8
	  Olho.limpar()
]]

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)
local Quadros = require(script.Parent.Quadros)
local Player = require(script.Parent.Player)
local Curvas = require(script.Parent.Curvas)
local Rastro = require(script.Parent.Rastro)
local Fantasma = require(script.Parent.Fantasma)
local Velocidade = require(script.Parent.Velocidade)
local Comparar = require(script.Parent.Comparar)
local Relatorio = require(script.Parent.Relatorio)

local Api = {}

Api.Config = Config
Api.Util = Util
Api.Leitor = Leitor
Api.Esqueleto = Esqueleto
Api.Cena3D = Cena3D
Api.Quadros = Quadros
Api.Player = Player
Api.Curvas = Curvas
Api.Rastro = Rastro
Api.Fantasma = Fantasma
Api.Velocidade = Velocidade
Api.Comparar = Comparar
Api.Relatorio = Relatorio

Api.ctx = nil

local function exigir()
	assert(Api.ctx, "Olho de Animador: primeiro escolha um rig e uma animação com Olho.selecionar(rig, animacao)")
	return Api.ctx
end

local function acharRig(rig)
	if typeof(rig) == "Instance" then
		return rig
	end
	for _, r in ipairs(Leitor.listarRigs()) do
		if r.Name == rig then
			return r
		end
	end
	return nil
end

local function acharAnimacao(rig, anim)
	if typeof(anim) == "Instance" then
		return anim
	end
	local lista = Leitor.listarAnimacoes(rig)
	if anim == nil then
		return lista[1]
	end
	for _, a in ipairs(lista) do
		if a.Name == anim then
			return a
		end
	end
	for _, a in ipairs(lista) do
		if string.find(string.lower(a.Name), string.lower(anim), 1, true) then
			return a
		end
	end
	return nil
end
Api.acharAnimacao = acharAnimacao

-- Lista rigs e animações (texto)
function Api.listar()
	local linhas = { "[Olho de Animador] Rigs e animações:" }
	for _, rig in ipairs(Leitor.listarRigs()) do
		local anims = Leitor.listarAnimacoes(rig)
		local nomes = {}
		for _, a in ipairs(anims) do
			table.insert(nomes, a.Name .. " (" .. (a:IsA("CurveAnimation") and "Curve" or "KS") .. ")")
		end
		table.insert(linhas, string.format("  %s: %s", rig:GetFullName(), #nomes > 0 and table.concat(nomes, ", ") or "nenhuma animação em RBX_ANIMSAVES"))
	end
	local texto = table.concat(linhas, "\n")
	print(texto)
	return texto
end

--[[
	Escolhe o rig (Model, ou nome) e a animação (instância, nome ou parte do nome).
	Lê tudo numa cópia: a animação original não é alterada.
]]
function Api.selecionar(rig, anim)
	local modelo = acharRig(rig)
	assert(modelo, "Olho de Animador: rig não encontrado: " .. tostring(rig))
	local animacao = acharAnimacao(modelo, anim)
	assert(animacao, "Olho de Animador: animação não encontrada em ServerStorage.RBX_ANIMSAVES." .. modelo.Name)
	Api.pararTudo()
	local ctx = {
		rig = modelo,
		esq = Esqueleto.ler(modelo),
		clip = Leitor.carregar(animacao),
		fps = Config.FPS,
		impactoManual = nil,
	}
	Api.ctx = ctx
	local texto = "[Olho de Animador] Selecionado: " .. modelo.Name .. " (" .. ctx.esq.tipo .. ") | " .. Leitor.resumo(ctx.clip, ctx.fps)
	print(texto)
	return ctx, texto
end

-- 1
function Api.mostrarQuadros(de, ate, passo)
	return Quadros.mostrar(exigir(), { de = de, ate = ate, passo = passo })
end

-- 2
local function garantirPlayer()
	local ctx = exigir()
	if not Player.ativo() or Player.contexto() ~= ctx then
		Player.iniciar(ctx)
	end
	return ctx
end
Api.garantirPlayer = garantirPlayer

function Api.play()
	garantirPlayer()
	Player.play()
end
function Api.pause()
	garantirPlayer()
	Player.pause()
end
function Api.alternar()
	garantirPlayer()
	Player.alternar()
end
function Api.proximo()
	garantirPlayer()
	Player.proximo()
	return Player.quadro()
end
function Api.anterior()
	garantirPlayer()
	Player.anterior()
	return Player.quadro()
end
function Api.irPara(q)
	garantirPlayer()
	Player.irPara(q)
	return Player.quadro()
end
function Api.velocidade(v)
	garantirPlayer()
	Player.definirVelocidade(v)
end

-- 3
function Api.trechos()
	local lista = Curvas.trechos(exigir().clip)
	local linhas = {}
	for _, t in ipairs(lista) do
		table.insert(linhas, t.indice .. ": " .. t.texto)
	end
	print("[Olho de Animador] Trechos:\n  " .. table.concat(linhas, "\n  "))
	return lista
end

function Api.curva(trecho, parte, pontos)
	local ctx = exigir()
	local p = Curvas.aplicar(ctx.clip, trecho, parte or "*", pontos or "suave")
	local legenda = string.format("Trecho K%d→K%d • %s", trecho, trecho + 1, (parte == nil or parte == "*") and "corpo todo" or parte)
	Curvas.desenhar3D(ctx, p, legenda)
	if Player.ativo() then
		Player.redesenhar()
	end
	return p
end

function Api.removerCurva(trecho, parte)
	local ctx = exigir()
	Curvas.remover(ctx.clip, trecho, parte)
	if Player.ativo() then
		Player.redesenhar()
	end
end

function Api.salvar(nome)
	return Curvas.salvar(exigir(), nome)
end

-- 4
function Api.rastro()
	local ctx = garantirPlayer()
	return Rastro.mostrar(ctx)
end

-- 5
function Api.fantasma(antes, depois, passo)
	local ctx = garantirPlayer()
	Fantasma.ligar(ctx, antes, depois, passo)
end
function Api.fantasmaDesligar()
	Fantasma.desligar()
end

-- 6
function Api.grafico()
	local ctx = exigir()
	local _, dados = Velocidade.grafico3D(ctx)
	return dados
end

function Api.marcarImpacto(q)
	local ctx = exigir()
	ctx.impactoManual = q
	print("[Olho de Animador] Impacto marcado à mão: " .. (q and ("Q" .. q) or "automático"))
end

-- 7
function Api.comparar(animB)
	local ctx = exigir()
	local b = acharAnimacao(ctx.rig, animB)
	assert(b, "Olho de Animador: animação B não encontrada: " .. tostring(animB))
	return Comparar.iniciar(ctx, b)
end
function Api.compararParar()
	Comparar.parar()
end

-- 8
function Api.relatorio()
	local r, texto = Relatorio.gerar(exigir())
	return texto, r
end

-- Para tudo que está tocando (sem apagar)
function Api.pararTudo()
	Fantasma.desligar()
	Comparar.parar()
	Player.parar()
end

-- Botão Limpar: apaga TUDO que o plugin criou no Workspace
function Api.limpar()
	Api.pararTudo()
	Cena3D.apagar()
	print("[Olho de Animador] Limpo: Workspace." .. Config.PastaWorkspace .. " apagado.")
end

function Api.ajuda()
	local texto = [[
[Olho de Animador] Como usar por código:
  local Olho = require(game.ServerStorage.OlhoDeAnimador.Api)
  Olho.listar()                          -- rigs e animações
  Olho.selecionar("Rig", "Soco")         -- escolhe (trabalha numa cópia)
  Olho.mostrarQuadros(de, ate, passo)    -- 1. cópias por quadro (máx. 24)
  Olho.play() / pause() / proximo() / anterior() / irPara(q) / velocidade(0.25)  -- 2
  Olho.trechos()                         -- 3. lista os trechos entre keyframes
  Olho.curva(trecho, "Right Arm" ou "*", "estalo" ou {x1,y1,x2,y2})
       prontas: suave, entrada, saida, estalo, segura, passa, linear
  Olho.salvar()                          -- 3. grava cópia nova a 60 fps
  Olho.rastro()                          -- 4. caminho de mãos, pés e cabeça
  Olho.fantasma(antes, depois, passo)    -- 5. onion skin (fantasmaDesligar())
  Olho.grafico()                         -- 6. velocidade + impacto
  Olho.marcarImpacto(q)                  -- muda o impacto (nil = automático)
  Olho.comparar("OutraAnimacao")         -- 7. lado a lado pelo impacto
  Olho.relatorio()                       -- 8. relatório no Output
  Olho.limpar()                          -- apaga tudo que o plugin criou
Layout em 3D (olhando o rig DE FRENTE): quadros à sua direita (Q0 perto do rig),
player/fantasma/rastro à sua esquerda, comparação mais à esquerda, quadro da curva
na ponta esquerda, gráfico e relatório no alto, atrás do player.]]
	print(texto)
	return texto
end

return Api
