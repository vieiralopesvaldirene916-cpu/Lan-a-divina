--[[
	Olho de Animador — Painel (interface na tela)

	Botões grandes (bons para o dedo), painel que dá para minimizar e tudo
	dentro de uma lista que rola. Cada botão só chama a Api (os mesmos
	comandos que a IA usa por código).
]]

local Interface = {}

local ALTURA = 46
local TEXTO = 17
local ESPACO = 6

local CORES = {
	fundo = Color3.fromRGB(28, 28, 34),
	secao = Color3.fromRGB(255, 205, 0),
	botao = Color3.fromRGB(58, 60, 72),
	botaoAtivo = Color3.fromRGB(40, 120, 220),
	verde = Color3.fromRGB(40, 150, 80),
	vermelho = Color3.fromRGB(190, 40, 40),
	texto = Color3.fromRGB(245, 245, 245),
	textoFraco = Color3.fromRGB(180, 180, 190),
	caixa = Color3.fromRGB(18, 18, 22),
}

local function canto(obj, raio)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio or 8)
	c.Parent = obj
end

function Interface.criar(plugin, Api, opcoes)
	opcoes = opcoes or {}
	local Config = Api.Config
	local Leitor = Api.Leitor
	local Player = Api.Player
	local Curvas = Api.Curvas
	local Cena3D = Api.Cena3D
	local Util = Api.Util

	-----------------------------------------------------------------------
	-- Janela
	-----------------------------------------------------------------------
	local janela
	local ok = pcall(function()
		local info = DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float, false, false, 340, 620, 260, 120)
		janela = plugin:CreateDockWidgetPluginGui("OlhoDeAnimadorPainel", info)
		janela.Title = "Olho de Animador"
		janela.Name = "OlhoDeAnimadorPainel"
		pcall(function()
			janela.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		end)
	end)
	local usandoTela = false
	if not ok or not janela then
		-- plano B: painel em ScreenGui (se a janela de plugin não existir)
		usandoTela = true
		janela = Instance.new("ScreenGui")
		janela.Name = "OlhoDeAnimadorPainel"
		janela.ResetOnSpawn = false
		janela.Enabled = false
		local alvo = game:GetService("CoreGui")
		janela.Parent = alvo
	end

	local raiz = Instance.new("Frame")
	raiz.Name = "Raiz"
	raiz.BackgroundColor3 = CORES.fundo
	raiz.BorderSizePixel = 0
	if usandoTela then
		raiz.Size = UDim2.new(0, 340, 0.9, 0)
		raiz.Position = UDim2.new(1, -350, 0.05, 0)
	else
		raiz.Size = UDim2.fromScale(1, 1)
	end
	raiz.Parent = janela

	-- cabeçalho com minimizar
	local cabecalho = Instance.new("Frame")
	cabecalho.Name = "Cabecalho"
	cabecalho.Size = UDim2.new(1, 0, 0, ALTURA)
	cabecalho.BackgroundColor3 = Color3.fromRGB(45, 35, 10)
	cabecalho.BorderSizePixel = 0
	cabecalho.Parent = raiz

	local titulo = Instance.new("TextLabel")
	titulo.BackgroundTransparency = 1
	titulo.Size = UDim2.new(1, -ALTURA - 8, 1, 0)
	titulo.Position = UDim2.fromOffset(10, 0)
	titulo.Font = Enum.Font.GothamBold
	titulo.TextSize = 19
	titulo.TextColor3 = CORES.secao
	titulo.TextXAlignment = Enum.TextXAlignment.Left
	titulo.Text = "Olho de Animador " .. Config.Versao
	titulo.Parent = cabecalho

	local minimizar = Instance.new("TextButton")
	minimizar.Name = "Minimizar"
	minimizar.Size = UDim2.fromOffset(ALTURA - 6, ALTURA - 6)
	minimizar.Position = UDim2.new(1, -ALTURA + 3, 0, 3)
	minimizar.BackgroundColor3 = CORES.botao
	minimizar.Font = Enum.Font.GothamBold
	minimizar.TextSize = 24
	minimizar.TextColor3 = CORES.texto
	minimizar.Text = "-"
	minimizar.AutoButtonColor = true
	minimizar.Parent = cabecalho
	canto(minimizar)

	local rolagem = Instance.new("ScrollingFrame")
	rolagem.Name = "Conteudo"
	rolagem.Position = UDim2.fromOffset(0, ALTURA)
	rolagem.Size = UDim2.new(1, 0, 1, -ALTURA)
	rolagem.BackgroundTransparency = 1
	rolagem.BorderSizePixel = 0
	rolagem.ScrollBarThickness = 10
	rolagem.CanvasSize = UDim2.new()
	rolagem.ScrollingDirection = Enum.ScrollingDirection.Y
	rolagem.Parent = raiz

	local lista = Instance.new("UIListLayout")
	lista.Padding = UDim.new(0, ESPACO)
	lista.SortOrder = Enum.SortOrder.LayoutOrder
	lista.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lista.Parent = rolagem
	local margem = Instance.new("UIPadding")
	margem.PaddingLeft = UDim.new(0, 8)
	margem.PaddingRight = UDim.new(0, 16)
	margem.PaddingTop = UDim.new(0, 8)
	margem.PaddingBottom = UDim.new(0, 24)
	margem.Parent = rolagem
	local function ajustarCanvas()
		rolagem.CanvasSize = UDim2.fromOffset(0, lista.AbsoluteContentSize.Y + 40)
	end
	lista:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(ajustarCanvas)

	local minimizado = false
	minimizar.MouseButton1Click:Connect(function()
		minimizado = not minimizado
		rolagem.Visible = not minimizado
		minimizar.Text = minimizado and "+" or "-"
		if usandoTela then
			raiz.Size = minimizado and UDim2.new(0, 340, 0, ALTURA) or UDim2.new(0, 340, 0.9, 0)
		else
			raiz.BackgroundTransparency = minimizado and 1 or 0
		end
	end)

	-----------------------------------------------------------------------
	-- Peças da interface
	-----------------------------------------------------------------------
	local ordem = 0
	local function proximaOrdem()
		ordem = ordem + 1
		return ordem
	end

	local status -- definido no fim

	local function mostrarStatus(texto, erro)
		if status then
			status.Text = texto
			status.TextColor3 = erro and Color3.fromRGB(255, 120, 120) or CORES.textoFraco
		end
	end

	-- roda uma ação com proteção (um erro não quebra o painel)
	local function acao(nome, fn)
		return function(...)
			local args = { ... }
			local certo, erro = pcall(function()
				fn(unpack(args))
			end)
			if certo then
				mostrarStatus("OK: " .. nome)
			else
				local msg = tostring(erro):gsub("^.-:%d+: ", "")
				mostrarStatus("Erro em " .. nome .. ": " .. msg, true)
				warn("[Olho de Animador] " .. nome .. ": " .. tostring(erro))
			end
		end
	end

	local function secao(texto)
		local l = Instance.new("TextLabel")
		l.LayoutOrder = proximaOrdem()
		l.Size = UDim2.new(1, 0, 0, 30)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.GothamBold
		l.TextSize = 18
		l.TextColor3 = CORES.secao
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Text = texto
		l.Parent = rolagem
		return l
	end

	local function rotulo(texto, altura)
		local l = Instance.new("TextLabel")
		l.LayoutOrder = proximaOrdem()
		l.Size = UDim2.new(1, 0, 0, altura or 22)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Gotham
		l.TextSize = 15
		l.TextColor3 = CORES.textoFraco
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextYAlignment = Enum.TextYAlignment.Top
		l.TextWrapped = true
		l.Text = texto
		l.Parent = rolagem
		return l
	end

	-- uma linha com n itens do mesmo tamanho
	local function linha(altura)
		local f = Instance.new("Frame")
		f.LayoutOrder = proximaOrdem()
		f.Size = UDim2.new(1, 0, 0, altura or ALTURA)
		f.BackgroundTransparency = 1
		f.Parent = rolagem
		local l = Instance.new("UIListLayout")
		l.FillDirection = Enum.FillDirection.Horizontal
		l.Padding = UDim.new(0, ESPACO)
		l.SortOrder = Enum.SortOrder.LayoutOrder
		l.Parent = f
		return f
	end

	local function largura(n, i)
		-- divide a linha em n partes iguais
		return UDim2.new(1 / n, -ESPACO * (n - 1) / n, 1, 0), i
	end

	local function botao(pai, n, i, texto, cor, fn)
		local b = Instance.new("TextButton")
		b.Size = largura(n)
		b.LayoutOrder = i
		b.BackgroundColor3 = cor or CORES.botao
		b.Font = Enum.Font.GothamBold
		b.TextSize = TEXTO
		b.TextColor3 = CORES.texto
		b.TextWrapped = true
		b.Text = texto
		b.AutoButtonColor = true
		b.Parent = pai
		canto(b)
		if fn then
			b.MouseButton1Click:Connect(fn)
		end
		return b
	end

	local function campo(pai, n, i, nome, valor)
		local f = Instance.new("Frame")
		f.Size = largura(n)
		f.LayoutOrder = i
		f.BackgroundTransparency = 1
		f.Parent = pai
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.new(1, 0, 0, 16)
		l.Font = Enum.Font.Gotham
		l.TextSize = 13
		l.TextColor3 = CORES.textoFraco
		l.Text = nome
		l.Parent = f
		local caixa = Instance.new("TextBox")
		caixa.Size = UDim2.new(1, 0, 1, -18)
		caixa.Position = UDim2.fromOffset(0, 18)
		caixa.BackgroundColor3 = CORES.caixa
		caixa.Font = Enum.Font.GothamBold
		caixa.TextSize = TEXTO
		caixa.TextColor3 = CORES.texto
		caixa.ClearTextOnFocus = false
		caixa.Text = tostring(valor or "")
		caixa.Parent = f
		canto(caixa, 6)
		return caixa
	end

	local function numero(caixa, padrao)
		local v = tonumber((caixa.Text:gsub(",", ".")))
		if v == nil then
			return padrao
		end
		return v
	end

	-----------------------------------------------------------------------
	-- Estado do painel
	-----------------------------------------------------------------------
	local rigs, rigIndice = {}, 1
	local anims, animIndice = {}, 1
	local trechoIndice = 1
	local membros, membroIndice = { "*" }, 1
	local pontos = { 0.42, 0, 0.58, 1 }
	local animBIndice = 1

	local botaoRig, botaoAnim, info, botaoTrecho, botaoMembro, botaoB, rotuloQuadro, botaoPlay
	local redesenharEditor, atualizarCaixasCurva
	local botoesVelocidade = {}

	local function nomeMembro(m)
		return m == "*" and "Corpo todo" or m
	end

	local function atualizarTrechoMembro()
		local ctx = Api.ctx
		if not ctx then
			botaoTrecho.Text = "Trecho: -"
			botaoMembro.Text = "Membro: Corpo todo"
			return
		end
		local trechos = Curvas.trechos(ctx.clip)
		if #trechos == 0 then
			botaoTrecho.Text = "Trecho: (precisa de 2 keyframes)"
		else
			trechoIndice = Util.clamp(trechoIndice, 1, #trechos)
			local t = trechos[trechoIndice]
			botaoTrecho.Text = string.format("Trecho %d: K%d-K%d (Q%d a Q%d)", trechoIndice, trechoIndice, trechoIndice + 1, Util.quadro(t.t0), Util.quadro(t.t1))
		end
		membros = { "*" }
		for _, p in ipairs(Curvas.partes(ctx.clip)) do
			table.insert(membros, p)
		end
		membroIndice = Util.clamp(membroIndice, 1, #membros)
		botaoMembro.Text = "Membro: " .. nomeMembro(membros[membroIndice])
	end

	local function atualizarInfo()
		local ctx = Api.ctx
		if ctx then
			info.Text = string.format(
				"%s | %s | %.2fs | %d quadros | %d keyframes",
				ctx.esq.tipo,
				ctx.clip.tipo == "CurveAnimation" and "Curve" or "Keyframes",
				ctx.clip.duracao,
				Leitor.totalQuadros(ctx.clip, ctx.fps),
				#ctx.clip.chaves
			)
		else
			info.Text = "Nenhuma animação escolhida. Ponha o rig no Workspace e salve a animação no editor (fica em ServerStorage.RBX_ANIMSAVES)."
		end
		atualizarTrechoMembro()
	end

	local function selecionarAtual()
		local rig = rigs[rigIndice]
		local anim = anims[animIndice]
		if rig and anim then
			Api.selecionar(rig, anim)
		else
			Api.ctx = nil
		end
		atualizarInfo()
	end

	local function recarregarAnims()
		local rig = rigs[rigIndice]
		anims = rig and Leitor.listarAnimacoes(rig) or {}
		animIndice = math.min(animIndice, math.max(1, #anims))
		botaoRig.Text = "Rig: " .. (rig and rig.Name or "(nenhum)")
		botaoAnim.Text = "Animação: " .. (anims[animIndice] and anims[animIndice].Name or "(nenhuma)")
		animBIndice = math.min(animBIndice, math.max(1, #anims))
		if botaoB then
			botaoB.Text = "B: " .. (anims[animBIndice] and anims[animBIndice].Name or "(nenhuma)")
		end
	end

	local function recarregarRigs()
		rigs = Leitor.listarRigs()
		rigIndice = math.min(rigIndice, math.max(1, #rigs))
		recarregarAnims()
	end

	-----------------------------------------------------------------------
	-- Animação
	-----------------------------------------------------------------------
	secao("Animação")
	local l1 = linha()
	botaoRig = botao(l1, 1, 1, "Rig: -", nil, acao("trocar rig", function()
		if #rigs == 0 then
			recarregarRigs()
		end
		if #rigs > 0 then
			rigIndice = rigIndice % #rigs + 1
		end
		animIndice = 1
		recarregarAnims()
		selecionarAtual()
	end))
	local l2 = linha()
	botaoAnim = botao(l2, 1, 1, "Animação: -", nil, acao("trocar animação", function()
		if #anims > 0 then
			animIndice = animIndice % #anims + 1
		end
		recarregarAnims()
		selecionarAtual()
	end))
	local l3 = linha()
	botao(l3, 2, 1, "Usar seleção", nil, acao("usar seleção", function()
		local sel = game:GetService("Selection"):Get()[1]
		assert(sel, "selecione um rig ou uma animação no Explorer")
		recarregarRigs()
		if Leitor.ehAnimacao(sel) then
			-- animação selecionada: acha o rig pelo nome da pasta
			local pasta = sel.Parent
			while pasta and pasta.Parent and pasta.Parent.Name ~= "RBX_ANIMSAVES" do
				pasta = pasta.Parent
			end
			for i, r in ipairs(rigs) do
				if pasta and r.Name == pasta.Name then
					rigIndice = i
				end
			end
			recarregarAnims()
			for i, a in ipairs(anims) do
				if a == sel then
					animIndice = i
				end
			end
		else
			local modelo = sel:IsA("Model") and sel or sel:FindFirstAncestorOfClass("Model")
			for i, r in ipairs(rigs) do
				if r == modelo then
					rigIndice = i
				end
			end
			animIndice = 1
		end
		recarregarAnims()
		selecionarAtual()
	end))
	botao(l3, 2, 2, "Atualizar listas", nil, acao("atualizar", function()
		recarregarRigs()
		selecionarAtual()
	end))
	info = rotulo("", 40)

	-----------------------------------------------------------------------
	-- 1. Quadros
	-----------------------------------------------------------------------
	secao("1. Mostrar quadros (máx. 24)")
	local lq = linha(ALTURA + 18)
	local caixaDe = campo(lq, 3, 1, "De (quadro)", 0)
	local caixaAte = campo(lq, 3, 2, "Até (quadro)", "")
	local caixaPasso = campo(lq, 3, 3, "A cada", 2)
	local lq2 = linha()
	botao(lq2, 2, 1, "Mostrar quadros", CORES.verde, acao("mostrar quadros", function()
		local ctx = Api.ctx
		assert(ctx, "escolha uma animação primeiro")
		local total = Leitor.totalQuadros(ctx.clip, ctx.fps)
		Api.mostrarQuadros(numero(caixaDe, 0), numero(caixaAte, total), numero(caixaPasso, 2))
	end))
	botao(lq2, 2, 2, "Apagar quadros", nil, acao("apagar quadros", function()
		Api.Quadros.apagar()
	end))
	rotulo("Amarelo = keyframe. Cinza = quadro do meio. Olhando o rig de frente, ficam à sua direita.", 36)

	-----------------------------------------------------------------------
	-- 2. Player
	-----------------------------------------------------------------------
	secao("2. Player")
	local lp = linha()
	botao(lp, 3, 1, "<<", nil, acao("quadro anterior", function()
		Api.anterior()
	end))
	botaoPlay = botao(lp, 3, 2, "Play", CORES.verde, acao("play/pause", function()
		Api.alternar()
		botaoPlay.Text = Player.tocando() and "Pause" or "Play"
	end))
	botao(lp, 3, 3, ">>", nil, acao("próximo quadro", function()
		Api.proximo()
		botaoPlay.Text = "Play"
	end))
	local lv = linha()
	for i, v in ipairs(Player.VELOCIDADES) do
		botoesVelocidade[i] = botao(lv, 4, i, tostring(v) .. "x", i == 1 and CORES.botaoAtivo or nil, acao("velocidade", function()
			Api.velocidade(v)
			for j, b in ipairs(botoesVelocidade) do
				b.BackgroundColor3 = j == i and CORES.botaoAtivo or CORES.botao
			end
		end))
	end
	rotuloQuadro = rotulo("Quadro: -", 24)
	rotuloQuadro.Font = Enum.Font.GothamBold
	rotuloQuadro.TextSize = 17
	rotuloQuadro.TextColor3 = CORES.texto

	Player.aoMudar(function(t, q)
		local ctx = Player.contexto()
		if ctx then
			rotuloQuadro.Text = string.format("Quadro %d / %d   %.3fs", q, Leitor.totalQuadros(ctx.clip, ctx.fps), t)
		end
	end)

	-----------------------------------------------------------------------
	-- 3. Curvas
	-----------------------------------------------------------------------
	secao("3. Curvas (estilo CapCut)")
	local lt = linha()
	botaoTrecho = botao(lt, 1, 1, "Trecho: -", nil, acao("trocar trecho", function()
		local ctx = Api.ctx
		assert(ctx, "escolha uma animação primeiro")
		local n = #Curvas.trechos(ctx.clip)
		if n > 0 then
			trechoIndice = trechoIndice % n + 1
		end
		atualizarTrechoMembro()
	end))
	local lm = linha()
	botaoMembro = botao(lm, 1, 1, "Membro: Corpo todo", nil, acao("trocar membro", function()
		membroIndice = membroIndice % #membros + 1
		atualizarTrechoMembro()
	end))

	-- editor da curva com 2 pontos arrastáveis
	local TAM = 240
	local MARGEM = 16
	local editorLinha = Instance.new("Frame")
	editorLinha.LayoutOrder = proximaOrdem()
	editorLinha.Size = UDim2.new(1, 0, 0, TAM)
	editorLinha.BackgroundTransparency = 1
	editorLinha.Parent = rolagem
	local editor = Instance.new("Frame")
	editor.Name = "EditorCurva"
	editor.Size = UDim2.fromOffset(TAM, TAM)
	editor.Position = UDim2.new(0.5, -TAM / 2, 0, 0)
	editor.BackgroundColor3 = CORES.caixa
	editor.Active = true
	editor.Parent = editorLinha
	canto(editor, 6)
	local desenho = Instance.new("Frame")
	desenho.Size = UDim2.fromScale(1, 1)
	desenho.BackgroundTransparency = 1
	desenho.Parent = editor

	local area = TAM - 2 * MARGEM
	-- y vai de -0.5 (embaixo) a 1.5 (em cima) para caber "passa do ponto"
	local function paraPixel(x, y)
		return MARGEM + x * area, MARGEM + area - ((y + 0.5) / 2) * area
	end
	local function paraValor(px, py)
		local x = (px - MARGEM) / area
		local y = (MARGEM + area - py) / area * 2 - 0.5
		return Util.clamp(x, 0, 1), Util.clamp(y, -0.5, 1.5)
	end

	local alcas = {}
	for i = 1, 2 do
		local a = Instance.new("TextButton")
		a.Name = "Ponto" .. i
		a.Text = tostring(i)
		a.Font = Enum.Font.GothamBold
		a.TextSize = 14
		a.TextColor3 = Color3.new(0, 0, 0)
		a.AutoButtonColor = false
		a.Size = UDim2.fromOffset(30, 30)
		a.AnchorPoint = Vector2.new(0.5, 0.5)
		a.BackgroundColor3 = i == 1 and Config.Cores.Ponto1 or Config.Cores.Ponto2
		a.ZIndex = 10
		a.Parent = editor
		canto(a, 15)
		alcas[i] = a
	end

	redesenharEditor = function()
		desenho:ClearAllChildren()
		local cinza = Color3.fromRGB(90, 90, 100)
		local x0, y0 = paraPixel(0, 0)
		local x1, y1 = paraPixel(1, 1)
		Cena3D.linha2D(desenho, x0, y0, x1, y0, 1, cinza, 1)
		Cena3D.linha2D(desenho, x0, y1, x1, y1, 1, cinza, 1)
		Cena3D.linha2D(desenho, x0, y0, x0, y1, 1, cinza, 1)
		Cena3D.linha2D(desenho, x1, y0, x1, y1, 1, cinza, 1)
		local p1x, p1y = paraPixel(pontos[1], pontos[2])
		local p2x, p2y = paraPixel(pontos[3], pontos[4])
		Cena3D.linha2D(desenho, x0, y0, p1x, p1y, 2, Config.Cores.Ponto1, 2)
		Cena3D.linha2D(desenho, x1, y1, p2x, p2y, 2, Config.Cores.Ponto2, 2)
		local ax, ay
		for i = 0, 32 do
			local x = i / 32
			local y = Util.bezier(pontos[1], pontos[2], pontos[3], pontos[4], x)
			local px, py = paraPixel(x, y)
			if ax then
				Cena3D.linha2D(desenho, ax, ay, px, py, 3, Config.Cores.Curva, 3)
			end
			ax, ay = px, py
		end
		alcas[1].Position = UDim2.fromOffset(p1x, p1y)
		alcas[2].Position = UDim2.fromOffset(p2x, p2y)
	end

	local arrastando = nil
	local function moverPara(i, posicaoTela)
		local rel = Vector2.new(posicaoTela.X, posicaoTela.Y) - editor.AbsolutePosition
		local x, y = paraValor(rel.X, rel.Y)
		pontos[i * 2 - 1] = Util.round(x, 2)
		pontos[i * 2] = Util.round(y, 2)
		redesenharEditor()
		atualizarCaixasCurva()
	end
	local function ehToque(input)
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	local function ehMovimento(input)
		return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
	end
	for i, a in ipairs(alcas) do
		a.InputBegan:Connect(function(input)
			if ehToque(input) then
				arrastando = i
			end
		end)
		a.InputEnded:Connect(function(input)
			if ehToque(input) then
				arrastando = nil
			end
		end)
		a.InputChanged:Connect(function(input)
			if arrastando and ehMovimento(input) then
				moverPara(arrastando, input.Position)
			end
		end)
	end
	editor.InputChanged:Connect(function(input)
		if arrastando and ehMovimento(input) then
			moverPara(arrastando, input.Position)
		end
	end)
	editor.InputEnded:Connect(function(input)
		if ehToque(input) then
			arrastando = nil
		end
	end)
	-- toque no fundo do gráfico: leva o ponto mais perto até ali
	editor.InputBegan:Connect(function(input)
		if ehToque(input) and not arrastando then
			local rel = Vector2.new(input.Position.X, input.Position.Y) - editor.AbsolutePosition
			local melhor, dist = 1, math.huge
			for i = 1, 2 do
				local px, py = paraPixel(pontos[i * 2 - 1], pontos[i * 2])
				local d = (Vector2.new(px, py) - rel).Magnitude
				if d < dist then
					melhor, dist = i, d
				end
			end
			moverPara(melhor, input.Position)
			arrastando = melhor
		end
	end)

	-- curvas prontas
	local prontas = Config.CurvasProntas
	local porLinha = { 3, 2, 2 }
	local k = 1
	for _, n in ipairs(porLinha) do
		local lpr = linha()
		for i = 1, n do
			local c = prontas[k]
			if c then
				botao(lpr, n, i, c.nome, nil, acao("curva " .. c.nome, function()
					pontos = { c.pontos[1], c.pontos[2], c.pontos[3], c.pontos[4] }
					redesenharEditor()
					atualizarCaixasCurva()
				end))
			end
			k = k + 1
		end
	end

	local lc = linha(ALTURA + 18)
	local caixas = {
		campo(lc, 4, 1, "x1", pontos[1]),
		campo(lc, 4, 2, "y1", pontos[2]),
		campo(lc, 4, 3, "x2", pontos[3]),
		campo(lc, 4, 4, "y2", pontos[4]),
	}
	atualizarCaixasCurva = function()
		for i, c in ipairs(caixas) do
			c.Text = tostring(pontos[i])
		end
	end
	for i, c in ipairs(caixas) do
		c.FocusLost:Connect(function()
			pontos[i] = numero(c, pontos[i])
			if i == 1 or i == 3 then
				pontos[i] = Util.clamp(pontos[i], 0, 1)
			else
				pontos[i] = Util.clamp(pontos[i], -0.5, 1.5)
			end
			c.Text = tostring(pontos[i])
			redesenharEditor()
		end)
	end

	local la = linha()
	botao(la, 2, 1, "Aplicar", CORES.verde, acao("aplicar curva", function()
		assert(Api.ctx, "escolha uma animação primeiro")
		Api.curva(trechoIndice, membros[membroIndice], { pontos[1], pontos[2], pontos[3], pontos[4] })
	end))
	botao(la, 2, 2, "Desfazer curva", nil, acao("desfazer curva", function()
		assert(Api.ctx, "escolha uma animação primeiro")
		local m = membros[membroIndice]
		Api.removerCurva(trechoIndice, m ~= "*" and m or nil)
		Cena3D.apagar("Curva")
	end))
	local ls = linha()
	botao(ls, 1, 1, "Salvar cópia 60 fps", Color3.fromRGB(150, 100, 20), acao("salvar 60 fps", function()
		local ks = Api.salvar()
		pcall(function()
			game:GetService("ChangeHistoryService"):SetWaypoint("Olho de Animador: salvar 60 fps")
		end)
		mostrarStatus("Salvo: " .. ks.Name)
		recarregarAnims()
	end))
	rotulo("Arraste os pontos 1 e 2 (ou toque no gráfico). A original nunca muda: salvar cria uma cópia nova.", 54)

	-----------------------------------------------------------------------
	-- 4. Rastro / 5. Fantasma
	-----------------------------------------------------------------------
	secao("4. Rastro (mãos, pés, cabeça)")
	local lr = linha()
	botao(lr, 2, 1, "Mostrar rastro", CORES.verde, acao("rastro", function()
		Api.rastro()
	end))
	botao(lr, 2, 2, "Apagar rastro", nil, acao("apagar rastro", function()
		Api.Rastro.apagar()
	end))
	rotulo("Pontos longe = rápido. Pontos perto = lento.", 22)

	secao("5. Fantasma")
	local lf = linha(ALTURA + 18)
	local caixaAntes = campo(lf, 3, 1, "Antes", 2)
	local caixaDepois = campo(lf, 3, 2, "Depois", 2)
	local caixaPassoF = campo(lf, 3, 3, "A cada", 2)
	local lf2 = linha()
	botao(lf2, 2, 1, "Ligar fantasma", CORES.verde, acao("fantasma", function()
		Api.fantasma(numero(caixaAntes, 2), numero(caixaDepois, 2), numero(caixaPassoF, 2))
	end))
	botao(lf2, 2, 2, "Desligar", nil, acao("desligar fantasma", function()
		Api.fantasmaDesligar()
	end))
	rotulo("Azul = quadros anteriores. Laranja = próximos.", 22)

	-----------------------------------------------------------------------
	-- 6. Velocidade
	-----------------------------------------------------------------------
	secao("6. Gráfico de velocidade")
	local lg = linha()
	local miniGrafico
	botao(lg, 2, 1, "Mostrar gráfico", CORES.verde, acao("gráfico", function()
		local dados = Api.grafico()
		miniGrafico:ClearAllChildren()
		local w = math.max(220, miniGrafico.AbsoluteSize.X)
		Cena3D.desenharGrafico(miniGrafico, dados, w, 180, 11)
	end))
	botao(lg, 2, 2, "Impacto = quadro atual", nil, acao("marcar impacto", function()
		assert(Player.ativo(), "abra o player e vá até o quadro do impacto")
		Api.marcarImpacto(Player.quadro())
	end))
	local lg2 = linha()
	botao(lg2, 1, 1, "Impacto automático", nil, acao("impacto automático", function()
		Api.marcarImpacto(nil)
	end))
	miniGrafico = Instance.new("Frame")
	miniGrafico.Name = "MiniGrafico"
	miniGrafico.LayoutOrder = proximaOrdem()
	miniGrafico.Size = UDim2.new(1, 0, 0, 180)
	miniGrafico.BackgroundTransparency = 1
	miniGrafico.ClipsDescendants = true
	miniGrafico.Parent = rolagem

	-----------------------------------------------------------------------
	-- 7. Comparar / 8. Relatório
	-----------------------------------------------------------------------
	secao("7. Comparar (alinha pelo impacto)")
	local lb = linha()
	botaoB = botao(lb, 1, 1, "B: -", nil, acao("trocar B", function()
		if #anims > 0 then
			animBIndice = animBIndice % #anims + 1
		end
		botaoB.Text = "B: " .. (anims[animBIndice] and anims[animBIndice].Name or "(nenhuma)")
	end))
	local lb2 = linha()
	botao(lb2, 2, 1, "Comparar", CORES.verde, acao("comparar", function()
		local b = anims[animBIndice]
		assert(b, "escolha a animação B")
		Api.comparar(b)
	end))
	botao(lb2, 2, 2, "Parar", nil, acao("parar comparação", function()
		Api.compararParar()
	end))

	secao("8. Relatório (no Output)")
	local lrel = linha()
	botao(lrel, 1, 1, "Gerar relatório", CORES.verde, acao("relatório", function()
		Api.relatorio()
	end))

	-----------------------------------------------------------------------
	-- Limpar e IA
	-----------------------------------------------------------------------
	secao("Ferramentas")
	local lia = linha()
	botao(lia, 2, 1, "Módulos p/ IA", nil, acao("instalar módulos", function()
		assert(opcoes.instalar, "indisponível")
		opcoes.instalar()
		mostrarStatus("Módulos em ServerStorage.OlhoDeAnimador")
	end))
	botao(lia, 2, 2, "Ajuda no Output", nil, acao("ajuda", function()
		Api.ajuda()
	end))
	local llimpar = linha(ALTURA + 10)
	botao(llimpar, 1, 1, "LIMPAR TUDO", CORES.vermelho, acao("limpar", function()
		Api.limpar()
		botaoPlay.Text = "Play"
		rotuloQuadro.Text = "Quadro: -"
		if miniGrafico then
			miniGrafico:ClearAllChildren()
		end
	end))
	status = rotulo("Pronto.", 40)

	-----------------------------------------------------------------------
	-- Início
	-----------------------------------------------------------------------
	redesenharEditor()
	pcall(function()
		recarregarRigs()
		if #rigs > 0 and #anims > 0 then
			selecionarAtual()
		else
			atualizarInfo()
		end
	end)
	ajustarCanvas()

	local painel = {}
	function painel.alternar()
		janela.Enabled = not janela.Enabled
		if janela.Enabled then
			pcall(function()
				recarregarRigs()
				if not Api.ctx and #rigs > 0 and #anims > 0 then
					selecionarAtual()
				else
					atualizarInfo()
				end
			end)
		end
		return janela.Enabled
	end
	function painel.aberto()
		return janela.Enabled
	end
	function painel.destruir()
		janela:Destroy()
	end
	painel.janela = janela
	return painel
end

return Interface
