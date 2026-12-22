--[[
	Olho de Animador — 3. Curvas estilo CapCut

	Muda como a animação acelera entre dois keyframes (um "trecho") usando
	uma Bezier cúbica com 2 pontos: (x1, y1) e (x2, y2).
	  x = tempo do trecho (0 a 1)   y = quanto do movimento já aconteceu
	y pode passar de 1 (passa do ponto e volta).

	Os ajustes ficam só na cópia de trabalho (clip.curvas). A original nunca
	muda. "Salvar" grava uma NOVA KeyframeSequence a 60 quadros por segundo
	(um keyframe linear por quadro), que funciona em qualquer lugar.
]]

local ServerStorage = game:GetService("ServerStorage")

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)

local Curvas = {}

Curvas.PRONTAS = Config.CurvasProntas

function Curvas.pronta(id)
	for _, c in ipairs(Config.CurvasProntas) do
		if c.id == id or c.nome == id then
			return { c.pontos[1], c.pontos[2], c.pontos[3], c.pontos[4] }, c.nome
		end
	end
	return nil
end

-- Lista de trechos: entre o keyframe i e o i+1
function Curvas.trechos(clip)
	local lista = {}
	for i = 1, #clip.chaves - 1 do
		local t0, t1 = clip.chaves[i], clip.chaves[i + 1]
		table.insert(lista, {
			indice = i,
			t0 = t0,
			t1 = t1,
			texto = string.format("K%d→K%d (Q%d–Q%d)", i, i + 1, Util.quadro(t0), Util.quadro(t1)),
		})
	end
	return lista
end

function Curvas.partes(clip)
	local lista = {}
	for nome in pairs(clip.partes) do
		table.insert(lista, nome)
	end
	table.sort(lista)
	return lista
end

local function normalizar(pontos)
	assert(type(pontos) == "table" and #pontos >= 4, "Olho de Animador: a curva precisa de 4 números {x1, y1, x2, y2}")
	return {
		Util.clamp(tonumber(pontos[1]) or 0, 0, 1),
		Util.clamp(tonumber(pontos[2]) or 0, -1, 2),
		Util.clamp(tonumber(pontos[3]) or 1, 0, 1),
		Util.clamp(tonumber(pontos[4]) or 1, -1, 2),
	}
end

--[[
	Aplica uma curva.
	trecho: número do trecho (1 = entre K1 e K2)
	parte: nome da parte (ex.: "Right Arm") ou "*" para o corpo todo
	pontos: {x1, y1, x2, y2} ou o id de uma curva pronta ("suave", "estalo"...)
]]
function Curvas.aplicar(clip, trecho, parte, pontos)
	if type(pontos) == "string" then
		local p = Curvas.pronta(pontos)
		assert(p, "Olho de Animador: curva pronta desconhecida: " .. pontos)
		pontos = p
	end
	pontos = normalizar(pontos)
	parte = parte or "*"
	assert(clip.chaves[trecho] and clip.chaves[trecho + 1], "Olho de Animador: trecho inválido")
	for i = #clip.curvas, 1, -1 do
		local c = clip.curvas[i]
		if c.trecho == trecho and (c.parte == parte or parte == "*") then
			table.remove(clip.curvas, i)
		end
	end
	table.insert(clip.curvas, { trecho = trecho, parte = parte, pontos = pontos })
	print(string.format(
		"[Olho de Animador] Curva (%.2f, %.2f, %.2f, %.2f) aplicada no trecho K%d→K%d em %s (só na cópia de trabalho)",
		pontos[1], pontos[2], pontos[3], pontos[4], trecho, trecho + 1, parte == "*" and "corpo todo" or parte
	))
	return pontos
end

function Curvas.remover(clip, trecho, parte)
	for i = #clip.curvas, 1, -1 do
		local c = clip.curvas[i]
		if c.trecho == trecho and (parte == nil or c.parte == parte) then
			table.remove(clip.curvas, i)
		end
	end
end

function Curvas.listar(clip)
	local linhas = {}
	for _, c in ipairs(clip.curvas) do
		table.insert(linhas, string.format("K%d→K%d %s: (%.2f, %.2f, %.2f, %.2f)", c.trecho, c.trecho + 1, c.parte == "*" and "corpo todo" or c.parte, c.pontos[1], c.pontos[2], c.pontos[3], c.pontos[4]))
	end
	return linhas
end

---------------------------------------------------------------------------
-- Salvar em 60 quadros por segundo
---------------------------------------------------------------------------
local function pastaDoRig(nomeRig)
	local saves = ServerStorage:FindFirstChild("RBX_ANIMSAVES")
	if not saves then
		saves = Instance.new("Model")
		saves.Name = "RBX_ANIMSAVES"
		saves.Parent = ServerStorage
	end
	local pasta = saves:FindFirstChild(nomeRig)
	if not pasta then
		pasta = Instance.new("Model")
		pasta.Name = nomeRig
		pasta.Parent = saves
	end
	return pasta
end

--[[
	Grava o resultado (com as curvas) como uma NOVA KeyframeSequence em
	ServerStorage.RBX_ANIMSAVES.<rig>, com um keyframe por quadro (60 fps).
	Retorna a nova KeyframeSequence.
]]
function Curvas.salvar(ctx, nome)
	local clip, esq = ctx.clip, ctx.esq
	local fps = Config.FPSSaida
	local ks = Instance.new("KeyframeSequence")
	ks.Name = nome or (clip.nome .. Config.SufixoSalvo)
	pcall(function()
		ks.Loop = clip.loop == true
	end)
	pcall(function()
		if clip.prioridade then
			ks.Priority = clip.prioridade
		end
	end)

	-- hierarquia de poses igual à do esqueleto
	local filhosDe = {}
	for _, j in ipairs(esq.juntas) do
		filhosDe[j.p0] = filhosDe[j.p0] or {}
		table.insert(filhosDe[j.p0], j.p1)
	end

	local total = math.max(1, math.ceil(clip.duracao * fps - 1e-6))
	for q = 0, total do
		local t = math.min(q / fps, clip.duracao)
		local pose = Leitor.poseEm(clip, t)
		local kf = Instance.new("Keyframe")
		kf.Time = t
		local function criar(nomeParte, parent)
			local p = Instance.new("Pose")
			p.Name = nomeParte
			p.CFrame = pose[nomeParte] or CFrame.identity
			p.EasingStyle = Enum.PoseEasingStyle.Linear
			p.EasingDirection = Enum.PoseEasingDirection.In
			p.Weight = (pose[nomeParte] ~= nil) and 1 or 0
			p.Parent = parent
			for _, filho in ipairs(filhosDe[nomeParte] or {}) do
				criar(filho, p)
			end
		end
		criar(esq.raiz, kf)
		kf.Parent = ks
	end

	-- marcadores da original
	for _, m in ipairs(clip.marcadores) do
		local alvoQ = Util.round(m.tempo * fps)
		for _, kf in ipairs(ks:GetChildren()) do
			if kf:IsA("Keyframe") and Util.round(kf.Time * fps) == alvoQ then
				local ok = pcall(function()
					local marker = Instance.new("KeyframeMarker")
					marker.Name = m.nome
					marker.Value = m.valor or ""
					kf:AddMarker(marker)
				end)
				if not ok then
					kf.Name = m.nome
				end
				break
			end
		end
	end

	ks:SetAttribute("OlhoDeAnimador_Origem", clip.origem and clip.origem:GetFullName() or clip.nome)
	ks:SetAttribute("OlhoDeAnimador_Curvas", table.concat(Curvas.listar(clip), " | "))
	ks.Parent = pastaDoRig(esq.rig.Name)
	print(string.format("[Olho de Animador] Salvo: %s (%d keyframes, %d fps). A original não foi mudada.", ks:GetFullName(), total + 1, fps))
	return ks
end

---------------------------------------------------------------------------
-- Desenho 3D da curva (para a IA ver nos prints)
---------------------------------------------------------------------------
function Curvas.desenhar3D(ctx, pontos, legenda)
	Cena3D.apagar("Curva")
	local pasta = Cena3D.pasta("Curva")
	local esq = ctx.esq
	local rot = esq.base - esq.base.Position
	local centro = Esqueleto.raizEm(esq, Vector3.new(Config.LadoComparar + 7, 2, 0)).Position
	local W, H = 6, 6.5
	local placa = Cena3D.peca(pasta, {
		Name = "QuadroCurva",
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.fromRGB(18, 18, 22),
		Size = Vector3.new(W, H, 0.05),
		CFrame = CFrame.new(centro) * rot,
	})
	Cena3D.superficies(placa, function(sg)
		local pw, ph = W * 40, H * 40
		local fundo = Instance.new("Frame")
		fundo.Size = UDim2.fromScale(1, 1)
		fundo.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
		fundo.BorderSizePixel = 0
		fundo.Parent = sg
		local m = 24
		local gw, gh = pw - 2 * m, ph - 2 * m - 30
		-- y de -0.5 a 1.5 para caber "passa do ponto"
		local function px(x)
			return m + x * gw
		end
		local function py(y)
			return m + 30 + gh - ((y + 0.5) / 2) * gh
		end
		Cena3D.texto2D(fundo, m, 4, gw, 24, legenda or "Curva", nil, 18)
		Cena3D.linha2D(fundo, px(0), py(0), px(1), py(0), 2, Color3.fromRGB(120, 120, 130))
		Cena3D.linha2D(fundo, px(0), py(1), px(1), py(1), 1, Color3.fromRGB(80, 80, 90))
		Cena3D.linha2D(fundo, px(0), py(-0.5), px(0), py(1.5), 2, Color3.fromRGB(120, 120, 130))
		Cena3D.linha2D(fundo, px(0), py(0), px(pontos[1]), py(pontos[2]), 2, Config.Cores.Ponto1)
		Cena3D.linha2D(fundo, px(1), py(1), px(pontos[3]), py(pontos[4]), 2, Config.Cores.Ponto2)
		local ax, ay
		for i = 0, 40 do
			local x = i / 40
			local y = Util.bezier(pontos[1], pontos[2], pontos[3], pontos[4], x)
			if ax then
				Cena3D.linha2D(fundo, px(ax), py(ay), px(x), py(y), 4, Config.Cores.Curva)
			end
			ax, ay = x, y
		end
		for i, cor in ipairs({ Config.Cores.Ponto1, Config.Cores.Ponto2 }) do
			local d = Instance.new("Frame")
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Size = UDim2.fromOffset(16, 16)
			d.Position = UDim2.fromOffset(px(pontos[i * 2 - 1]), py(pontos[i * 2]))
			d.BackgroundColor3 = cor
			d.BorderSizePixel = 0
			d.ZIndex = 5
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0.5, 0)
			c.Parent = d
			d.Parent = fundo
		end
		Cena3D.texto2D(fundo, m, ph - 26, gw, 22, string.format("(%.2f, %.2f)  (%.2f, %.2f)", pontos[1], pontos[2], pontos[3], pontos[4]), nil, 16)
	end)
	return placa
end

return Curvas
