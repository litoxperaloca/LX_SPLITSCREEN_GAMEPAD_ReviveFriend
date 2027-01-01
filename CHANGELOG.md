# Cambios

## 0.1.1 (2026-12-31)

### Arreglos

- Siete opciones de sandbox en español tenían un `%` sin escapar y dejaban avisos `ERROR: Formatting` en `console.txt`. En pantalla se ven igual que antes.

## 0.1.0 (2026-12-30)

Primera versión, para Revive Friend 1.2.8 y el juego 42.23. Probada solo fuera del juego.

### Pantalla partida y mando

- Los rescates funcionan en una partida local. El original solo trabaja conectado a un servidor.
- Cualquiera de los dos puede caer y cualquiera puede rescatar. El original solo contempla al jugador 1.
- A revive con el mejor tratamiento posible; X muestra los tres con sus requisitos escritos, sin tooltips.
- Un cartel por jugador, dentro de su mitad.
- Rendirse se confirma con Y. En el original la pregunta no se podía contestar con mando.
- El que cayó gatea con el stick izquierdo.
- Si al que vuelve se le desconectó el mando, se lo espera sin gastar el tiempo.

### Arreglos

- Al volver conserva lo que otros mods guardan en el personaje. Con el original se perdía.
- Vuelve con lo que tenía en las manos, que al morir se cae al piso.
- El reloj no corre con el juego en pausa y acompaña la velocidad.
- Si otro mod salva al personaje de morir, no se abre un rescate, no le vuelve una infección ya curada y su próxima muerte cuenta.

### Rendimiento

- Sin nadie caído no hace nada por cuadro.
- Morir ya no recorre todos los ítems y todas las líneas de radio y TV del juego. Eso se lee solo si el personaje vuelve.
- El cuerpo se busca en cada cuadro solo los primeros 5 segundos, no mientras dure el rescate.

### Textos

- Revive Friend en español (España y Argentina).
