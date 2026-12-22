--[[
	Olho de Animador — Esqueleto do rig

	Lê as juntas do rig (Motor6D no R6/R15 e AnimationConstraint no R15 do
	Rustudio) e calcula onde cada parte fica para uma pose.

	Fórmula de cada junta:  Parte1 = Parte0 * C0 * Transform * C1:Inverse()

	Também cria "cópias estáticas": clones do rig, ancorados, sem scripts,
	sem juntas e sem roupas, que só servem para mostrar uma pose parada.
]]

local Config = require(script.Parent.Config)

local Esqueleto = {}

local function raizDoRig(rig)
	return rig:FindFirstChild("HumanoidRootPart") or rig.PrimaryPart
end

local function yaw(cf)
	local look = cf.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(cf.Position, cf.Position + flat.Unit)
end
Esqueleto.yaw = yaw

function Esqueleto.ler(rig)
	assert(typeof(rig) == "Instance" and rig:IsA("Model"), "Olho de Animador: escolha um rig (Model)")
	local partes = {}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") and not partes[d.Name] then
			partes[d.Name] = d
		end
	end

	-- juntas animáveis
	local juntasPorFilho = {}
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 and d.Part0:IsDescendantOf(rig) and d.Part1:IsDescendantOf(rig) then
			juntasPorFilho[d.Part1.Name] = { p0 = d.Part0.Name, p1 = d.Part1.Name, c0 = d.C0, c1 = d.C1, nome = d.Name }
		elseif d:IsA("AnimationConstraint") and d.Attachment0 and d.Attachment1 then
			local a0, a1 = d.Attachment0, d.Attachment1
			local p0, p1 = a0.Parent, a1.Parent
			if p0 and p1 and p0:IsA("BasePart") and p1:IsA("BasePart") and p0:IsDescendantOf(rig) and p1:IsDescendantOf(rig) then
				if not juntasPorFilho[p1.Name] then
					juntasPorFilho[p1.Name] = { p0 = p0.Name, p1 = p1.Name, c0 = a0.CFrame, c1 = a1.CFrame, nome = d.Name }
				end
			end
		end
	end

	local raiz = raizDoRig(rig)
	assert(raiz, "Olho de Animador: o rig não tem HumanoidRootPart nem PrimaryPart")

	-- ordem: da raiz para as pontas
	local filhosDe = {}
	for _, j in pairs(juntasPorFilho) do
		filhosDe[j.p0] = filhosDe[j.p0] or {}
		table.insert(filhosDe[j.p0], j)
	end
	local juntas = {}
	local noEsqueleto = { [raiz.Name] = true }
	local fila = { raiz.Name }
	while #fila > 0 do
		local atual = table.remove(fila, 1)
		for _, j in ipairs(filhosDe[atual] or {}) do
			if not noEsqueleto[j.p1] then
				noEsqueleto[j.p1] = true
				table.insert(juntas, j)
				table.insert(fila, j.p1)
			end
		end
	end

	-- partes extras (armas soldadas etc.) seguem a parte do esqueleto em que estão presas
	local ligacoes = {}
	local function ligar(a, b)
		if a and b and a:IsDescendantOf(rig) and b:IsDescendantOf(rig) then
			ligacoes[a.Name] = ligacoes[a.Name] or {}
			ligacoes[b.Name] = ligacoes[b.Name] or {}
			table.insert(ligacoes[a.Name], b.Name)
			table.insert(ligacoes[b.Name], a.Name)
		end
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("JointInstance") and not d:IsA("Motor6D") then
			ligar(d.Part0, d.Part1)
		elseif d:IsA("WeldConstraint") then
			ligar(d.Part0, d.Part1)
		end
	end
	local extras = {}
	local visitados = {}
	for nome in pairs(noEsqueleto) do
		visitados[nome] = true
	end
	local filaExtras = {}
	for nome in pairs(noEsqueleto) do
		table.insert(filaExtras, nome)
	end
	while #filaExtras > 0 do
		local atual = table.remove(filaExtras, 1)
		for _, outro in ipairs(ligacoes[atual] or {}) do
			if not visitados[outro] then
				visitados[outro] = true
				local base = extras[atual] and extras[atual].base or atual
				extras[outro] = { base = base, offset = partes[base].CFrame:ToObjectSpace(partes[outro].CFrame) }
				table.insert(filaExtras, outro)
			end
		end
	end
	for nome, parte in pairs(partes) do
		if not visitados[nome] then
			extras[nome] = { base = raiz.Name, offset = raiz.CFrame:ToObjectSpace(parte.CFrame) }
		end
	end

	local tamanhos = {}
	for nome, parte in pairs(partes) do
		tamanhos[nome] = parte.Size
	end

	local tipo = "Outro"
	if partes.UpperTorso then
		tipo = "R15"
	elseif partes.Torso then
		tipo = "R6"
	end

	return {
		rig = rig,
		raiz = raiz.Name,
		raizCF = raiz.CFrame,
		base = yaw(raiz.CFrame),
		juntas = juntas,
		extras = extras,
		tamanhos = tamanhos,
		tipo = tipo,
		altura = raiz.Position.Y,
	}
end

-- Posição no mundo de cada parte, para uma pose, com a raiz em raizCF
function Esqueleto.mundo(esq, pose, raizCF)
	local mundo = { [esq.raiz] = raizCF or esq.raizCF }
	for _, j in ipairs(esq.juntas) do
		local p0 = mundo[j.p0]
		if p0 then
			local t = pose and pose[j.p1] or CFrame.identity
			mundo[j.p1] = p0 * j.c0 * t * j.c1:Inverse()
		end
	end
	for nome, ex in pairs(esq.extras) do
		local base = mundo[ex.base]
		if base then
			mundo[nome] = base * ex.offset
		end
	end
	return mundo
end

-- Mesma pose, mas a raiz vai para outro lugar (mantendo a rotação do rig)
function Esqueleto.raizEm(esq, deslocamento)
	-- deslocamento: Vector3 no espaço "yaw" do rig (X = direita, Y = cima, Z = trás)
	local base = esq.base
	local rotRaiz = base:ToObjectSpace(esq.raizCF)
	return (base * CFrame.new(deslocamento)) * rotRaiz
end

---------------------------------------------------------------------------
-- Pontos acompanhados (mãos, pés, cabeça, tronco)
---------------------------------------------------------------------------
local function ponta(mundo, tamanhos, nome)
	local cf = mundo[nome]
	if not cf then
		return nil
	end
	local s = tamanhos[nome]
	return (cf * CFrame.new(0, -s.Y / 2, 0)).Position
end

local function centro(mundo, nome)
	local cf = mundo[nome]
	return cf and cf.Position or nil
end

function Esqueleto.pontos(esq, mundo)
	local t = esq.tamanhos
	if esq.tipo == "R15" then
		return {
			MaoDireita = centro(mundo, "RightHand") or ponta(mundo, t, "RightLowerArm"),
			MaoEsquerda = centro(mundo, "LeftHand") or ponta(mundo, t, "LeftLowerArm"),
			PeDireito = centro(mundo, "RightFoot") or ponta(mundo, t, "RightLowerLeg"),
			PeEsquerdo = centro(mundo, "LeftFoot") or ponta(mundo, t, "LeftLowerLeg"),
			Cabeca = centro(mundo, "Head"),
			Tronco = centro(mundo, "UpperTorso"),
		}
	end
	return {
		MaoDireita = ponta(mundo, t, "Right Arm"),
		MaoEsquerda = ponta(mundo, t, "Left Arm"),
		PeDireito = ponta(mundo, t, "Right Leg"),
		PeEsquerdo = ponta(mundo, t, "Left Leg"),
		Cabeca = centro(mundo, "Head"),
		Tronco = centro(mundo, "Torso"),
	}
end

-- Ponto mais baixo do pé (para detectar pé escorregando)
function Esqueleto.solaDoPe(esq, mundo, lado)
	if esq.tipo == "R15" then
		local nome = lado == "D" and "RightFoot" or "LeftFoot"
		local cf = mundo[nome]
		if not cf then
			return nil
		end
		return (cf * CFrame.new(0, -esq.tamanhos[nome].Y / 2, 0)).Position
	end
	return ponta(mundo, esq.tamanhos, lado == "D" and "Right Leg" or "Left Leg")
end

---------------------------------------------------------------------------
-- Cópias estáticas
---------------------------------------------------------------------------
local REMOVER = {
	"LuaSourceContainer",
	"Humanoid",
	"AnimationController",
	"Animator",
	"JointInstance",
	"WeldConstraint",
	"Constraint",
	"Clothing",
	"ShirtGraphic",
	"Accessory",
	"BodyColors",
	"ForceField",
	"Sound",
}

function Esqueleto.copiaEstatica(esq, parent, nome)
	local rig = esq.rig
	local arquivavel = rig.Archivable
	rig.Archivable = true
	local modelo = rig:Clone()
	rig.Archivable = arquivavel
	assert(modelo, "Olho de Animador: não consegui clonar o rig")
	for _, d in ipairs(modelo:GetDescendants()) do
		for _, classe in ipairs(REMOVER) do
			if d:IsA(classe) then
				d:Destroy()
				break
			end
		end
	end
	local partes = {}
	for _, d in ipairs(modelo:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			d.Locked = true
			if not partes[d.Name] then
				partes[d.Name] = d
			end
		end
	end
	modelo.Name = nome or (rig.Name .. "_Olho")
	modelo:SetAttribute("OlhoDeAnimador", true)
	modelo.Parent = parent
	return { modelo = modelo, partes = partes }
end

function Esqueleto.posar(copia, esq, pose, raizCF)
	local mundo = Esqueleto.mundo(esq, pose, raizCF)
	local lista, cfs = {}, {}
	for nome, cf in pairs(mundo) do
		local p = copia.partes[nome]
		if p and p.Parent then
			table.insert(lista, p)
			table.insert(cfs, cf)
		end
	end
	local ok = pcall(function()
		workspace:BulkMoveTo(lista, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end)
	if not ok then
		for i, p in ipairs(lista) do
			p.CFrame = cfs[i]
		end
	end
	return mundo
end

function Esqueleto.colorir(copia, cor, transparencia)
	for nome, p in pairs(copia.partes) do
		if nome ~= "HumanoidRootPart" then
			if cor then
				p.Color = cor
				if p:IsA("MeshPart") then
					p.TextureID = ""
				end
				for _, filho in ipairs(p:GetChildren()) do
					if filho:IsA("SpecialMesh") then
						filho.TextureId = ""
					end
				end
			end
			if transparencia then
				p.Transparency = transparencia
				for _, filho in ipairs(p:GetChildren()) do
					if filho:IsA("Decal") then
						filho.Transparency = transparencia
					end
				end
			end
		end
	end
	local hrp = copia.partes.HumanoidRootPart
	if hrp then
		hrp.Transparency = 1
	end
end

-- Altura do topo da cabeça para pôr a placa em cima
function Esqueleto.topo(mundo, esq)
	local cabeca = mundo.Head
	if cabeca then
		return cabeca.Position.Y + esq.tamanhos.Head.Y / 2
	end
	local maior = -math.huge
	for _, cf in pairs(mundo) do
		maior = math.max(maior, cf.Position.Y)
	end
	return maior + 1
end

Esqueleto.Config = Config
return Esqueleto
