--[[
	Olho de Animador — Configuração

	Todos os números que você pode querer mudar ficam aqui.
]]

local Config = {}

Config.Versao = "1.0.0"

-- Quadros por segundo usados para numerar os quadros e para analisar
Config.FPS = 60
-- Quadros por segundo da animação salva pelo editor de curvas
Config.FPSSaida = 60

-- Função 1: no máximo 24 cópias por vez (para não travar o celular)
Config.MaxCopias = 24
Config.CopiasPorFileira = 6
Config.EspacoCopia = 5 -- distância entre cópias (studs)
Config.EspacoFileira = 8 -- distância entre fileiras (para trás)
Config.AlturaFileira = 6 -- cada fileira fica mais alta (arquibancada)

-- Onde as coisas aparecem, em relação ao rig original (studs).
-- Olhando o rig DE FRENTE: quadros à sua direita (lendo da esquerda para a
-- direita), player/fantasma/rastro à sua esquerda, comparação mais à esquerda.
Config.LadoQuadros = 8 -- distância até a primeira cópia de quadro
Config.LadoPrevia = 7 -- boneco do player / fantasma / rastro (lado direito do rig)
Config.LadoComparar = 14 -- segunda animação da comparação

-- Rastro e gráfico: limite de pontos para não pesar
Config.MaxPontosRastro = 90

-- Nomes das pastas criadas pelo plugin
Config.PastaWorkspace = "OlhoDeAnimador" -- tudo que aparece em 3D (o botão Limpar apaga)
Config.PastaModulos = "OlhoDeAnimador" -- cópia dos módulos em ServerStorage (para a IA)
Config.SufixoSalvo = " [Olho 60fps]"

-- Inverte a direção dos estilos antigos (Cubic, Elastic, Bounce) como o Roblox faz.
-- O estilo CubicV2 já usa a direção certa.
Config.InverterDirecaoLegada = true

-- Cores
Config.Cores = {
	Keyframe = Color3.fromRGB(255, 205, 0),
	Meio = Color3.fromRGB(150, 150, 155),
	Anterior = Color3.fromRGB(70, 140, 255),
	Proximo = Color3.fromRGB(255, 120, 60),
	Impacto = Color3.fromRGB(255, 40, 40),
	Placa = Color3.fromRGB(25, 25, 30),
	TextoClaro = Color3.fromRGB(255, 255, 255),
	TextoEscuro = Color3.fromRGB(20, 20, 20),
	Curva = Color3.fromRGB(0, 220, 255),
	Ponto1 = Color3.fromRGB(255, 80, 200),
	Ponto2 = Color3.fromRGB(120, 255, 90),
}

-- Membros acompanhados (rastro, velocidade, relatório)
Config.Membros = {
	{ id = "MaoDireita", nome = "Mão direita", cor = Color3.fromRGB(255, 70, 70) },
	{ id = "MaoEsquerda", nome = "Mão esquerda", cor = Color3.fromRGB(70, 160, 255) },
	{ id = "PeDireito", nome = "Pé direito", cor = Color3.fromRGB(255, 170, 40) },
	{ id = "PeEsquerdo", nome = "Pé esquerdo", cor = Color3.fromRGB(60, 220, 120) },
	{ id = "Cabeca", nome = "Cabeça", cor = Color3.fromRGB(240, 240, 240) },
	{ id = "Tronco", nome = "Tronco", cor = Color3.fromRGB(190, 120, 255) },
}

-- Limites usados pelos avisos do relatório
Config.Limites = {
	Parado = 1.0, -- studs/s: abaixo disso o membro está parado
	MovendoMinimo = 3.0, -- studs/s: membro que nunca passa disso é ignorado
	InicioGolpe = 0.25, -- fração do pico que marca o começo do golpe
	FimImpacto = 0.35, -- fração do pico que marca o impacto (depois do pico)
	JanelaImpacto = 0.25, -- segundos depois do pico para procurar o impacto
	PreparacaoMinima = 0.1, -- segundos
	PausaImpactoJanela = 0.15, -- segundos depois do impacto
	PausaImpactoQuadros = 2, -- quadros "quase parados" esperados no impacto
	PausaImpactoFracao = 0.2, -- fração do pico considerada "quase parada"
	VariacaoConstante = 0.2, -- variação de velocidade abaixo disso = quase constante
	ParadaMesmoQuadro = 1, -- quadros de diferença para "todos param juntos"
	PeChao = 0.25, -- studs acima do ponto mais baixo = pé no chão
	PeEscorrega = 2.0, -- studs/s de deslize no chão
	TorsoMargem = 0.8, -- encolhe a caixa do torso (evita falso aviso no ombro)
}

-- Curvas prontas (Bezier cúbica: x1, y1, x2, y2), na ordem dos botões
Config.CurvasProntas = {
	{ id = "suave", nome = "Suave", pontos = { 0.42, 0, 0.58, 1 } },
	{ id = "entrada", nome = "Entrada", pontos = { 0.42, 0, 1, 1 } },
	{ id = "saida", nome = "Saída", pontos = { 0, 0, 0.58, 1 } },
	{ id = "estalo", nome = "Estalo", pontos = { 0.1, 0.9, 0.2, 1 } },
	{ id = "segura", nome = "Segura e estala", pontos = { 0.8, 0, 0.9, 0.05 } },
	{ id = "passa", nome = "Passa do ponto e volta", pontos = { 0.34, 1.56, 0.64, 1 } },
	{ id = "linear", nome = "Linear", pontos = { 0, 0, 1, 1 } },
}

-- Nomes de marcadores que indicam o quadro de impacto
Config.MarcadoresImpacto = { "impact", "impacto", "hit", "acerto", "golpe", "contato", "contact" }

return Config
