--[[
	Olho de Animador — Leitor de animações

	Lê KeyframeSequence e CurveAnimation de ServerStorage.RBX_ANIMSAVES.<rig>.
	A animação original NUNCA é alterada: o leitor trabalha numa cópia
	(Clone) guardada só na memória.

	Um "clip" é uma tabela com:
	  nome, tipo, origem (a original, só para referência), copia,
	  duracao, loop, prioridade, chaves (tempos dos keyframes),
	  marcadores { {nome, tempo} }, partes { [nomeDaParte] = trilha },
	  curvas (ajustes do editor de curvas; ver Curvas.lua)
]]

local ServerStorage = game:GetService("ServerStorage")

local Util = require(script.Parent.Util)

local Leitor = {}

---------------------------------------------------------------------------
-- Onde ficam as animações
---------------------------------------------------------------------------
function Leitor.pastaSaves()
	return ServerStorage:FindFirstChild("RBX_ANIMSAVES")
end

local function ehAnimacao(inst)
	return inst:IsA("KeyframeSequence") or inst:IsA("CurveAnimation")
end
Leitor.ehAnimacao = ehAnimacao

local function ehRig(model)
	if not model:IsA("Model") then
		return false
	end
	return model:FindFirstChildOfClass("Humanoid") ~= nil or model:FindFirstChildOfClass("AnimationController") ~= nil
end
Leitor.ehRig = ehRig

-- Rigs no Workspace (primeiro os que têm animações salvas)
function Leitor.listarRigs()
	local saves = Leitor.pastaSaves()
	local comSaves, semSaves = {}, {}
	for _, d in ipairs(workspace:GetDescendants()) do
		if ehRig(d) and not d:FindFirstAncestor("OlhoDeAnimador") then
			if saves and saves:FindFirstChild(d.Name) then
				table.insert(comSaves, d)
			else
				table.insert(semSaves, d)
			end
		end
	end
	for _, r in ipairs(semSaves) do
		table.insert(comSaves, r)
	end
	return comSaves
end

-- Animações salvas para um rig (por nome ou Model)
function Leitor.listarAnimacoes(rig)
	local nome = typeof(rig) == "Instance" and rig.Name or rig
	local saves = Leitor.pastaSaves()
	local lista = {}
	local pasta = saves and saves:FindFirstChild(nome)
	if pasta then
		for _, a in ipairs(pasta:GetDescendants()) do
			if ehAnimacao(a) then
				table.insert(lista, a)
			end
		end
	end
	table.sort(lista, function(a, b)
		return a.Name < b.Name
	end)
	return lista
end

-- Todas as animações salvas (de todos os rigs)
function Leitor.listarTodas()
	local saves = Leitor.pastaSaves()
	local lista = {}
	if saves then
		for _, a in ipairs(saves:GetDescendants()) do
			if ehAnimacao(a) then
				table.insert(lista, a)
			end
		end
	end
	return lista
end

---------------------------------------------------------------------------
-- KeyframeSequence
---------------------------------------------------------------------------
local function lerKeyframeSequence(ks, clip)
	local keyframes = ks:GetKeyframes()
	table.sort(keyframes, function(a, b)
		return a.Time < b.Time
	end)
	local tempos = {}
	local trilhasTodas = {} -- incluindo poses com peso 0
	for _, kf in ipairs(keyframes) do
		table.insert(tempos, kf.Time)
		for _, pose in ipairs(kf:GetDescendants()) do
			if pose:IsA("Pose") then
				local lista = trilhasTodas[pose.Name]
				if not lista then
					lista = {}
					trilhasTodas[pose.Name] = lista
				end
				table.insert(lista, {
					t = kf.Time,
					cf = pose.CFrame,
					estilo = pose.EasingStyle,
					direcao = pose.EasingDirection,
					peso = pose.Weight,
				})
			end
		end
		local ok, marcadores = pcall(function()
			return kf:GetMarkers()
		end)
		if ok and marcadores then
			for _, m in ipairs(marcadores) do
				table.insert(clip.marcadores, { nome = m.Name, valor = m.Value, tempo = kf.Time })
			end
		end
		if kf.Name ~= "Keyframe" and kf.Name ~= "" then
			-- keyframes com nome também funcionam como marcador
			table.insert(clip.marcadores, { nome = kf.Name, valor = "", tempo = kf.Time })
		end
	end
	for nome, lista in pairs(trilhasTodas) do
		-- Poses com peso 0 são apenas "suporte" da hierarquia (não foram animadas)
		local chaves = {}
		for _, k in ipairs(lista) do
			if k.peso ~= 0 then
				table.insert(chaves, k)
			end
		end
		if #chaves == 0 then
			chaves = lista
		end
		clip.partes[nome] = { tipo = "chaves", chaves = chaves }
	end
	clip.chaves = tempos
	clip.duracao = #tempos > 0 and tempos[#tempos] or 0
	clip.loop = ks.Loop
	clip.prioridade = ks.Priority
end

local function avaliarChaves(trilha, t)
	local ch = trilha.chaves
	local n = #ch
	if n == 0 then
		return CFrame.identity
	end
	if t <= ch[1].t then
		return ch[1].cf
	end
	if t >= ch[n].t then
		return ch[n].cf
	end
	-- busca binária
	local lo, hi = 1, n
	while hi - lo > 1 do
		local mid = math.floor((lo + hi) / 2)
		if ch[mid].t <= t then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = ch[lo], ch[hi]
	local span = b.t - a.t
	if span <= 1e-6 then
		return b.cf
	end
	local alpha = (t - a.t) / span
	-- a suavização do pose de partida vale até o próximo
	local e = Util.suavizar(alpha, a.estilo, a.direcao)
	return Util.lerpCF(a.cf, b.cf, e)
end

---------------------------------------------------------------------------
-- CurveAnimation
---------------------------------------------------------------------------
local function chavesDeCurva(floatCurve, set)
	if not floatCurve then
		return
	end
	local ok, chaves = pcall(function()
		return floatCurve:GetKeys()
	end)
	if ok and chaves then
		for _, k in ipairs(chaves) do
			set[math.floor(k.Time * 10000 + 0.5) / 10000] = true
		end
	end
end

local function filhoCanal(curva, eixo)
	-- Vector3Curve / EulerRotationCurve têm métodos X(), Y(), Z()
	local ok, fc = pcall(function()
		return curva[eixo](curva)
	end)
	if ok and fc then
		return fc
	end
	return curva:FindFirstChild(eixo)
end

local function lerCurveAnimation(anim, clip)
	local temposSet = {}
	local function visitar(pasta)
		for _, filho in ipairs(pasta:GetChildren()) do
			if filho:IsA("Folder") then
				local pos, rot
				for _, c in ipairs(filho:GetChildren()) do
					if c:IsA("Vector3Curve") then
						pos = c
					elseif c:IsA("EulerRotationCurve") or c:IsA("RotationCurve") then
						rot = c
					end
				end
				if pos or rot then
					local trilha = { tipo = "curva", pos = pos, rot = rot }
					if pos then
						trilha.px, trilha.py, trilha.pz = filhoCanal(pos, "X"), filhoCanal(pos, "Y"), filhoCanal(pos, "Z")
						chavesDeCurva(trilha.px, temposSet)
						chavesDeCurva(trilha.py, temposSet)
						chavesDeCurva(trilha.pz, temposSet)
					end
					if rot and rot:IsA("EulerRotationCurve") then
						trilha.rx, trilha.ry, trilha.rz = filhoCanal(rot, "X"), filhoCanal(rot, "Y"), filhoCanal(rot, "Z")
						chavesDeCurva(trilha.rx, temposSet)
						chavesDeCurva(trilha.ry, temposSet)
						chavesDeCurva(trilha.rz, temposSet)
					elseif rot then
						local ok, chaves = pcall(function()
							return rot:GetKeys()
						end)
						if ok and chaves then
							for _, k in ipairs(chaves) do
								temposSet[math.floor(k.Time * 10000 + 0.5) / 10000] = true
							end
						end
					end
					clip.partes[filho.Name] = trilha
				end
				visitar(filho)
			elseif filho:IsA("MarkerCurve") then
				local ok, marcas = pcall(function()
					return filho:GetMarkers()
				end)
				if ok and type(marcas) == "table" then
					for _, m in ipairs(marcas) do
						local tempo = m.Time or m.time
						local valor = m.Value or m.Marker or m.value
						if tempo then
							table.insert(clip.marcadores, { nome = filho.Name, valor = tostring(valor or ""), tempo = tempo })
						end
					end
				end
			end
		end
	end
	visitar(anim)
	local tempos = {}
	for t in pairs(temposSet) do
		table.insert(tempos, t)
	end
	table.sort(tempos)
	clip.chaves = tempos
	clip.duracao = #tempos > 0 and tempos[#tempos] or 0
	clip.loop = anim.Loop
	clip.prioridade = anim.Priority
end

local function valorCanal(fc, t)
	if not fc then
		return 0
	end
	local ok, v = pcall(function()
		return fc:GetValueAtTime(t)
	end)
	if ok and type(v) == "number" then
		return v
	end
	return 0
end

local function avaliarCurva(trilha, t)
	local pos = Vector3.zero
	if trilha.pos then
		pos = Vector3.new(valorCanal(trilha.px, t), valorCanal(trilha.py, t), valorCanal(trilha.pz, t))
	end
	local rot = CFrame.identity
	if trilha.rot then
		local ok, cf = pcall(function()
			return trilha.rot:GetRotationAtTime(t)
		end)
		if not (ok and typeof(cf) == "CFrame") and trilha.rot:IsA("RotationCurve") then
			ok, cf = pcall(function()
				return trilha.rot:GetValueAtTime(t)
			end)
		end
		if ok and typeof(cf) == "CFrame" then
			rot = cf.Rotation
		elseif trilha.rx then
			local ordem = trilha.rot.RotationOrder or Enum.RotationOrder.XYZ
			rot = CFrame.fromEulerAngles(valorCanal(trilha.rx, t), valorCanal(trilha.ry, t), valorCanal(trilha.rz, t), ordem)
		end
	end
	return CFrame.new(pos) * rot
end

---------------------------------------------------------------------------
-- API pública
---------------------------------------------------------------------------
function Leitor.carregar(anim)
	assert(typeof(anim) == "Instance" and ehAnimacao(anim), "Olho de Animador: escolha uma KeyframeSequence ou CurveAnimation")
	local copia = anim:Clone() -- trabalha sempre numa cópia
	local clip = {
		nome = anim.Name,
		tipo = anim.ClassName,
		origem = anim,
		copia = copia,
		partes = {},
		marcadores = {},
		chaves = {},
		curvas = {},
		duracao = 0,
	}
	if anim:IsA("KeyframeSequence") then
		lerKeyframeSequence(copia, clip)
	else
		lerCurveAnimation(copia, clip)
	end
	return clip
end

-- Pose "pura" (sem os ajustes de curva): { [nomeDaParte] = CFrame (Transform) }
function Leitor.poseBruta(clip, t)
	local pose = {}
	for nome, trilha in pairs(clip.partes) do
		if trilha.tipo == "chaves" then
			pose[nome] = avaliarChaves(trilha, t)
		else
			pose[nome] = avaliarCurva(trilha, t)
		end
	end
	return pose
end

-- Pose final no tempo t (com os ajustes feitos no editor de curvas)
function Leitor.poseEm(clip, t)
	t = Util.clamp(t, 0, clip.duracao)
	local pose = Leitor.poseBruta(clip, t)
	if #clip.curvas == 0 then
		return pose
	end
	-- primeiro as curvas do corpo todo ("*"), depois as de um membro só
	for passo = 1, 2 do
		for _, ajuste in ipairs(clip.curvas) do
			local doCorpo = ajuste.parte == "*"
			if (passo == 1 and doCorpo) or (passo == 2 and not doCorpo) then
				local t0, t1 = clip.chaves[ajuste.trecho], clip.chaves[ajuste.trecho + 1]
				if t0 and t1 and t1 > t0 and t >= t0 and t <= t1 then
					local alpha = (t - t0) / (t1 - t0)
					local p = ajuste.pontos
					local e = Util.bezier(p[1], p[2], p[3], p[4], alpha)
					local a = Leitor.poseBruta(clip, t0)
					local b = Leitor.poseBruta(clip, t1)
					for nome in pairs(clip.partes) do
						if doCorpo or nome == ajuste.parte then
							pose[nome] = Util.lerpCF(a[nome] or CFrame.identity, b[nome] or CFrame.identity, e)
						end
					end
				end
			end
		end
	end
	return pose
end

-- O quadro q é um keyframe?
function Leitor.ehKeyframe(clip, q, fps)
	for _, t in ipairs(clip.chaves) do
		if Util.quadro(t, fps) == q then
			return true
		end
	end
	return false
end

function Leitor.totalQuadros(clip, fps)
	return Util.quadro(clip.duracao, fps)
end

function Leitor.resumo(clip, fps)
	return string.format(
		"%s (%s) | %.2fs | %d quadros @%dfps | %d keyframes | %d partes animadas",
		clip.nome,
		clip.tipo,
		clip.duracao,
		Leitor.totalQuadros(clip, fps),
		fps,
		#clip.chaves,
		(function()
			local n = 0
			for _ in pairs(clip.partes) do
				n = n + 1
			end
			return n
		end)()
	)
end

return Leitor
