# LX Revive Friend Split-Screen + Gamepad [B42]

![LX Revive Friend Split-Screen + Gamepad](42/poster.png)

`Project Zomboid B42.23+` · `v0.1.0` · `CC0`

[English](#english) · [Español](#español)

## English

[Revive Friend](https://steamcommunity.com/sharedfiles/filedetails/?id=3862207332) for two players on one PC, with a controller each. It needs that mod enabled and must load after it. The original only works while connected to a server; here its rules also run in a local game.

| Who | What to do |
|---|---|
| The rescuer, next to the body | A: revive with the best treatment available. X: choose between the three. Moving interrupts it. |
| Whoever is down | Left stick: crawl, when the panel says so. A and then Y: give up and create another character. |

With keyboard and mouse, right-click the body to revive and use the movement keys to crawl. You need two ripped sheets, two bandages or two sterilized bandages (First Aid 2). Amounts, times and health are Revive Friend's sandbox options.

The code of the original is not redistributed: its files are read from your installed copy and patched in memory. If an update changes a snippet, you are told on screen when the game starts. So far it was only tested outside the game, with its own Lua engine and two simulated controllers.

## Español

[Revive Friend](https://steamcommunity.com/sharedfiles/filedetails/?id=3862207332) para dos jugadores en la misma PC, con un mando cada uno. Necesita ese mod activo y va después de él. No se redistribuye nada del original: sus archivos se leen de tu copia instalada y se parchean en memoria. Si una actualización cambia un fragmento, se avisa en pantalla al empezar la partida.

### Con mando

| Quién | Qué hacer |
|---|---|
| El que rescata, al lado del cuerpo | A: revivir con el mejor tratamiento que pueda. X: elegir entre los tres, con lo que pide cada uno. Moverse lo corta. |
| El que cayó | Stick izquierdo: gatear, cuando el cartel lo dice. A y después Y: rendirse y crear otro personaje. |

Con teclado y mouse: clic derecho en el cuerpo para revivir, y las teclas de moverse para gatear.

Hacen falta dos trapos, dos vendas o dos vendas esterilizadas (estas con primeros auxilios 2). Las cantidades, los tiempos y la vida con la que vuelve son las opciones de Revive Friend al crear la partida.

### Qué cambia en pantalla partida

- No se pide permiso ni confianza: están en el mismo sillón. El pulso se toma solo al empezar.
- El reloj es el del juego: en pausa no corre y al acelerar se acelera.
- Jugando solo no hace nada: la muerte es la de siempre.

### Cómo está hecho

- `RF_*.lua` y `ReviveFriend.lua`: parches de texto sobre los archivos del original. Los genera `_claude_work/scripts/gen_revivefriend_split.py`; no se editan a mano.
- `LXRF_Core.lua`: lo que las reglas le pedían al servidor (quiénes están, avisar, la hora) y cuándo se trabaja.
- `LXRF_Patient.lua`: el que cayó. `LXRF_Rescuer.lua`: el que rescata. `LXRF_Body.lua`: el modelo mientras gatea. `LXRF_Screen.lua`: el cartel de cada mitad.
- `LXRF_Patch.lua`, `LXRF_Notice.lua`, `LXRF_Target.lua` y `Translate/*/UI.json` también son generados (los textos salen de `textos.json`). El resto de `Translate/ES` y `AR` es la traducción de Revive Friend.

Los parches indispensables de cada archivo son un grupo: si uno no encaja, en pantalla partida no se rescata, en lugar de rescatar a medias.

### Probar

Desde `_claude_work`:

    python scripts/gen_revivefriend_split.py
    bash scripts/test_revivefriend_split.sh

La segunda corre también el original sin parches y verifica que cada error se reproduzca.

### Límites

- Probado solo fuera del juego, con su motor de Lua, dos mandos simulados y personajes de mentira. Falta verlo en partida: el respawn real, el modelo gateando y los demás mods activos.
- Conectado a un servidor se comporta como el original, que solo contempla al jugador 1 de cada PC.
- Si el que cayó gateó más de tres casillas, lo que tenía en las manos queda donde cayó.
- Si se guarda y se sale con alguien caído, ese rescate se pierde.
