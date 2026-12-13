# Marcado

Jogo de terror co-op para 4 a 6 jogadores, feito no Godot 4.7.
O monstro se cola nas paredes, dá o susto em quem olha para ele e persegue só essa pessoa. Para se livrar, você faz um amigo olhar também.

Este é o protótipo da **fase 1 (rede primeiro)**: tudo em blocos cinza, sem monstro ainda.

## O que já tem

- Térreo do prédio: saguão, corredor com 10 apartamentos e o elevador de carga no fim.
- Primeira pessoa com lanterna (F), agachar (Ctrl ou C), correr com estamina (Shift) e balanço de câmera.
- Multiplayer: um hospeda e até 5 entram pelo IP (porta 7777).
- Mínimo de 4 jogadores: o portão vermelho só abre quando o anfitrião aperta ENTER com 4 ou mais.
- HUD com os 5 fusíveis no topo (ainda sem fusíveis no mapa).

## Como testar

1. Abra a pasta no Godot 4.7.2 ou mais novo e aperte F5.
2. Um jogador clica em **Hospedar partida**. Os outros digitam o IP dele e clicam em **Entrar**.
3. Para testar sozinho, marque **Modo teste** antes de hospedar.

Na mesma casa (mesma rede), use o IP local do anfitrião (por exemplo 192.168.0.10).
Pela internet, o anfitrião precisa liberar a porta 7777 (UDP) no roteador. Isso será resolvido na fase seguinte com o noray.

### Teste automático pela linha de comando

```
godot --headless --path . -- --host --name=Ana --autostart --quit-after=9
godot --headless --path . -- --join=127.0.0.1 --name=Bia --quit-after=8
```

Cada instância imprime uma linha `[TESTE]` com quantos jogadores viu e se a partida começou.

## Estrutura

- `scripts/network.gd`: conexão, lista de jogadores, regra do mínimo de 4 e controles.
- `scripts/main.gd`: menu, saguão e início da partida.
- `scripts/world.gd`: mapa em blocos cinza, luzes e spawn dos jogadores.
- `scripts/player.gd`: movimento, lanterna, agachar, estamina e balanço de câmera.
- `scripts/hud.gd`: fusíveis, mira e estamina.
