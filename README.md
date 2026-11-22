# MetBefore

**Ya nos conocíamos.** Un addon para WoW Forever que te deja apuntar a la gente con la que juegas, con una nota, y te avisa cuando vuelves a coincidir con ella.

- 👍 **Guay**: "Al nivel 25 nos juntamos otra vez y le damos a la mazmorra X"
- 👎 **No volver**: "Falta al respeto a los principiantes"
- ⚪ **Neutral**: solo una nota

Sin agregar a nadie de amigo y sin acabar con mil contactos que no sabes quiénes eran.

## Qué hace

- **Aviso al formar grupo.** Cuando alguien de tu lista entra en tu grupo (o tú en el suyo), sale un aviso en pantalla con su nota y suena un sonido: alerta de banda si es un "no volver", aviso suave si es alguien guay. También queda escrito en el chat.
- **Nota en el tooltip.** Al pasar el ratón por encima de alguien apuntado, ves su nota.
- **Clic derecho → MetBefore.** En el retrato, el chat o el grupo: *Añadir nota*, *+ Guay* o *- No volver*.
- **Recordatorios por nivel.** Si la nota dice "nivel 25" (o "lvl 25", "nv 25"...), el recordatorio se rellena solo, y al llegar a ese nivel te avisa de con quién habías quedado. Solo salta en el personaje con el que lo pusiste.
- **Recientes.** Guarda la gente con la que has ido formando grupo (los últimos 60), para que puedas apuntar a alguien aunque ya se haya ido.
- **Aviso por susurro.** Si alguien de tu lista te susurra, te lo recuerda (una vez por sesión).
- **Cuenta los encuentros.** "Os habéis cruzado 3 veces · Última vez: 22/11/2026 (Minas Brazanegra)".
- La lista es **la misma para todos tus personajes** y es **privada**: nadie del grupo sabe que lo tienes apuntado.

## Comandos

| Comando | Qué hace |
|---|---|
| `/mb` | Abre o cierra tu lista |
| `/mb add [Nombre] [nota]` | Abre el editor (sin nombre usa tu objetivo) |
| `/mb + Nombre nota` | Apunta como guay al momento |
| `/mb - Nombre nota` | Apunta como no volver al momento |
| `/mb del Nombre` | Borra |
| `/mb check` | Revisa ahora tu grupo |
| `/mb test` | Muestra un aviso de ejemplo |
| `/mb reset pos` | Devuelve el aviso a su sitio |
| `/mb Nombre` | Escribe en el chat lo que tienes de esa persona |

El aviso se mueve con **Mayús + arrastrar**. Clic lo cierra; clic derecho lo cierra y abre la lista.

En el editor, **Intro** guarda y **Mayús + Intro** hace un salto de línea.

## Instalación

1. Cierra WoW Forever.
2. Copia la carpeta `MetBefore` en `_forever_\Interface\AddOns\`. Debe quedar así:
   `_forever_\Interface\AddOns\MetBefore\MetBefore.toc`
3. Abre el juego y comprueba en la lista de AddOns que MetBefore está activado.
4. Escribe `/mb test` para ver cómo es el aviso.

Si el juego lo marca como desactualizado, activa "Cargar addons desactualizados".

## Límites

- Un addon solo ve **nombre y reino**. Si alguien juega con otro personaje o se cambia el nombre, no hay forma de saberlo.
- Sin tenerlo de amigo, el juego no deja saber si alguien está conectado: el aviso salta cuando coincidís (grupo, susurro o ratón encima).

## Licencia

MIT. Mira [LICENSE](LICENSE).
