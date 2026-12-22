--[[
	Olho de Animador — 8. Relatório em texto (Output)

	• Tempo de preparação, golpe e volta
	• Velocidade máxima de cada membro
	• Quadros parados
	• Avisos:
	    velocidade quase constante, falta de preparação, falta de pausa no
	    impacto, todos os membros parando no mesmo quadro, pé escorregando no
	    chão, membro atravessando o torso

	Também cria uma placa 3D curta com os avisos (para a IA ver nos prints).
]]

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Leitor = require(script.Parent.Leitor)
local Esqueleto = require(script.Parent.Esqueleto)
local Cena3D = require(script.Parent.Cena3D)
local Velocidade = require(script.Parent.Velocidade)

local Relatorio = {}

local L = Config.Limites

---------------------------------------------------------------------------
-- Fases do golpe
---------------------------------------------------------------------------
local function fases(dados)
	local m = dados.principal
	local n = dados.n
	if not m or not dados.impacto then
		return nil
	end
	local pico = dados.pico
	local limite = m.max * L.InicioGolpe
	local inicio = pico
	while inicio > 0 and m.vel[inicio] >= limite do -- vel[inicio] = quadro inicio-1
		inicio = inicio - 1
	end
	local impacto = math.max(dados.impacto, inicio)
	return {
		inicioGolpe = inicio,
		impacto = impacto,
		fim = n,
		preparacao = inicio / dados.fps,
		golpe = (impacto - inicio) / dados.fps,
		volta = (n - impacto) / dados.fps,
	}
end
Relatorio.fases = fases

---------------------------------------------------------------------------
-- Análise completa (retorna uma tabela; não imprime)
---------------------------------------------------------------------------
function Relatorio.analisar(ctx, dados)
	dados = dados or Velocidade.calcular(ctx)
	local amostra = dados.amostra
	local fps, n = dados.fps, dados.n
	local esq = ctx.esq
	local avisos = {}
	local function avisar(texto)
		table.insert(avisos, texto)
	end

	local f = fases(dados)

	-- quadros parados (todos os membros quase sem movimento)
	local parados = {}
	for q = 0, n do
		local todos = true
		for _, m in ipairs(dados.membros) do
			if m.vel[q + 1] > L.Parado then
				todos = false
				break
			end
		end
		if todos then
			table.insert(parados, q)
		end
	end

	if not f then
		avisar("Nenhum movimento forte de mão ou pé encontrado: não deu para achar o golpe/impacto.")
	else
		local m = dados.principal
		-- 1. velocidade quase constante
		-- só os quadros do meio do golpe (sem o começo e sem o quadro do impacto)
		local de, ate = f.inicioGolpe + 2, f.impacto
		if ate - de + 1 >= 3 then
			local media = Util.media(m.vel, de, ate)
			local variacao = media > 0 and Util.desvio(m.vel, de, ate) / media or 0
			if variacao < L.VariacaoConstante then
				avisar(string.format("Velocidade quase constante no golpe da %s (variação %.0f%%): parece linear, sem aceleração. Experimente a curva \"Entrada\" ou \"Segura e estala\".", string.lower(m.nome), variacao * 100))
			end
		end
		for _, outro in ipairs(dados.membros) do
			if outro ~= m and outro.max >= L.MovendoMinimo then
				local movendo = {}
				for i, v in ipairs(outro.vel) do
					if v > L.Parado then
						table.insert(movendo, v)
					end
				end
				if #movendo >= 6 then
					local media = Util.media(movendo)
					if media > 0 and Util.desvio(movendo) / media < L.VariacaoConstante * 0.75 then
						avisar(string.format("%s se move com velocidade quase constante (robótico).", outro.nome))
					end
				end
			end
		end

		-- 2. falta de preparação
		local direcaoGolpe = m.pos[f.impacto + 1] - m.pos[f.inicioGolpe + 1]
		local recuo = 0
		if direcaoGolpe.Magnitude > 1e-3 then
			local d = direcaoGolpe.Unit
			for q = 0, f.inicioGolpe do
				local desloc = (m.pos[q + 1] - m.pos[f.inicioGolpe + 1]):Dot(d)
				-- posição antes do golpe que está "à frente" = o membro recuou até o início do golpe
				recuo = math.max(recuo, desloc)
			end
		end
		f.recuo = recuo
		if f.preparacao < L.PreparacaoMinima then
			avisar(string.format("Falta de preparação: só %.2fs antes do golpe (Q0–Q%d). Recue o membro uns quadros antes de golpear.", f.preparacao, f.inicioGolpe))
		elseif recuo < 0.1 then
			avisar(string.format("Falta de preparação: a %s não recua antes do golpe (antecipação). Puxe para trás antes de ir para a frente.", string.lower(m.nome)))
		end

		-- 3. falta de pausa no impacto
		local janela = math.floor(L.PausaImpactoJanela * fps)
		local quaseParado = 0
		for q = f.impacto, math.min(n, f.impacto + janela) do
			if m.vel[q + 1] < m.max * L.PausaImpactoFracao then
				quaseParado = quaseParado + 1
			end
		end
		f.pausaImpacto = quaseParado
		if quaseParado < L.PausaImpactoQuadros then
			avisar(string.format("Falta de pausa no impacto: só %d quadro(s) quase parado(s) depois do Q%d. Segure a pose do impacto 2 a 4 quadros.", quaseParado, f.impacto))
		end

		-- 4. todos os membros parando no mesmo quadro
		local paradas = {}
		for _, outro in ipairs(dados.membros) do
			if outro.max >= L.MovendoMinimo then
				local q = nil
				for i = outro.quadroMax + 1, n do
					if outro.vel[i + 1] < outro.max * 0.15 then
						q = i
						break
					end
				end
				if q then
					table.insert(paradas, { nome = outro.nome, q = q })
				end
			end
		end
		if #paradas >= 3 then
			local menor, maior = math.huge, -math.huge
			for _, p in ipairs(paradas) do
				menor = math.min(menor, p.q)
				maior = math.max(maior, p.q)
			end
			if maior - menor <= L.ParadaMesmoQuadro then
				avisar(string.format("Todos os membros param juntos (Q%d–Q%d): falta sobreposição. Deixe braços/cabeça pararem 1 a 3 quadros depois do corpo.", menor, maior))
			end
		end
		f.paradas = paradas
	end

	-- 5. pé escorregando no chão
	local escorregando = { D = {}, E = {} }
	local chao = math.huge
	local solas = { D = {}, E = {} }
	for q = 0, n do
		local mundo = amostra.mundos[q + 1]
		for _, lado in ipairs({ "D", "E" }) do
			local p = Esqueleto.solaDoPe(esq, mundo, lado)
			solas[lado][q + 1] = p
			if p then
				chao = math.min(chao, p.Y)
			end
		end
	end
	if chao < math.huge then
		for _, lado in ipairs({ "D", "E" }) do
			local lista = solas[lado]
			for q = 0, n do
				local p = lista[q + 1]
				local a, b = lista[math.max(1, q)], lista[math.min(n + 1, q + 2)]
				if p and a and b and p.Y <= chao + L.PeChao then
					local dq = math.min(n + 1, q + 2) - math.max(1, q)
					local horizontal = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude / math.max(dq, 1) * fps
					if horizontal > L.PeEscorrega then
						table.insert(escorregando[lado], q)
					end
				end
			end
		end
		for _, lado in ipairs({ "D", "E" }) do
			if #escorregando[lado] > 0 then
				avisar(string.format("Pé %s escorregando no chão em %s.", lado == "D" and "direito" or "esquerdo", Util.intervalos(escorregando[lado])))
			end
		end
	end

	-- 6. membro atravessando o torso
	local atravessando = {}
	local membrosTeste, torsos
	if esq.tipo == "R15" then
		membrosTeste = { "RightHand", "RightLowerArm", "LeftHand", "LeftLowerArm", "RightFoot", "RightLowerLeg", "LeftFoot", "LeftLowerLeg" }
		torsos = { "UpperTorso", "LowerTorso" }
	else
		membrosTeste = { "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
		torsos = { "Torso" }
	end
	for q = 0, n do
		local mundo = amostra.mundos[q + 1]
		for _, nomeMembro in ipairs(membrosTeste) do
			local cf = mundo[nomeMembro]
			local tam = esq.tamanhos[nomeMembro]
			if cf and tam then
				local pontos
				if esq.tipo == "R15" then
					pontos = { cf.Position }
				else
					pontos = { (cf * CFrame.new(0, -tam.Y * 0.2, 0)).Position, (cf * CFrame.new(0, -tam.Y * 0.45, 0)).Position }
				end
				for _, nomeTorso in ipairs(torsos) do
					local tcf, ttam = mundo[nomeTorso], esq.tamanhos[nomeTorso]
					if tcf and ttam then
						local meia = ttam / 2 * L.TorsoMargem
						for _, p in ipairs(pontos) do
							local l = tcf:PointToObjectSpace(p)
							if math.abs(l.X) < meia.X and math.abs(l.Y) < meia.Y and math.abs(l.Z) < meia.Z then
								atravessando[nomeMembro] = atravessando[nomeMembro] or {}
								local lista = atravessando[nomeMembro]
								if lista[#lista] ~= q then
									table.insert(lista, q)
								end
							end
						end
					end
				end
			end
		end
	end
	for nomeMembro, lista in pairs(atravessando) do
		avisar(string.format("%s atravessa o torso em %s.", nomeMembro, Util.intervalos(lista)))
	end

	return {
		nome = ctx.clip.nome,
		tipo = ctx.clip.tipo,
		duracao = ctx.clip.duracao,
		fps = fps,
		quadros = n,
		keyframes = #ctx.clip.chaves,
		rig = esq.tipo,
		principal = dados.principal and dados.principal.nome or nil,
		impacto = dados.impacto,
		fonteImpacto = dados.fonteImpacto,
		fases = f,
		membros = dados.membros,
		parados = parados,
		escorregando = escorregando,
		atravessando = atravessando,
		avisos = avisos,
		curvas = #ctx.clip.curvas,
	}
end

---------------------------------------------------------------------------
-- Texto
---------------------------------------------------------------------------
function Relatorio.texto(r)
	local L2 = {}
	local function add(s)
		table.insert(L2, s)
	end
	add("========== OLHO DE ANIMADOR — RELATÓRIO ==========")
	add(string.format("Animação: %s (%s, rig %s)%s", r.nome, r.tipo, r.rig, r.curvas > 0 and (" — com " .. r.curvas .. " ajuste(s) de curva") or ""))
	add(string.format("Duração: %.3fs | %d quadros @%dfps | %d keyframes", r.duracao, r.quadros, r.fps, r.keyframes))
	if r.impacto then
		add(string.format("Impacto: Q%d (%.3fs) — %s", r.impacto, r.impacto / r.fps, r.fonteImpacto or ""))
	else
		add("Impacto: não encontrado (" .. tostring(r.fonteImpacto) .. ")")
	end
	if r.principal then
		add("Membro principal do golpe: " .. r.principal)
	end
	local f = r.fases
	if f then
		add(string.format("Preparação: %.3fs (Q0–Q%d)", f.preparacao, f.inicioGolpe))
		add(string.format("Golpe:      %.3fs (Q%d–Q%d)", f.golpe, f.inicioGolpe, f.impacto))
		add(string.format("Volta:      %.3fs (Q%d–Q%d)", f.volta, f.impacto, f.fim))
		if f.pausaImpacto then
			add(string.format("Pausa no impacto: %d quadro(s) quase parado(s)", f.pausaImpacto))
		end
	end
	add("Velocidade máxima (studs/s):")
	for _, m in ipairs(r.membros) do
		add(string.format("  %s %6.1f no Q%d", Util.pad(m.nome, 13), m.max, m.quadroMax))
	end
	add("Quadros parados (todos os membros): " .. Util.intervalos(r.parados))
	if #r.avisos == 0 then
		add("AVISOS: nenhum. Tudo certo!")
	else
		add(string.format("AVISOS (%d):", #r.avisos))
		for i, a in ipairs(r.avisos) do
			add(string.format("  %d. %s", i, a))
		end
	end
	add("==================================================")
	return table.concat(L2, "\n")
end

-- Gera, imprime no Output e mostra a placa 3D
function Relatorio.gerar(ctx, dados)
	local r = Relatorio.analisar(ctx, dados)
	local texto = Relatorio.texto(r)
	print(texto)

	Cena3D.apagar("Relatorio")
	local pasta = Cena3D.pasta("Relatorio")
	local esq = ctx.esq
	local rot = esq.base - esq.base.Position
	local resumo = {}
	table.insert(resumo, "RELATÓRIO: " .. r.nome)
	if r.fases then
		table.insert(resumo, string.format("Prep %.2fs | Golpe %.2fs | Volta %.2fs | Impacto Q%d", r.fases.preparacao, r.fases.golpe, r.fases.volta, r.fases.impacto))
	end
	if #r.avisos == 0 then
		table.insert(resumo, "Sem avisos")
	else
		for i, a in ipairs(r.avisos) do
			if i > 6 then
				table.insert(resumo, string.format("... +%d aviso(s) no Output", #r.avisos - 6))
				break
			end
			table.insert(resumo, "! " .. a)
		end
	end
	-- altura da placa: conta as linhas já quebradas (letra de 16 px, placa de 16 studs)
	local porLinha = math.floor((16 * 40 - 8) / (16 * 0.55))
	local linhasQuebradas = 0
	for _, linha in ipairs(resumo) do
		linhasQuebradas = linhasQuebradas + math.max(1, math.ceil((utf8.len(linha) or #linha) / porLinha))
	end
	local altura = linhasQuebradas * 16 * 1.25 / 40 + 0.4
	local centro = Esqueleto.raizEm(esq, Vector3.new(Config.LadoPrevia + 3.5, 12 + altura / 2, 6)).Position
	local placa = Cena3D.placa(pasta, CFrame.new(centro) * rot, 16, altura, table.concat(resumo, "\n"), Color3.fromRGB(40, 20, 20), Config.Cores.TextoClaro, "PlacaRelatorio")
	for _, sg in ipairs(placa:GetChildren()) do
		local label = sg:FindFirstChild("Texto", true)
		if label then
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextSize = 16
		end
	end
	return r, texto
end

Relatorio.Leitor = Leitor
return Relatorio
