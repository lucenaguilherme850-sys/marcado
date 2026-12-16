# Plano mestre do Marcado

Arquivo único com a visão, o estado atual, tudo que o jogo deve ter e o roadmap em etapas. Escrito em 2026-12-16.

**Como ler as marcações**
- **[DECIDIDO]**: definido pelo Codex (está na bíblia, em `docs/biblia/`, ou nos PRs).
- **[PROPOSTA]**: sugerida pelo Claude na bíblia, ainda em revisão.
- **[EM ABERTO]**: sem resposta. Não foi inventado; está listado na seção 9.
- **[SUGESTÃO NOVA]**: melhoria proposta neste documento, separada do que já está decidido (seção 8). Só entra no jogo se o Codex aprovar.

**Fontes lidas:** `README.md`, `CLAUDE.md` e a bíblia (`docs/biblia/*`, `docs/plano.md`, `docs/analise-do-bloco-de-notas.md`) da branch do PR #4 (ainda não mesclado na `main`), os PRs #1 a #8 e o relatório do teste com bots. Nenhum código do jogo foi alterado.

> Aviso de estado do repositório: a `main` está na versão 0.8.6. Os PRs #1 a #8 estão abertos e não mesclados. A bíblia só existe no PR #4, e o vilão em duas fases no PR #7. Antes de tudo (etapa 0), é preciso decidir a ordem de mesclagem.

---

## 1. Visão e pilares

**Jogo:** terror cooperativo em primeira pessoa, Godot 4.7, até 4 jogadores [DECIDIDO] (o README ainda fala em 4 a 6; ver pergunta em aberto 9.9). Rede por IP, porta 7777. Cenário: Edifício Santa Luzia, 6 andares. Os jogadores são homens contratados para "mais um serviço" que paga muito e adiantado.

**Mecânica central:** o monstro se cola na parede. Quem olha para ele é marcado e perseguido. A marca passa para um amigo que olhe para ele (a menos de 6 m). Para se livrar, você faz um amigo olhar também.

**Pilares [DECIDIDO]** (do bloco de notas do Codex):
1. Empatia com os personagens (o mais importante): mostrar a vida boa antes e a queda depois.
2. Empatia com o ambiente: o jogador sempre sabe onde está.
3. Vilão com objetivo: nada de matar por nada; provoca com a vida dos jogadores ("já estão mortos por dentro"); odiável e imprevisível.
4. Áudio em picos espaçados e aleatórios, nunca contínuo.
5. Ritmo: mais tensão = mais lento e mais detalhe; o clímax quebra o padrão.
6. Imersão sensorial: narrar escuridão, cheiro de mofo.
7. Pareidolia: não descrever tudo; deixar a dúvida trabalhar.
8. Impacto psicológico e final forte (nada de "foi fácil").
9. Técnico: FPS fluido; puzzles com solução e sem poços de bug que prendam o jogador.
10. Cutscenes: vídeos de IA feitos fora do jogo.

---

## 2. Estado atual (versão 0.8.6 na `main`)

| Área | Estado |
|---|---|
| Prédio | 6 andares gerados por `tools/make_floors.gd`; elevador de carga e escada lacrada no mesmo lugar em todos; pé-direito 2,7 m (PR #3). |
| Mecânicas | Fusíveis, armários (23), luz roxa (Q), garrafa (G), frestas e buracos, barulho atrai o monstro, rato + cama elétrica, "monstro fica bravo" (rage), portas com E, elevador real de 10 s, F9 pula andar (teste). |
| Monstro | Gruda na parede, marca, passa a marca; rig 3D por código; velocidade teto 5,1 contra 5,6 do sprint (regra [DECIDIDO]). |
| Co-op | Anfitrião + clientes por IP. Portão só abre com 4 ou mais. Tarefas em equipe nos andares 4 a 6 (PR #5): bombas (4º), escada (5º), relés (6º). |
| Vilão | PR #7: duas fases. Pacto ao fim do 3º andar; monstro possuído do 4º ao 6º (`possessed_test.gd`). |
| Narrativa | `lore.gd` com 13 bilhetes e pichações que ainda citam a síndica Celina. PR #6 reescreve sem a síndica (não mesclado). 3 finais: win, bad, lose. |
| Cutscenes | Texto sobre tela preta, puláveis. Vídeos de IA ainda não existem. |
| Arte | Texturas fotográficas (Biblioteca 3D, ambientCG CC0), modelos da Biblioteca 3D e Hyper3D, monstro por código. Menu com foto da rua. |
| Áudio | Tudo gerado por código em `sfx.gd`; sem vozes. |
| Testes | 9 testes do repositório passam; bots (PR #8) jogam partidas de 1 a 4 jogadores. |

### Achados do teste com bots (PR #8, base PR #7)
Passou: 4 bots do 4º ao 6º andar (final bom), final ruim, final de derrota, pacto em todas as rodadas, partidas inteiras com 2 e 3 jogadores até o 6º andar. Sem erro de script nem trava real nos logs.

Problemas encontrados, do mais importante ao menos:
1. **Vão do elevador estreito:** só passa quem entra perto do centro (z de 14,5 a 15,3). Com 4 no hall, bots se prenderam. Risco de engarrafamento na hora mais tensa. Reprodução: `tests/elevator_walk_test.gd`.
2. **Quinas e folhas de porta abertas prendem** no corredor de 2 m (1º andar: perto de (14,0; 21,4), (41,2; 10,3) ao lado da cama elétrica, (26,1; 7,2), (40,4; 21,5)). Bots precisaram de 3 a 40 empurrões por partida.
3. **Mortes rápidas demais:** o monstro marca a 0,7 a 3 m e pega em ~2 s (pausa do grito 1,6 s). Grupo de 4 bots (sem luz roxa nem garrafa) perdeu em 5 a 14 min.
4. Fase 2 sozinho (modo teste): 9 min para 2 de 3 etapas das bombas, 31 capturas. Com 4 jogadores fica mais leve.
5. **Não coberto:** relés com 1 a 3 jogadores e escada com 1 jogador (limite do bot; o jogo exige 4); grupo de 4 com um rato nos relés (trava de 15 s).
6. **FPS real não medido** (teste headless acelerado 6x; ≈42 ms/quadro não vale).
7. Bot não usa luz roxa, garrafa nem frestas, e lê o código dos relés direto (não o quadro de avisos).
8. Erros de motor nos testes: `look_at()` com origem e alvo iguais em `monster.gd` (linhas 405 e 464) e RPC para peer inexistente em testes de um processo.

---

## 3. Tudo que o jogo deve ter (lista completa)

### 3.1 Núcleo de jogo
- [x] Primeira pessoa, lanterna, agachar, correr com estamina.
- [x] Marca, passagem da marca, luz roxa, garrafa, armários, frestas, rato e cama elétrica.
- [x] Fusíveis (andar 1) e tarefas por andar (disjuntores, bombas, escada, relés).
- [x] Elevador real com viagem de 10 s.
- [x] Dificuldade crescente por andar e rage por item achado.
- [ ] Os 4 personagens jogáveis com escolha no menu (Everaldo, Rodrigo, Cláudio, Wilson).
- [ ] Papel de cada personagem nas tarefas (proposta: quadros de força, bombas, escada, vigia).
- [ ] Final forte (hoje há 3 finais sem o "impacto" pedido).
- [ ] Diretor de ritmo (calma, tensão, pico por andar).

### 3.2 Vilão e narrativa
- [x] Vilão em duas fases no código (PR #7).
- [ ] Voz do vilão ao telefone, rádios e interfones, em picos, citando a vida do jogador.
- [ ] Reescrever bilhetes, pichações e finais sem a síndica (PR #6 é o ponto de partida).
- [ ] "Vida boa antes" dentro do jogo: objetos e lembranças por personagem.
- [ ] Demônio (nome e aparência) e o que Otávio queria recuperar: **[EM ABERTO]**.

### 3.3 Cutscenes
- [ ] 4 cutscenes de abertura (1 por personagem, 40 s, narração em 1ª pessoa, voz do Codex).
- [ ] Cena do pacto, subidas do elevador e finais.
- [ ] Ferramentas grátis para gerar vídeo e voz: **[EM ABERTO]** (a combinação sugerida foi recusada "por enquanto").

### 3.4 Arte e modelos 3D
- [x] Texturas e modelos básicos; monstro por código; eletricista 3D (Hyper3D).
- [ ] Modelos dos 4 personagens (ou variação do eletricista).
- [ ] Monstro fase 1 e variante possuída (olhos vermelhos, rosto deformado) em modelo final.
- [ ] Demônio (aparência em aberto).
- [ ] Objetos de "vida antes" (foto de família, coleira, garrafa, marreta, crachá).
- [ ] Lista de arquivos novos em `assets/modelos/` com créditos em `CREDITOS.md`.

### 3.5 Áudio
- [x] Sons por código: eco, rangidos, gotas, coração, perseguição, abafado no armário.
- [ ] Mapa de picos por andar (quantos e a cada quanto tempo): **[EM ABERTO]**.
- [ ] Vozes: narração das 4 aberturas e falas do vilão (fase 1 humana e calma; fase 2 grave, respiração dupla).
- [ ] Sons finais no lugar dos gerados, onde valer a pena.

### 3.6 Técnico, testes e QA
- [x] Modo leve em placas simples.
- [x] Testes automáticos e bots.
- [ ] Corrigir os achados do teste com bots (seção 2).
- [ ] Medir FPS real por andar, com janela.
- [ ] Teste com 4 jogadores humanos reais.
- [ ] Internet fora da rede local (hoje exige liberar porta; noray planejado).

---

## 4. Roadmap em etapas

Cada etapa tem objetivo, tarefas, critério de pronto e dependências. A ordem segue `docs/plano.md`, ajustada pelo teste com bots.

### Etapa 0: organizar o repositório (sem código novo)
- **Objetivo:** ter uma base única e sem PRs soltos.
- **Tarefas:** decidir a ordem de mesclagem dos PRs #1 a #8 (a bíblia vem no #4, o vilão no #7, o texto no #6, bots no #8); resolver conflitos; atualizar README e versão.
- **Pronto quando:** `main` contém bíblia, vilão em duas fases, bilhetes novos e os testes dos bots; todos os testes passam.
- **Depende de:** revisão do Codex.

### Etapa 1: decidir o que está em aberto (sem código)
- **Objetivo:** fechar as perguntas da seção 9 que travam as etapas seguintes.
- **Tarefas:** final forte; demônio e motivo de Otávio; pacto e ritual de 4; nomes e histórias dos 4; quantidade de picos e falas; 4 ou 6 jogadores; ferramentas de vídeo. Registrar cada resposta em `docs/biblia/decisoes.md`.
- **Pronto quando:** `perguntas-abertas.md` só tem o que é mesmo futuro.
- **Depende de:** Codex.

### Etapa 2: jogabilidade sem poços de bug (prioridade por causa dos bots)
- **Objetivo:** ninguém fica preso, e a morte não vem rápido demais.
- **Tarefas:**
  1. Alargar o vão do elevador (ou suavizar a colisão do batente) e repetir `elevator_walk_test.gd`.
  2. Revisar quinas e portas abertas nos pontos listados; corrigir colisões ou posições.
  3. Corrigir os dois `look_at()` de `monster.gd` (origem = alvo).
  4. Rebalancear a marca (distância mínima e tempo entre marca e captura) sem passar do sprint; o balanceamento deve ser discutido antes porque muda a mecânica (regra: registrar em `decisoes.md`).
  5. Mais bots: usar luz roxa, garrafa e frestas; ler o quadro de avisos.
  6. Cobrir relés com um rato no grupo.
- **Pronto quando:** 4 bots completam as partidas sem empurrão forçado; tempo médio de sobrevivência fica numa faixa combinada; testes passam.
- **Depende de:** Etapa 0.

### Etapa 3: enredo no código (`lore.gd`)
- **Objetivo:** história consistente com a lore nova.
- **Tarefas:** reescrever bilhetes, pichações, ordem de serviço e finais sem a síndica; ligar cada personagem a objetos do andar; cena do pacto.
- **Pronto quando:** nenhuma menção à Celina no jogo; todos os textos revisados pelo Codex.
- **Depende de:** Etapa 1 (itens 2 e 3 da seção 9).

### Etapa 4: personagens e escolha no menu
- **Objetivo:** 4 jogadores, 4 personagens.
- **Tarefas:** tela de escolha; papéis nas tarefas; variações do rig; sincronização na rede; tratar escolha repetida.
- **Pronto quando:** 4 clientes escolhem personagens diferentes e a partida começa; teste de rede cobre isso.
- **Depende de:** Etapa 1 (nomes e histórias).

### Etapa 5: vilão com voz e provocações
- **Objetivo:** vilão odiável e imprevisível.
- **Tarefas:** sistema de falas por telefone, rádio e interfone, com limite de falas por andar; frases que citam a vida de cada personagem; voz mais grave na fase 2; variante visual possuída.
- **Pronto quando:** cada andar tem o número combinado de falas, nunca seguidas; teste verifica o intervalo mínimo.
- **Depende de:** Etapas 3 e 4; gravação de voz.

### Etapa 6: ritmo e áudio
- **Objetivo:** picos, não ruído contínuo.
- **Tarefas:** diretor de ritmo (calma, tensão crescente, pico); revisar `sfx.gd` contra o pilar; lista de picos por andar.
- **Pronto quando:** log de uma partida mostra picos espaçados e aleatórios; Codex aprova numa partida jogada.
- **Depende de:** Etapa 1 (item de picos).

### Etapa 7: final forte
- **Objetivo:** um final que não pareça fácil.
- **Tarefas:** desenhar o final (ainda em aberto); ajustar `END_*` e `ENDING_LINES`; cena final; testar os três caminhos (win/bad/lose) com bots.
- **Pronto quando:** Codex aprova o roteiro e os bots chegam a cada final.
- **Depende de:** Etapas 1, 3 e 5.

### Etapa 8: cutscenes de vídeo
- **Objetivo:** 4 aberturas de 40 s mais pacto e finais.
- **Tarefas:** escolher ferramentas grátis; gravar narrações (Codex); gerar vídeos; encaixar em `cutscene.gd` mantendo o "pular cenas"; todas terminam na fachada às 23h40.
- **Pronto quando:** cada jogador vê só a sua cena e entra ao fim dela; vídeo não trava o jogo em placas simples.
- **Depende de:** Etapa 1 (ferramentas), Etapa 4.

### Etapa 9: arte e modelos finais
- **Objetivo:** trocar protótipo por modelo final onde importa.
- **Tarefas:** monstro e possuído; 4 personagens; objetos de "vida antes"; créditos; limite de custo por modelo (FPS).
- **Pronto quando:** modelos carregam sem queda de FPS acima do limite da Etapa 10.
- **Depende de:** Etapas 3 e 4.

### Etapa 10: desempenho, rede e QA final
- **Objetivo:** FPS fluido e partidas estáveis.
- **Tarefas:** medir FPS real por andar (com janela), incluindo modo leve; resolver acesso pela internet (noray); teste com 4 humanos; rodar toda a suíte e os bots com 1 a 4 jogadores; lista de verificação de lançamento.
- **Pronto quando:** meta de FPS combinada atingida em hardware fraco e forte; 3 partidas completas sem trava.
- **Depende de:** todas as anteriores (pode começar antes, em paralelo).

---

## 5. Marcos
1. **M1 Base limpa:** Etapas 0 e 1.
2. **M2 Jogo justo:** Etapa 2.
3. **M3 História completa em texto:** Etapas 3, 4, 7.
4. **M4 Voz e ritmo:** Etapas 5 e 6.
5. **M5 Pacote final:** Etapas 8, 9, 10.

## 6. Critérios de qualidade (valem em toda etapa)
- Toda mudança de mecânica é registrada em `docs/biblia/decisoes.md`.
- Nada de inventar o que está em aberto; perguntar.
- Monstro nunca passa do sprint do jogador.
- Cada tarefa tem solução e teste que prove que ninguém fica preso.
- Rodar só o teste da área afetada; a suíte completa antes de mesclar.

## 7. Riscos
| Risco | Efeito | Mitigação |
|---|---|---|
| PRs soltos e conflitos | Retrabalho | Etapa 0 primeiro |
| Morte rápida e travas | Jogador abandona | Etapa 2 antes de conteúdo |
| FPS em placas simples | Jogo injogável para alguns | Medição real e modo leve (Etapa 10) |
| Depender de gravação e vídeo externos | Atraso | Texto sobre preto como alternativa já existe |
| Decisões em aberto | Etapas paradas | Etapa 1 cedo |

---

## 8. [SUGESTÕES NOVAS] (separadas do que já foi decidido)

Nada abaixo está aprovado. O Codex escolhe o que entra.

1. **Tutorial curto no 1º andar:** a primeira marca é ensinada pelo próprio jogo (um aviso na parede), para o jogador entender que precisa passar a marca. Baixo custo.
2. **Aviso antes da marca:** um segundo de sinal (som baixo, luz piscando) antes do grito, para reduzir morte "injusta" sem tirar o susto. Responde ao achado 3 dos bots.
3. **Marca com distância mínima:** o monstro não marca a menos de 2 m logo depois de aparecer; dá tempo de reagir.
4. **Elevador sem engarrafamento:** vão mais largo ou entrada em fila automática; cabine com marcas no chão para onde ficar.
5. **Ponto de reencontro por andar:** uma luz fixa e segura (sem o monstro) onde o grupo se reúne, e o rato pode ser levado.
6. **Dificuldade ajustável:** três níveis (tempo de pausa do grito, velocidade, número de ratos) escolhidos pelo anfitrião.
7. **Voz de proximidade (opcional):** o jogador ouve o vilão mais forte quando está só; reforça a solidão. Combina com o pilar de empatia.
8. **Diário do personagem:** ao ler um bilhete, o jogador ganha uma linha na ficha do personagem ("o que o Everaldo lembra"); mostra a "vida antes" sem cutscene.
9. **Modo espectador:** quem morre acompanha outro jogador em vez de ficar parado.
10. **Relatório automático dos bots por commit** (CI), com tempo de sobrevivência e travas, para ver regressões.
11. **Painel de depuração (tecla escondida):** FPS, jogadores, estado do monstro. Facilita a medição da Etapa 10.
12. **Acessibilidade:** legendas para vozes e picos de áudio importantes, e opção de reduzir granulado e piscadas (também ajuda quem tem sensibilidade a luz).

## 9. Perguntas em aberto (não foram inventadas)
1. Final forte: como é, e os 3 finais (win/bad/lose) continuam? Deve combinar com o vilão novo.
2. O pacto no fim do 3º andar e o ritual de 4 pessoas estão aprovados?
3. Qual é o demônio (nome e aparência)? O que Otávio queria recuperar?
4. Como cada personagem mostra a "vida boa antes" dentro do jogo?
5. Quais ferramentas grátis para os vídeos e a voz?
6. Quantos picos de áudio por andar, em que intervalo, e quantas falas do vilão por andar?
7. O cenário continua o Edifício Santa Luzia?
8. Os nomes e as histórias dos 4 personagens estão bons?
9. Número de jogadores: o README diz 4 a 6; a decisão da bíblia é máximo de 4. Qual vale?
10. Ordem de mesclagem dos PRs #1 a #8.
11. Meta de FPS e hardware mínimo.
12. Versão alvo do lançamento e se haverá demo.
