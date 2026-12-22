# Olho de Animador

Plugin para Roblox Studio / **Rustudio** que ajuda você (e uma IA) a conferir uma
animação **quadro a quadro** e achar o que está sem impacto.

Tudo o que é importante aparece **em 3D no Workspace** (cópias do boneco, placas
com número do quadro, rastro, gráfico) ou **como texto no Output**. Assim a IA, que
só vê prints da cena 3D, também consegue analisar.

> A animação original **nunca** é alterada. O plugin lê uma cópia. "Salvar" cria
> uma animação **nova**.

---

## Como instalar no Rustudio (celular)

1. Baixe o arquivo **`dist/OlhoDeAnimador.rbxmx`**.
2. Coloque o arquivo na pasta de plugins do Rustudio (ou use a opção de carregar
   plugin do Rustudio e escolha esse arquivo).
3. Abra o seu jogo. Na barra de plugins aparece o botão **"Olho de Animador"**.
   Toque nele para abrir o painel.
   - Se o Rustudio não mostrar o botão, o painel abre sozinho.

## Antes de usar

- O boneco (rig R6 ou R15) precisa estar no **Workspace**.
- A animação precisa estar salva pelo editor de animação. Ela fica em
  `ServerStorage.RBX_ANIMSAVES.<nome do rig>`.
  Funciona com **KeyframeSequence** e **CurveAnimation**.

## O painel, botão por botão

O painel rola para baixo. O botão **"-"** em cima minimiza o painel.

| Parte | O que faz |
|---|---|
| **Rig / Animação** | Toque para trocar de boneco ou de animação. "Usar seleção" usa o que você selecionou no Explorer. |
| **1. Mostrar quadros** | Cria cópias do boneco em fileiras, uma por quadro, com o número e o tempo em cima. **Amarelo = keyframe**, **cinza = quadro do meio**. Escolha "De", "Até" e "A cada". No máximo 24 cópias por vez. |
| **2. Player** | `<<` quadro anterior, Play/Pause, `>>` próximo quadro, e as velocidades 1x, 0.5x, 0.25x e 0.1x. O boneco do player fica ao lado do rig, com uma placa mostrando o quadro. |
| **3. Curvas** | Muda como o movimento acelera entre dois keyframes (igual ao CapCut). Escolha o trecho e o membro (ou "Corpo todo"). Arraste os pontos **1** e **2** ou use uma pronta: Suave, Entrada, Saída, Estalo, Segura e estala, Passa do ponto e volta, Linear. **Aplicar** mostra o resultado no player. **Salvar cópia 60 fps** grava uma animação nova (um keyframe por quadro, funciona em qualquer lugar). |
| **4. Rastro** | Linha 3D do caminho das mãos, pés e cabeça, com um ponto por quadro. **Pontos longe = rápido. Pontos perto = lento.** O ponto vermelho é o impacto. |
| **5. Fantasma** | Mostra os quadros anteriores (**azul**) e os próximos (**laranja**) transparentes no boneco do player. |
| **6. Gráfico de velocidade** | Placa 3D com a velocidade de cada membro em cada quadro e uma linha vermelha no **quadro de impacto**. "Impacto = quadro atual" marca o impacto na mão. |
| **7. Comparar** | Coloca outra animação (B) lado a lado, alinhada pelo quadro de impacto. A tabela sai no Output. |
| **8. Relatório** | Escreve no Output: tempo de preparação, golpe e volta, velocidade máxima de cada membro, quadros parados e **avisos**. |
| **LIMPAR TUDO** | Apaga tudo que o plugin criou no Workspace (pasta `Workspace.OlhoDeAnimador`). |

### Avisos do relatório

- **Velocidade quase constante**: o golpe não acelera, parece robótico.
- **Falta de preparação**: o membro não recua antes de golpear.
- **Falta de pausa no impacto**: a pose do impacto não fica parada 2 ou mais quadros.
- **Todos os membros param no mesmo quadro**: falta "sobreposição".
- **Pé escorregando no chão**: o pé está no chão, mas desliza.
- **Membro atravessando o torso**.

### Onde cada coisa aparece (olhando o rig de frente)

- Quadros: à sua **direita** (Q0 perto do rig, lendo da esquerda para a direita;
  as fileiras sobem para trás como uma arquibancada).
- Player, fantasma e rastro: à sua **esquerda**.
- Comparação (B): mais à esquerda. Quadro da curva: na ponta esquerda.
- Gráfico e relatório: no alto, atrás do player.

### Como o quadro de impacto é escolhido

1. Se você marcou na mão ("Impacto = quadro atual").
2. Se existir um keyframe ou marcador com nome "Impacto", "Hit", "Acerto", "Golpe" ou "Contato".
3. Senão, automático: logo depois do pico de velocidade da mão ou do pé mais rápido,
   o primeiro quadro em que a velocidade cai bastante.

---

## Para a IA (por código)

O plugin copia os módulos para `ServerStorage.OlhoDeAnimador` (sozinho, quando o
jogo tem `RBX_ANIMSAVES`, ou pelo botão "Módulos p/ IA").

```lua
local Olho = require(game.ServerStorage.OlhoDeAnimador.Api)
Olho.ajuda()                         -- lista tudo no Output
Olho.listar()                        -- rigs e animações
Olho.selecionar("Rig", "Soco")       -- rig e animação (nome ou parte do nome)
Olho.mostrarQuadros(0, 30, 2)        -- 1
Olho.irPara(12) ; Olho.proximo()     -- 2 (também play, pause, anterior, velocidade(0.25))
Olho.trechos()                       -- 3: lista K1-K2, K2-K3...
Olho.curva(2, "*", "estalo")         -- 3: trecho 2, corpo todo, curva pronta
Olho.curva(2, "Right Arm", {0.1, 0.9, 0.2, 1})
Olho.salvar()                        -- 3: grava cópia nova a 60 fps
Olho.rastro()                        -- 4
Olho.fantasma(2, 2, 2)               -- 5
Olho.grafico()                       -- 6
Olho.marcarImpacto(18)               -- 6 (nil = automático)
Olho.comparar("Soco2")               -- 7
Olho.relatorio()                     -- 8 (devolve o texto e uma tabela)
Olho.limpar()
```

Cada função também existe no seu próprio módulo (`Quadros`, `Player`, `Curvas`,
`Rastro`, `Fantasma`, `Velocidade`, `Comparar`, `Relatorio`), acessível por
`Olho.Quadros`, `Olho.Player` etc.

Dica para os prints: o comando `set_camera` com `yaw = 180` olha para +Z. Com o rig
virado para -Z (o normal), isso mostra o rig de frente.

---

## Arquivos

```
plugin/
  init.server.lua      script principal (botão, painel, instala os módulos)
  Interface.lua        o painel com os botões
  Modulos/
    Api.lua            tudo em um lugar só (para a IA)
    Config.lua         números e cores que você pode mudar
    Util.lua           contas (Bezier, suavização, estatística)
    Leitor.lua         lê KeyframeSequence e CurveAnimation (numa cópia)
    Esqueleto.lua      juntas do rig e cópias paradas do boneco
    Cena3D.lua         placas, pontos, linhas e gráfico em 3D
    Quadros.lua        1. mostrar quadros
    Player.lua         2. player
    Curvas.lua         3. curvas e salvar em 60 fps
    Rastro.lua         4. rastro
    Fantasma.lua       5. fantasma
    Velocidade.lua     6. velocidade e quadro de impacto
    Comparar.lua       7. comparar
    Relatorio.lua      8. relatório
ferramentas/gerar_rbxmx.py   gera dist/OlhoDeAnimador.rbxmx
default.project.json         para quem usa Rojo (rojo build -o OlhoDeAnimador.rbxmx)
```

Sem `loadstring`, sem baixar nada da internet, sem código escondido.
