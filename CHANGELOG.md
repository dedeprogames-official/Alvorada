# Alvorada 1.2.6

## English

**A softer moon.** On clear moonlit nights the eye now opens less, and moonlight falls on the land with its true strength instead of almost twice it, so grass and walls away from torches are no longer washed white. Rain, caves, moonless nights, dusk, sunset and day are as they were.

## Português

**Uma lua mais suave.** Nas noites claras de lua o olho agora abre menos, e o luar ilumina a terra com a força de verdade, e não com quase o dobro: a grama e as paredes longe das tochas deixam de ficar esbranquiçadas. Chuva, cavernas, noites sem lua, o anoitecer, o pôr do sol e o dia continuam como estavam.

# Alvorada 1.2.5

## English

**Fixed: with the AI on, the game could freeze and the NVIDIA driver crash.** Iris does not empty the shader's buffers when it makes them (on our card they came full of the value 1), so on the first frame after loading, or after a reload, the network was sent to the card with millions of groups to compute. The pack now gives the buffers their first content.

**Fixed: the opening screen never showed in the game.** The same cause: its counter started past the limit, so it hid itself in the first frame.

- With *Lightning* off, a real strike no longer flashes the land either (the bolt itself is still drawn).
- The AI reads the whole of 96-pixel textures, and of other sizes that are not a power of two, not only one corner.
- The menu now says the AI needs *Deep Textures* (the *Fast* profile turns them off) and that the block outline option works only with the AI on.

## Português

**Corrigido: com a IA ligada, o jogo podia travar e o driver da NVIDIA cair.** O Iris não esvazia os buffers da shader quando os cria (na nossa placa vieram cheios do valor 1), então no primeiro quadro depois de carregar, ou de recarregar, a rede era mandada para a placa com milhões de grupos para calcular. Agora o pacote dá o conteúdo inicial dos buffers.

**Corrigido: a tela de abertura nunca aparecia no jogo.** A mesma causa: o contador dela começava acima do limite, e ela se escondia no primeiro quadro.

- Com *Relâmpagos* desligado, um raio de verdade também não clareia mais a paisagem (o raio em si continua aparecendo).
- A IA lê a textura inteira de 96 pixels, e de outros tamanhos que não são potência de dois, e não só um canto.
- O menu agora avisa que a IA precisa das *Texturas com relevo* (o perfil *Rápido* desliga) e que a opção de contorno do bloco só funciona com a IA ligada.

# Alvorada 1.2.4

## English

**New: AI relief (Depther), experimental and off by default.** Our own neural network, worked out by the shader itself on the graphics card, makes the relief of every block texture from its colour alone, with any resource pack or the game's own textures. With it off, the picture is the same as in 1.2.3, except for small dark teeth at the top corners of the relief of resource packs with their own height maps, which are gone.

- Turn it on in *AI (Depther)*. One button chooses the version and the model: 1.3 (the default), 1.2 or 1.1, each with model A (the full network) or model B (small and light, for weaker cards), and 1.0 Preview.
- It makes the joints of bricks, planks and stone deep and keeps smooth things smooth; on 16-pixel textures the shader keeps Alvorada's own relief.
- Where your resource pack brings its own maps, their shine and light are kept, and blocks it calls metal keep the pack's relief.
- It costs a little speed, mostly while a new place is being worked out. It needs Iris. Tested on an NVIDIA card only.
- The models are public at huggingface.co/DedeProGames/Depther.

**New: opening screen.** After the pack loads, and when you change worlds, ALVORADA and a loading bar show what is still being made ready: the sky, the lights and the blocks (with the AI on, the neural network, block by block). While the card is still compiling nothing can be shown, so it comes with the first picture. In English or Portuguese; *Camera & Colors > Opening screen* turns it off.

## Português

**Novo: relevo por IA (Depther), experimental e desligado por padrão.** A nossa rede neural, calculada pela própria shader na placa de vídeo, cria o relevo de cada textura de bloco só a partir da cor, com qualquer pacote ou com as texturas do jogo. Com ela desligada, a imagem é a mesma da 1.2.3, menos uns dentinhos escuros que saíram dos cantos de cima do relevo nos pacotes que trazem os próprios mapas de altura.

- Ligue em *IA (Depther)*. Um botão escolhe a versão e o modelo: 1.3 (o padrão), 1.2 ou 1.1, cada uma com o modelo A (completo) ou o B (pequeno e leve, para placas mais fracas), e a 1.0 Preview.
- Afunda os rejuntes de tijolos, tábuas e pedras e deixa liso o que é liso; nas texturas de 16 pixels a shader mantém o relevo próprio da Alvorada.
- Onde o seu pacote de texturas traz os mapas dele, o brilho e a luz são do pacote, e os blocos que ele marca como metal ficam com o relevo dele.
- Pesa um pouco, mais enquanto um lugar novo é calculado. Precisa do Iris. Testada só em placa NVIDIA.
- Os modelos são públicos em huggingface.co/DedeProGames/Depther.

**Novo: tela de abertura.** Depois que a shader carrega, e ao mudar de mundo, ALVORADA e uma barra de carregamento mostram o que ainda está sendo preparado: o céu, as luzes e os blocos (com a IA ligada, a rede neural, bloco a bloco). Enquanto a placa compila não dá para mostrar nada, então ela aparece junto com a primeira imagem. Em inglês ou português; *Câmera e cores > Tela de abertura* desliga.

# Alvorada 1.2.3

## English

Version 1.2.2 was never published: everything in it is in this one.

**Better**
- The far mountains are lit like the land around them, with the shadows of the real clouds, ridges that shade each other, gullies, bands of rock, forest below the tree line and snow that runs down into the gullies.
- The smoke of a torch is a soft grey tuft that thins out at the wall, and no orange card.
- Clouds can be flown into: inside them it is a soft, drifting mist. They no longer step aside when one comes near.
- Birds are things of the world now: skeins of geese, little birds that bound along, pairs, single ones, one that circles on the warm air, gulls by the sea. They come less often, fly where they look, and one can get close to them.
- The Nether has a thick, glowing air: dust and heat lit by the sea of lava, dark close by and bright further off.
- With the head in powder snow one sees the snow, with frost creeping in from the rim; in lava, the glow of the melt. One used to look through both as through air.
- What the sun lies on stays warm: roofs, trunks and trees in full light are no longer tinted blue like the shadow beside them.
- The air by day is full of sunlight. From the middle distance on, dark windows, trees and roofs turn to pearl, a thin bright mist lies on the far water, and the mirror of the lake wears it as well. What is close stays dark and rich, and the sky keeps its blue. It used to be a cold blue veil. (Air Glow Strength in the menu.)
- Under water a wide bay is the sea now, blue and clear, with the sun coming down in beams, whatever the biome says. It was as dark and as green as a pond. And ten blocks down the light of the sky no longer goes out.
- Lava is orange at any hour, with its streams in it, and a lane full of signs and lamps keeps its colours by night. Both burned out to cream.
- The way out of a cave is bright. The mist of the cave swallowed even the sky beyond its mouth.
- A torch, a lantern or a bucket of lava glows in the hand.
- Kelp and seagrass sway slowly, as things do under water, and burning houses no longer smoke in step.
- The dark shore no longer shines on the water by night, and lamps mirrored in it change from dusk to night little by little.
- The menu says which option needs which other one, and shows the right version of the pack.
- A little less work for the graphics card by night, in the shade and in shallow water.

**Fixed**
- Showers and lightning stop at the far mountains.
- On the shore, no hole opens in the water as a wave comes and goes.
- Beaches and lowlands near the edge of the view no longer turn see-through.
- From a tower the snow below no longer turns green, and under a great glass roof the floor stays dry all the way.
- Glass in front of metal no longer shines like metal, a pane against the evening sky no longer stands out pale, and the hand leaves no rim of its colour on deep water.
- Out of a cave, the light of day is back at once. Heat shimmer draws no fringe around near blocks, and halos run into the horizon.
- Camp fire smoke no longer comes through walls and roofs: indoors the wind does not bend it, it stops at the walls and gathers under the ceiling.
- In the Nether, lightning no longer lights closed rooms or shows through walls, burning rocks fall where they are in the world, lava fountains no longer blink out, and smoke is all around whoever walks into it.
- In the End, the sky no longer jumps once an hour.
- No surf in a pool under a roof: in a hall by the sea, waves broke against the walls and threw white spray through the room. Spray in the shade of a cliff or a cloud is grey now, not lit by the full sun.
- Rain and snow stay outside of a glass roof: no puddles in the greenhouse, no snow on the floor under a skylight, no rings and no storm waves on a covered pool, no haze of rain in the air of a room. And a lamp is as bright in the rain as in the dry.
- Snow on blocks of copper, iron and gold is white. It lay there like dark, polished metal.
- Neither puddles nor snow lie on lava any more.
- Caves keep their own air, light and colours while it rains or storms above, and a sandstorm no longer blows through closed rooms. Through the mouth of the cave one still sees the weather over the land.
- With texture packs that have maps for light and relief, lava was pale and showed a grid, and round tree crowns were no longer round.
- The water in a cauldron looks like water. It was a sheet of blue metal.
- Foam is white from below as well.
- Waves rise out of the sea little by little. Some forty blocks off the beach every crest drew a step across the water.
- Lava in the sun no longer lies in the shade of its own waves.
- Glow berries glow, and no grass comes through a carpet of moss.
- The shadow of far mountains no longer slides along while one walks towards the sun, and the soft edges of shadows in the rain are whole.
- The turn from winter to spring (Seasons: Automatic) no longer happens in a single moment.
- Seen from very high up, over islands in the sky, there are no woods and hills where there is nothing.
- Cut sandstone, purpur, coal ore and scaffolding get the relief of what they are made of.
- After a teleport, the land on the side of the sun could stay in the shadow of mountains that stood somewhere else.
- In the End, lamps changed their brightness when one climbed above a certain height.
- With Voxy or Distant Horizons: the haze of the Nether goes on over the far land, and the sea has no ring where the loaded chunks end. With Distant Horizons, green wool and concrete far away no longer turn into the colour of grass.
- Options: with Colored Shadows off the light in the air is white too, Bounce Strength also works close to the camera, and with Eye Adaptation off lamps are as bright as they should be. Above 180 frames a second the motion blur is as long as below.

## Português

A 1.2.2 nunca foi publicada: tudo o que era dela está nesta.

**Melhor**
- As montanhas ao longe recebem a mesma luz do terreno, com as sombras das nuvens de verdade, cristas que sombreiam umas às outras, sulcos, camadas de rocha, mata abaixo da linha das árvores e neve escorrendo pelos barrancos.
- A fumaça da tocha é um tufo cinza e macio que se desfaz na parede, e não um cartão alaranjado.
- Dá para voar para dentro das nuvens: lá dentro é uma névoa macia que passa. Elas não saem mais da frente quando a gente chega perto.
- Os pássaros agora são coisas do mundo: gansos em V, passarinhos aos pulos, casais, um sozinho, um que plana em círculos, gaivotas perto do mar. Aparecem menos, voam para onde olham e dá para chegar perto.
- O Nether ganhou um ar denso e aceso: poeira e calor iluminados pelo mar de lava, escuro de perto e brilhante ao longe.
- Com a cabeça na neve fofa a gente vê a neve, com gelo entrando pelas bordas; dentro da lava, o brilho do magma. Antes se via através das duas como se fosse ar.
- O que está no sol continua quente: telhados, troncos e árvores na luz não ficam mais azulados como a sombra ao lado.
- O ar de dia fica cheio de luz do sol. Da meia distância em diante, janelas, árvores e telhados escuros viram pérola, uma névoa fina e clara deita sobre a água ao longe, e o espelho do lago também a veste. O que está perto continua escuro e rico, e o céu continua azul. Antes era um véu azul e frio. (Força do brilho do ar, no menu.)
- Embaixo d'água, uma baía larga agora é mar: azul e limpa, com o sol descendo em raios, não importa o bioma. Ela era escura e verde como uma lagoa. E a dez blocos de profundidade a luz do céu não se apaga mais.
- A lava é laranja a qualquer hora, com as correntes visíveis, e um beco cheio de letreiros e lâmpadas mantém as cores à noite. Os dois estouravam em creme.
- A saída da caverna é clara. A névoa da caverna engolia até o céu lá fora.
- Tocha, lanterna e balde de lava brilham na mão.
- As algas balançam devagar, como tudo embaixo d'água, e casas pegando fogo não soltam mais fumaça no mesmo ritmo.
- A margem escura não brilha mais na água à noite, e o reflexo das lâmpadas muda aos poucos do entardecer para a noite.
- O menu diz qual opção precisa de qual outra e mostra a versão certa da shader.
- Um pouco menos de trabalho para a placa de vídeo à noite, na sombra e na água rasa.

**Consertado**
- A chuva e os raios param nas montanhas ao longe.
- Na praia, não abre mais um buraco na água quando a onda vai e volta.
- Praias e baixadas perto da borda da vista não ficam mais transparentes.
- Do alto de uma torre, a neve lá embaixo não vira mais grama, e debaixo de um grande teto de vidro o chão fica todo seco.
- Vidro na frente de metal não brilha mais como metal, o vidro contra o céu do fim de tarde não fica mais claro que o céu, e a mão não deixa mais uma borda da cor dela na água funda.
- Ao sair da caverna, a luz do dia volta na hora. O tremor do calor não desenha franja em volta de blocos próximos, e os halos do sol descem até o horizonte.
- A fumaça das fogueiras não atravessa mais paredes e telhados: dentro de casa o vento não a entorta, ela para nas paredes e se junta embaixo do teto.
- No Nether, os raios não iluminam mais salas fechadas nem aparecem através das paredes, as pedras em chamas caem num lugar do mundo, os chafarizes de lava não somem mais e a fumaça fica em volta de quem entra nela.
- No End, o céu não pula mais uma vez por hora.
- Nada de ondas do mar em piscina coberta: num salão perto do mar elas batiam nas paredes e jogavam borrifo branco pela sala. O borrifo na sombra de um paredão ou de uma nuvem agora é cinza, sem a luz do sol pleno.
- Chuva e neve ficam do lado de fora do teto de vidro: sem poças na estufa, sem neve no chão embaixo da claraboia, sem anéis de chuva nem ondas de tempestade na piscina coberta e sem névoa de chuva no ar da sala. E uma lâmpada brilha na chuva tanto quanto no seco.
- Neve em cima de blocos de cobre, ferro e ouro é branca. Ela parecia metal escuro e polido.
- A lava não ganha mais poças quando chove nem neve por cima.
- As cavernas mantêm o ar, a luz e as cores delas enquanto chove lá em cima, e a tempestade de areia não atravessa mais salas fechadas. Pela boca da caverna ainda dá para ver o tempo lá fora.
- Com pacotes de textura que têm mapas de brilho e relevo, a lava ficava pálida e quadriculada, e as copas redondas das árvores deixavam de ser redondas.
- A água do caldeirão parece água. Era uma chapa de metal azul.
- A espuma do mar também é branca vista de baixo.
- As ondas nascem do mar aos poucos. A uns quarenta blocos da praia, cada uma formava um degrau na água.
- A lava ao sol não fica mais na sombra das próprias ondas.
- As frutas luminosas das cavernas brilham, e a grama não atravessa o tapete de musgo.
- A sombra das montanhas distantes não escorrega mais quando a gente anda na direção do sol, e as bordas macias das sombras na chuva ficaram inteiras.
- A virada do inverno para a primavera (Estações do ano: Automático) não acontece mais de uma vez só.
- Visto de muito alto, sobre ilhas no céu, não aparecem mais florestas e morros onde não há nada.
- Arenito cortado, púrpura do End, minério de carvão e andaime ganham o relevo do material deles.
- Depois de um teleporte, o lado do sol podia ficar na sombra de montanhas que estavam em outro lugar.
- No End, as lâmpadas mudavam de brilho quando a gente passava de certa altura.
- Com Voxy ou Distant Horizons: a névoa do Nether continua sobre o terreno distante, e o mar não tem mais um anel onde os chunks carregados acabam. Com o Distant Horizons, lã e concreto verdes ao longe não viram mais cor de grama.
- Opções: com Sombras coloridas desligada, a luz no ar também fica branca; Força da luz rebatida agora vale perto da câmera; e com Adaptação do olho desligada as lâmpadas têm o brilho certo. Acima de 180 quadros por segundo, o borrão de movimento tem o mesmo comprimento.

# Alvorada 1.2.1

**The first public version.** Put the zip into the `shaderpacks` folder without unpacking it and choose it in Iris. What the pack can do is described on the [project page](https://github.com/dedeprogames-official/Alvorada); below is what changed since 1.2, which was never published.

**A primeira versão pública.** Coloque o zip na pasta `shaderpacks` sem extrair e escolha a shader no Iris. O que ela faz está na [página do projeto](https://github.com/dedeprogames-official/Alvorada#português); abaixo, o que mudou desde a 1.2, que nunca foi publicada.

## English

**New**
- Aquariums. Still water behind glass used to look like a waterfall. Now it is clear water: sunbeams fall through it with the net of the waves in them, and lamps glow inside.
- Smoke is lit by the lamps around it, each in its own colour, and thins out under a roof. It hung in lit rooms like soot.
- Camp fires burn as high as one expects from a camp fire.
- Lanterns light up covered lanes, porches and gateways by day as well.
- Light that comes through stained glass is thrown back into the room in its colour.

**Fixed**
- Soul fire is blue all through: no orange blaze in it, no black smoke above it. The wood of a soul camp fire no longer glows white.
- Thin white lines in flames, and round the glowing parts of some texture packs.
- Rails, pressure plates and trapdoors no longer drown in the grass.
- The light behind a tank or a waterfall is blue, not brown.
- The sea goes on to the horizon without a line where the last loaded chunk ends.
- Patterns that began anew at the origin of the world: lawns had a seam along x = 0 and z = 0, the exit portal of the End had one through its middle, and fireflies, falling leaves, embers and the rocks under the End islands all jumped there. The gusts on the sea did so every 320 blocks.
- Blindness and darkness hide the glare of the sun too.
- With Voxy or Distant Horizons, puffs of smoke no longer vanish in front of the sky.
- The surf stays where it is when one looks at a coast from high up.
- After a teleport no rings and no trodden grass appear out of nowhere.
- Shafts of distant rain fade out at the horizon instead of ending on a line; no ground mist inside houses; no orange grit on pools near candles by day; leaves against the sun flicker less.
- Fire that flies through the Nether lies in front of the haze.

## Português

**Novo**
- Aquários. Água parada atrás de vidro parecia cachoeira. Agora é água limpa: o sol entra em feixes, com a rede das ondas, e as lâmpadas brilham lá dentro.
- A fumaça é iluminada pelas lâmpadas em volta, cada uma na sua cor, e fica mais fina debaixo de teto. Antes parecia fuligem dentro de casa.
- Fogueira com chama do tamanho que se espera de uma fogueira.
- Lanternas iluminam beco coberto, varanda e portão também de dia.
- A luz que passa por vitral se espalha pela sala na cor dele.

**Consertado**
- Fogo das almas azul por inteiro: sem chama laranja no meio e sem fumaça preta em cima. A lenha da fogueira das almas não brilha mais branca.
- Riscos brancos finos nas chamas e em volta das partes que brilham em alguns pacotes de textura.
- Trilho, placa de pressão e alçapão não somem mais dentro da grama.
- A luz que sai de um tanque ou de uma cachoeira é azul, não marrom.
- O mar segue até o horizonte sem a linha onde acaba o último chunk carregado.
- Desenhos que recomeçavam na origem do mundo: o gramado tinha uma costura em x = 0 e z = 0, o portal de saída do End tinha uma no meio, e vaga-lumes, folhas, fagulhas e as pedras embaixo das ilhas do End pulavam ali. As rajadas no mar pulavam a cada 320 blocos.
- Cegueira e escuridão escondem também o clarão do sol.
- Com Voxy ou Distant Horizons, a fumaça não some mais na frente do céu.
- As ondas da praia continuam lá para quem olha do alto.
- Depois de um teleporte não aparecem mais anéis na água nem grama pisada do nada.
- Chuva distante some aos poucos no horizonte, sem linha; sem névoa de chão dentro de casa; sem granulado laranja na água perto de velas de dia; folhas contra o sol piscam menos.
- Fogo que voa no Nether fica na frente da névoa.

# Alvorada 1.2

## English

**Loads in half the time.** Every program now carries only what it uses, and long pieces of code are no longer written out dozens of times by the graphics driver.

**What it costs.** Smoke, surf and spray are only worked out where there is a fire or a coast. From Medium up the pack now draws real grass and leaves, and that costs more than in 1.1. Low leaves them out, and the surf as well.

**New**
- Clouds written anew: soft fields of cumulus in two storeys that shade each other, with gaps, and rows that run to the horizon.
- Real grass blades, twigs with leaves, wheat with ears, flowers and ferns as geometry that moves with the wind.
- Traced light and reflections: streets, rooms, glass and water see the buildings around them, also those outside the picture.
- Deep relief for texture packs, also for packs that only bring normal maps.
- Volumetric smoke and fire, rain with its own drops and splashes, water that runs off the lens, distant mountains.
- Dense, luminous air in tropical biomes; clear air everywhere else.
- Underwater: the whole world in the window above, bent sunbeams, mirrors around it.
- A new settings menu with a cost and a default for every option, one-click styles, in 60 languages.

**Fixed in this version**
- The Nether and the End no longer work out a sky nobody sees.
- Ripe wheat no longer glows orange at night.
- Fireflies stay over green places, in the first hours of the night, away from lamps and never under a roof. Fewer drifting seeds, falling leaves and shooting stars.
- Patterns in glass, waterfalls and the light on the sea floor no longer jump while you walk.
- Smoke of a distant fire no longer shows up on the opposite side.
- No rain mist inside a room.
- Relief is back on magma, glazed terracotta and stone that has just come into view.
- Cracks of a block being mined no longer wipe out its corner shadows.
- Ivy is lit like the wall it hangs on.
- Blocks at the edge of the picture no longer vanish while the view sways.
- The eye settles at the same brightness at any frame rate.
- With chromatic aberration on, the picture stays sharp.
- 282 more blocks have a material of their own: copper lanterns and torches (green flame), doors, signs, stairs, beds and others.

## Português

**Carrega na metade do tempo.** Cada programa leva só o que usa, e o driver da placa não escreve mais o mesmo trecho dezenas de vezes.

**Quanto pesa.** Fumaça, ondas e respingo só são calculados onde há fogo ou praia. Do Médio para cima a shader agora desenha grama e folhas de verdade, e isso custa mais que na 1.1. O Baixo fica sem elas e sem as ondas da praia.

**Novo**
- Nuvens refeitas do zero: campos macios em dois andares que fazem sombra um no outro, com brechas e fileiras até o horizonte.
- Lâminas de grama, galhos com folhas, trigo com espigas, flores e samambaias de verdade, que se mexem com o vento.
- Luz e reflexo traçados: rua, sala, vidro e água enxergam os prédios em volta, também os que estão fora da tela.
- Relevo fundo para pacotes de textura, inclusive os que só trazem normais.
- Fumaça e fogo volumétricos, chuva com gotas e respingos próprios, água escorrendo na lente, serras no horizonte.
- Ar denso e luminoso nos biomas tropicais; ar limpo no resto.
- Debaixo d'água: o mundo inteiro na janela de cima, feixes de sol refratados, espelho em volta.
- Menu novo com custo e padrão em cada opção, estilos de um clique, em 60 línguas.

**Consertado nesta versão**
- Nether e End não calculam mais um céu que ninguém vê.
- Trigo maduro não fica mais laranja aceso à noite.
- Vaga-lumes só sobre o verde, nas primeiras horas da noite, longe de lâmpada e nunca debaixo de teto. Menos poeira, folhas caindo e estrelas cadentes.
- Desenho do vidro, das cachoeiras e da luz no fundo da água não pula mais enquanto você anda.
- Fumaça de fogo distante não aparece mais do lado oposto.
- Sem névoa de chuva dentro de casa.
- Relevo de volta no magma, na terracota vidrada e na pedra que acabou de aparecer.
- Rachadura do bloco sendo quebrado não apaga mais a sombra dos cantos.
- Trepadeira iluminada como a parede em que está.
- Blocos na beirada da tela não somem mais quando a imagem balança.
- O olho chega ao mesmo brilho em qualquer FPS.
- Com aberração cromática ligada a imagem continua nítida.
- Mais 282 blocos com material próprio: lanternas e tochas de cobre (chama verde), portas, placas, escadas, camas e outros.
