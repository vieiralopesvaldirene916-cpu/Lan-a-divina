--[[
	OLHO DE ANIMADOR — plugin para conferir animações quadro a quadro.

	Este é o script principal do plugin. Ele:
	  • cria o botão "Olho de Animador" na barra de plugins;
	  • abre/fecha o painel;
	  • copia a pasta Modulos para ServerStorage.OlhoDeAnimador, para a IA
	    poder chamar tudo por código:
	        local Olho = require(game.ServerStorage.OlhoDeAnimador.Api)

	Sem loadstring, sem internet, sem código escondido.
]]

local ServerStorage = game:GetService("ServerStorage")

local Modulos = script:WaitForChild("Modulos")
local Config = require(Modulos.Config)
local Api = require(Modulos.Api)
local Interface = require(script:WaitForChild("Interface"))

-- Copia os módulos para ServerStorage (a IA usa esta cópia)
local function instalarModulos()
	local velho = ServerStorage:FindFirstChild(Config.PastaModulos)
	if velho then
		velho:Destroy()
	end
	local copia = Modulos:Clone()
	copia.Name = Config.PastaModulos
	copia:SetAttribute("Versao", Config.Versao)
	copia:SetAttribute("Uso", "local Olho = require(game.ServerStorage.OlhoDeAnimador.Api); Olho.ajuda()")
	copia.Parent = ServerStorage
	print("[Olho de Animador] Módulos instalados em ServerStorage." .. Config.PastaModulos .. " (versão " .. Config.Versao .. ")")
	return copia
end

-- Instala sozinho quando o jogo tem animações salvas, ou atualiza uma versão antiga
local function instalarSePreciso()
	local atual = ServerStorage:FindFirstChild(Config.PastaModulos)
	if atual then
		if atual:GetAttribute("Versao") ~= Config.Versao then
			instalarModulos()
		end
	elseif ServerStorage:FindFirstChild("RBX_ANIMSAVES") then
		instalarModulos()
	end
end

local painel = Interface.criar(plugin, Api, { instalar = instalarModulos })

-- Botão na barra de plugins (cada passo protegido: se algo não existir no
-- Rustudio, o painel abre sozinho em vez de dar erro)
local okBarra, botao = pcall(function()
	local barra = plugin:CreateToolbar("Olho de Animador")
	return barra:CreateButton("OlhoDeAnimador", "Abrir/fechar o painel do Olho de Animador", "", "Olho de Animador")
end)

if okBarra and botao then
	pcall(function()
		botao.ClickableWhenViewportHidden = true
	end)
	botao.Click:Connect(function()
		local aberto = painel.alternar()
		pcall(function()
			botao:SetActive(aberto)
		end)
		if aberto then
			pcall(instalarSePreciso)
		end
	end)
else
	warn("[Olho de Animador] Não consegui criar o botão na barra de plugins; abrindo o painel direto.")
	painel.alternar()
end

pcall(instalarSePreciso)

pcall(function()
	plugin.Unloading:Connect(function()
		-- para o player e os fantasmas (o que já está no Workspace continua até "Limpar")
		pcall(Api.pararTudo)
		pcall(painel.destruir)
	end)
end)

print("[Olho de Animador] Plugin carregado. Toque no botão \"Olho de Animador\" na barra de plugins.")
