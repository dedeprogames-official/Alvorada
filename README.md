# Alvorada

**A cinematic shader pack for Minecraft Java with Iris.** Written from scratch: no code and no textures from any other pack.

**[Download](https://github.com/dedeprogames-official/Alvorada/releases/latest)** · [What's new](CHANGELOG.md) · [Video](https://youtube.com/shorts/XpSy61LFba8) · [Português](#português)

![A valley at sunrise](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/dawn.jpg)

| Minecraft | The same place with Alvorada and the Patrix 128x textures |
|---|---|
| ![Village without shaders](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/village_vanilla.jpg) | ![Village with Alvorada](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/village.jpg) |
| ![Wheat field without shaders](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/wheat_vanilla.jpg) | ![Wheat field with Alvorada](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/wheat.jpg) |
| ![Beach without shaders](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/beach_vanilla.jpg) | ![Beach with Alvorada](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/beach.jpg) |

## Install

1. Install [Iris](https://www.irisshaders.dev/) 1.8 or newer and Sodium. Minecraft 1.21 or newer is recommended.
2. Download the zip from the [latest release](https://github.com/dedeprogames-official/Alvorada/releases/latest). Do not unpack it.
3. Put it into the `shaderpacks` folder and choose it in *Options > Video Settings > Shader Packs*.

The first start after installing or changing an option takes about 20 seconds, later ones a few.

If you are sensitive to flashing lights, turn off *Rain, Snow & Storm > Lightning* in the menu of the pack.

**What it was tested with:** Minecraft 1.21.11, Iris 1.10.7, Sodium 0.8.12 and an NVIDIA card. AMD and Intel cards have not been tried yet; if something looks wrong there, please open an [issue](https://github.com/dedeprogames-official/Alvorada/issues). Voxy is supported. For Distant Horizons the programs are there, but nobody has tried them in the game yet. OptiFine is not supported.

## Pictures

| | |
|---|---|
| ![Dusk](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/dusk.jpg) | ![Sunset at sea](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/sunset.jpg) |
| ![A lake in the snow](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/snow.jpg) | ![The Nether](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/nether.jpg) |

| | | |
|---|---|---|
| ![A flooded chapel](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/chapel.jpg) | ![A giant aquarium](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/aquarium.jpg) | ![A witch's kitchen](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/witch.jpg) |

![The End](https://raw.githubusercontent.com/dedeprogames-official/Alvorada/main/docs/end.jpg)

All pictures were taken in the game. The lake in the snow, the chapel, the aquarium and the kitchen use the Patrix 128x textures, the others the textures of the game.

## What it does

- **Sky**: physically based atmosphere, blue hour, fields of volumetric cumulus you can fly through whose shadows drift over the land,
  the real Moon with its seas, craters and phases, Milky Way, shooting stars, aurora in the cold, halos and sun dogs, flocks of birds on fair days.
- **Weather with memory**: storm clouds that darken with the strength of the storm and flicker from inside, distant bolts,
  rain that leans in the wind, ground that gets wet, puddles that grow while it rains and dry slowly, double
  rainbows, snow that settles, blizzards, sandstorms.
- **Water**: an ocean with real absorption, caustics and refraction, glass-clear lakes, surf that breaks on beaches, and a
  simulated surface that answers to the player, boats, mobs and items. Shafts of light under water and in aquariums.
  On dark nights the ocean glows blue where it is stirred.
- **Light**: the haze of a summer day, soft sun shadows, light through leaves, one bounce of indirect light, contact shadows,
  and block light in the colour of every lamp (read from its texture, so mods work too), with a glow in the air that walls cut off.
- **Nature**: real blades of grass, twigs with leaves, wheat with ears, flowers and ferns that move with the wind, leaves that fall in the colour of their tree, fireflies.
- **Surfaces**: relief out of flat vanilla textures, full LabPBR with parallax and relief shadows, lava that stays liquid and swells.
- **AI relief** (experimental, off by default): *Depther*, a neural network of our own that the shader runs on the graphics card, makes the
  relief of every block texture from its colour alone. Turn it on in *AI (Depther)*. [The models](https://huggingface.co/DedeProGames/Depther) are public.
- **Seasons** (optional, off by default): trees in flames in autumn, and a real winter with snow on the ground, the roofs and the branches.
- **Other worlds**: a Nether full of smoke, embers and trembling air; an End in the middle of a cosmos, with a black hole whose light hangs in the dust round the island.
- **Camera**: exposure that works like an eye, a film-like tone, night vision that loses colour, depth of field with a seven-blade aperture,
  long exposure, gridlines, water running off the lens.

Nearly everything can be switched off or turned up in the menus, which speak 59 languages.

## Profiles

Frames per second of version 1.2 on an RTX 3090 at 1600x900, render distance 16, with a 128x texture pack:

| Profile | Lake by day | Forest by day | Forest in the snow |
|---|---|---|---|
| Fast | 110 | 115 | 103 |
| Balanced | 54 | 56 | 53 |
| Beautiful (default) | 45 | 45 | 42 |
| Ultra | 38 | 40 | 37 |

On a slower card, start with Fast (it turns off the deep textures, so the AI relief does not run there). Cinema is for screenshots and video.

## Credits

Made by DedeProGames. The published methods and the one piece of public code in it are listed in [CREDITS.md](CREDITS.md).

---

## Português

**Shader cinematográfica para Minecraft Java com Iris.** Feita do zero: nenhum código e nenhuma textura de outro pacote.

**[Baixar](https://github.com/dedeprogames-official/Alvorada/releases/latest)** · [Novidades](CHANGELOG.md) · [Vídeo](https://youtube.com/shorts/XpSy61LFba8)

### Instalar

1. Instale o [Iris](https://www.irisshaders.dev/) 1.8 ou mais novo e o Sodium. O recomendado é Minecraft 1.21 ou mais novo.
2. Baixe o zip da [última versão](https://github.com/dedeprogames-official/Alvorada/releases/latest). Não precisa extrair.
3. Coloque na pasta `shaderpacks` e escolha em *Opções > Configurações de Vídeo > Pacotes de Shaders*.

A primeira carga depois de instalar ou de mudar uma opção leva uns 20 segundos; as seguintes, poucos segundos.

Se você é sensível a luzes piscando, desligue *Chuva, neve e temporal > Relâmpagos* no menu da shader.

**Testada com:** Minecraft 1.21.11, Iris 1.10.7, Sodium 0.8.12 e uma placa NVIDIA. Ainda não foi testada em placas AMD e Intel; se algo aparecer errado, abra uma [issue](https://github.com/dedeprogames-official/Alvorada/issues). Funciona com o Voxy. Para o Distant Horizons os programas estão prontos, mas ainda não foram testados no jogo. Não funciona no OptiFine.

### O que ela faz

- **Céu**: atmosfera física, hora azul, campos de cúmulos volumétricos que dá para atravessar voando e cuja sombra passa pela paisagem, a Lua de
  verdade com mares, crateras e fases, Via Láctea, estrelas cadentes, aurora no frio, halos e bandos de pássaros em dias bonitos.
- **Clima com memória**: nuvens que escurecem com a força da tempestade e piscam por dentro, raios ao longe, chuva inclinada
  pelo vento, chão que molha, poças que crescem enquanto chove e secam devagar, arco-íris duplo, neve que se acumula, nevasca, tempestade de areia.
- **Água**: oceano com absorção, cáusticas e refração reais, lagos cristalinos, ondas que quebram na praia e uma
  superfície simulada que responde ao jogador, barcos, mobs e itens. Raios de luz debaixo d'água e em aquários.
  Em noites escuras o oceano brilha azul onde alguém mexe nele.
- **Luz**: o véu de um dia de verão, sombras suaves, luz atravessando as folhas, um rebote de luz indireta, sombras de contato
  e luz de bloco na cor de cada lâmpada (lida da textura, então funciona com mods), com halo no ar que as paredes cortam.
- **Natureza**: lâminas de grama de verdade, galhos com folhas, trigo com espigas, flores e samambaias que se mexem com o vento, folhas que caem na cor da árvore, vaga-lumes.
- **Superfícies**: relevo a partir das texturas normais do jogo, LabPBR completo com parallax e sombras no relevo, lava sempre líquida que se ondula.
- **Relevo por IA** (experimental, desligado de fábrica): a *Depther*, uma rede neural nossa que a shader roda na placa de vídeo, cria o
  relevo de cada textura de bloco só a partir da cor. Ligue em *IA (Depther)*. [Os modelos](https://huggingface.co/DedeProGames/Depther) são públicos.
- **Estações do ano** (opcional, desligado de fábrica): árvores em chamas no outono e um inverno de verdade, com neve no chão, nos telhados e nos galhos.
- **Outros mundos**: um Nether cheio de fumaça, brasas e ar tremendo; um End no meio do cosmos, com um buraco negro cuja luz fica no pó em volta da ilha.
- **Câmera**: exposição que funciona como o olho, tom de filme, visão noturna que perde a cor, desfoque de lente com diafragma de sete lâminas,
  longa exposição, linhas de grade, água escorrendo na lente.

Quase tudo pode ser desligado ou aumentado nos menus, que falam 59 línguas.

### Perfis

Os quadros por segundo de cada perfil estão na [tabela acima](#profiles). Em placa mais fraca, comece pelo Rápido (ele desliga as texturas com relevo, então a IA não roda nele). O Cinema é para fotos e vídeo.
