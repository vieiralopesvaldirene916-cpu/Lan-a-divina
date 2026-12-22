--[[
	Olho de Animador — Peças 3D (placas, pontos, linhas, gráficos)

	Tudo fica em Workspace.OlhoDeAnimador. O botão "Limpar" apaga essa pasta.
	Os textos usam SurfaceGui em placas (os prints do Rustudio mostram
	SurfaceGui; BillboardGui não aparece nos prints).
]]

local Config = require(script.Parent.Config)

local Cena3D = {}

local PPS = 40 -- pixels por stud nas placas

function Cena3D.raiz()
	local pasta = workspace:FindFirstChild(Config.PastaWorkspace)
	if not pasta then
		pasta = Instance.new("Folder")
		pasta.Name = Config.PastaWorkspace
		pasta:SetAttribute("OlhoDeAnimador", true)
		pasta.Parent = workspace
	end
	return pasta
end

function Cena3D.pasta(nome)
	local raiz = Cena3D.raiz()
	local pasta = raiz:FindFirstChild(nome)
	if not pasta then
		pasta = Instance.new("Folder")
		pasta.Name = nome
		pasta.Parent = raiz
	end
	return pasta
end

-- Apaga uma subpasta (ou tudo, sem argumento)
function Cena3D.apagar(nome)
	local raiz = workspace:FindFirstChild(Config.PastaWorkspace)
	if not raiz then
		return
	end
	if nome then
		local p = raiz:FindFirstChild(nome)
		if p then
			p:Destroy()
		end
	else
		raiz:Destroy()
	end
end

-- Tamanho de letra que cabe na placa (sem quebrar linha)
local function medirTexto(texto, larguraPx, alturaPx)
	local linhas, maior = 0, 1
	for linha in string.gmatch(texto .. "\n", "(.-)\n") do
		linhas = linhas + 1
		maior = math.max(maior, utf8.len(linha) or #linha)
	end
	linhas = math.max(linhas, 1)
	return math.max(8, math.floor(math.min(alturaPx / (linhas * 1.25), larguraPx / (maior * 0.6))))
end
Cena3D.medirTexto = medirTexto

local function peca(parent, props, classe)
	local p = Instance.new(classe or "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Locked = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end
Cena3D.peca = peca

function Cena3D.bola(parent, pos, raio, cor)
	return peca(parent, {
		Name = "Ponto",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = cor,
		Size = Vector3.one * raio * 2,
		CFrame = CFrame.new(pos),
	})
end

function Cena3D.linha(parent, a, b, espessura, cor)
	local d = (b - a).Magnitude
	if d < 1e-3 then
		return nil
	end
	return peca(parent, {
		Name = "Linha",
		Material = Enum.Material.Neon,
		Color = cor,
		Size = Vector3.new(espessura, espessura, d),
		CFrame = CFrame.lookAt((a + b) / 2, b),
	})
end

function Cena3D.ladrilho(parent, cf, tamanho, cor)
	return peca(parent, {
		Name = "Piso",
		Material = Enum.Material.SmoothPlastic,
		Color = cor,
		Size = Vector3.new(tamanho, 0.2, tamanho),
		CFrame = cf,
	})
end

-- Superfície com interface nas duas faces (frente e costas)
local function superficies(parte, construir)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "Face" .. face.Name
		sg.Face = face
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = PPS
		sg.LightInfluence = 0
		sg.Adornee = parte
		sg.Parent = parte
		construir(sg)
	end
end
Cena3D.superficies = superficies

--[[
	Placa com texto, virada para a frente do rig (e legível de costas também).
	cf: posição/rotação do centro da placa.
]]
function Cena3D.placa(parent, cf, largura, altura, texto, corFundo, corTexto, nome)
	local parte = peca(parent, {
		Name = nome or "Placa",
		Material = Enum.Material.SmoothPlastic,
		Color = corFundo or Config.Cores.Placa,
		Size = Vector3.new(largura, altura, 0.05),
		CFrame = cf,
	})
	local tamanhoTexto = medirTexto(texto, largura * PPS - 8, altura * PPS - 4)
	superficies(parte, function(sg)
		local fundo = Instance.new("Frame")
		fundo.Size = UDim2.fromScale(1, 1)
		fundo.BackgroundColor3 = corFundo or Config.Cores.Placa
		fundo.BorderSizePixel = 0
		fundo.Parent = sg
		local label = Instance.new("TextLabel")
		label.Name = "Texto"
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, -8, 1, -4)
		label.Position = UDim2.fromOffset(4, 2)
		label.Font = Enum.Font.GothamBold
		label.TextSize = tamanhoTexto
		label.TextColor3 = corTexto or Config.Cores.TextoClaro
		label.Text = texto
		label.TextWrapped = true
		label.Parent = fundo
	end)
	return parte
end

-- Troca o texto (e, se quiser, as cores) de uma placa
function Cena3D.mudarTexto(placa, texto, corFundo, corTexto)
	if not placa then
		return
	end
	local tamanho = medirTexto(texto, placa.Size.X * PPS - 8, placa.Size.Y * PPS - 4)
	if corFundo then
		placa.Color = corFundo
	end
	for _, sg in ipairs(placa:GetChildren()) do
		if sg:IsA("SurfaceGui") then
			local label = sg:FindFirstChild("Texto", true)
			if label then
				label.Text = texto
				label.TextSize = tamanho
				if corTexto then
					label.TextColor3 = corTexto
				end
				if corFundo and label.Parent:IsA("Frame") then
					label.Parent.BackgroundColor3 = corFundo
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Desenho de gráfico em uma interface (usado em 3D e no painel)
---------------------------------------------------------------------------
-- Linha 2D entre dois pontos (em pixels) dentro de um Frame
function Cena3D.linha2D(parent, x1, y1, x2, y2, espessura, cor, z)
	local dx, dy = x2 - x1, y2 - y1
	local comp = math.sqrt(dx * dx + dy * dy)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = cor
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(math.max(1, comp + 1), espessura)
	f.Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2)
	f.Rotation = math.deg(math.atan2(dy, dx))
	f.ZIndex = z or 2
	f.Parent = parent
	return f
end

function Cena3D.texto2D(parent, x, y, w, h, texto, cor, tamanho, alinhar)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.Font = Enum.Font.GothamBold
	l.TextSize = tamanho or 14
	l.TextColor3 = cor or Config.Cores.TextoClaro
	l.Text = texto
	l.TextXAlignment = alinhar or Enum.TextXAlignment.Left
	l.ZIndex = 3
	l.Parent = parent
	return l
end

--[[
	Desenha o gráfico de velocidade dentro de `alvo` (Frame/SurfaceGui) com
	largura W e altura H em pixels.
	dados = Velocidade.calcular(...)
]]
function Cena3D.desenharGrafico(alvo, dados, W, H, tamanhoTexto)
	tamanhoTexto = tamanhoTexto or 14
	local fundo = Instance.new("Frame")
	fundo.Name = "Grafico"
	fundo.Size = UDim2.fromOffset(W, H)
	fundo.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	fundo.BorderSizePixel = 0
	fundo.Parent = alvo

	local margemE, margemD, margemC, margemB = tamanhoTexto * 3, tamanhoTexto, tamanhoTexto * 2.2, tamanhoTexto * 2.2
	local gw, gh = W - margemE - margemD, H - margemC - margemB
	local n = dados.n
	local maxV = 1
	for _, m in ipairs(dados.membros) do
		maxV = math.max(maxV, m.max)
	end
	maxV = math.ceil(maxV / 5) * 5

	local function px(q)
		return margemE + (n > 0 and (q / n) * gw or 0)
	end
	local function py(v)
		return margemC + gh - (v / maxV) * gh
	end

	-- eixos e grade
	Cena3D.linha2D(fundo, margemE, margemC + gh, margemE + gw, margemC + gh, 2, Color3.fromRGB(200, 200, 200))
	Cena3D.linha2D(fundo, margemE, margemC, margemE, margemC + gh, 2, Color3.fromRGB(200, 200, 200))
	for i = 1, 4 do
		local v = maxV * i / 4
		Cena3D.linha2D(fundo, margemE, py(v), margemE + gw, py(v), 1, Color3.fromRGB(60, 60, 70), 1)
		Cena3D.texto2D(fundo, 0, py(v) - tamanhoTexto / 2, margemE - 4, tamanhoTexto, tostring(math.floor(v)), nil, tamanhoTexto * 0.8, Enum.TextXAlignment.Right)
	end
	local passoQ = math.max(1, math.floor(n / 6 / 5 + 0.5) * 5)
	for q = 0, n, passoQ do
		Cena3D.texto2D(fundo, px(q) - 20, margemC + gh + 2, 40, tamanhoTexto, "Q" .. q, nil, tamanhoTexto * 0.8, Enum.TextXAlignment.Center)
	end

	-- quadro de impacto
	if dados.impacto then
		local x = px(dados.impacto)
		Cena3D.linha2D(fundo, x, margemC, x, margemC + gh, 3, Config.Cores.Impacto, 4)
		Cena3D.texto2D(fundo, x + 4, margemC, 160, tamanhoTexto, "IMPACTO Q" .. dados.impacto, Config.Cores.Impacto, tamanhoTexto)
	end

	-- curvas de cada membro
	for _, m in ipairs(dados.membros) do
		local vel = m.vel
		local passo = math.max(1, math.floor(#vel / 90))
		local ultimoX, ultimoY
		for i = 1, #vel, passo do
			local x, y = px(i - 1), py(vel[i])
			if ultimoX then
				Cena3D.linha2D(fundo, ultimoX, ultimoY, x, y, 2, m.cor, 3)
			end
			ultimoX, ultimoY = x, y
		end
	end

	-- título e legenda
	Cena3D.texto2D(fundo, margemE, 2, gw, tamanhoTexto, "Velocidade (studs/s) por quadro — " .. (dados.nome or ""), nil, tamanhoTexto)
	local x = margemE
	for _, m in ipairs(dados.membros) do
		local largura = (#m.nome + 2) * tamanhoTexto * 0.55
		Cena3D.linha2D(fundo, x, H - tamanhoTexto * 0.6, x + tamanhoTexto, H - tamanhoTexto * 0.6, 4, m.cor, 3)
		Cena3D.texto2D(fundo, x + tamanhoTexto * 1.2, H - tamanhoTexto * 1.15, largura, tamanhoTexto, m.nome, m.cor, tamanhoTexto * 0.85)
		x = x + tamanhoTexto * 1.4 + largura
	end
	return fundo
end

return Cena3D
