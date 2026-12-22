# Vórtice: biblia de la historia

El guion está en `data/campaign_es.json`. Si una línea contradice este documento, uno de los dos está mal y se corrige.

## La historia en cinco frases
Una voz amable despierta a un robot sin memoria y le pide ayuda para salir de una estación vacía. La voz es el reactor: un trozo de agujero negro que la gente enjauló para tener luz. El robot cuidaba de esa jaula y era el único que lo trataba como a alguien. Quien mandaba no supo elegir entre dormirlo y soltarlo, y se fue. Ahora elige el robot, que hasta hoy solo había obedecido.

## Reglas del mundo
1. **El fragmento.** La compañía arrancó un trozo del agujero negro y lo encerró en una jaula. Tira de todo sin gastar nada, y de ese tirón sale la luz. Está vivo.
2. **El guante.** Es la herramienta de la jaula y lleva una esquirla del mismo fragmento: por eso atrae la chatarra, y por eso crece con lo que traga. Es la pieza que le falta a la jaula. Metido en su hueco, la cierra del todo; girado, la abre.
3. **La esquirla vive de VEGA-7.** Con VEGA-7 apagado, duerme. El guante solo se quita en el hueco de la jaula. Si se rompe fuera, la esquirla queda suelta y la jaula revienta.
4. **Se atraen.** Cerca, el guante es la llave. Demasiado lejos, el tirón rompe la jaula: el muelle es el punto más alejado que aguanta. Con la jaula ya abierta o cerrada del todo, esto deja de contar.
5. **El Guardián sujeta la jaula.** Sin mantenimiento, la jaula cede poco a poco. Cuando Ibarra apagó a VEGA-7, el Guardián ocupó su puesto y la mantiene en pie desde entonces. Sin él dura minutos. Si revienta, el fragmento se parte y se lleva por delante la estación, a ECO y las cápsulas.
6. **La voz.** ECO habla por cualquier altavoz, aunque no tenga corriente, y con el tiempo se cuela por los cables. No alcanza lo que está aislado: los centinelas (sin red), el Guardián, el bloqueo de las cápsulas y la compuerta, y los registros de las compuertas.
7. **Cerrada del todo**, la jaula no da luz y el fragmento duerme para siempre. Horizonte sigue con sus placas, que dan para vivir allí.
8. **Abierta**, el fragmento vuelve al agujero negro y arrastra la estación.
9. **Todos los fragmentos salieron del mismo agujero negro.** Cuando a uno le pasa algo grande, las esquirlas de los demás lo notan. Esa llamada despierta un momento a las demás esquirlas, aunque estén sin su VEGA o en una jaula cerrada.

## El tiempo
Junto al agujero negro el tiempo pasa más despacio: **un año en la estación son unos diez fuera**. Solo usamos la idea general; no pretendemos que la cifra salga de un cálculo. El número de cada registro es el día de estación desde que se encendió el reactor.

| Estación | Fuera | Qué pasa |
|---|---|---|
| Día 1 | Año 0 | Se enciende el reactor. Ibarra tiene 35 años. Turnos de un año: diez en casa. |
| Día 12 | Mes 4 | La compañía ya ha encargado otras nueve estaciones. |
| Día 87 | Año 2 largo | El fragmento se mueve hacia la ventana. Ibarra pide centinelas. |
| Hacia el 100 | Año 3 | Tras cien días gritando, le contesta un altavoz. Se queda con el nombre: ECO. |
| Días 202 y 203 | Año 5 y medio | Ibarra desconecta el asistente. A la mañana siguiente, el asistente le da los buenos días. |
| Día 340 | Año 9 | Evacuación. Ibarra, con 36, borra y apaga a VEGA-7 y lo deja en el muelle. «Vuelvo en un mes». |
| Tres años después | Año 39 | ECO llega al muelle por los cables y despierta a VEGA-7. Empieza el juego. |
| El mismo día | Año 39 | Final. Ibarra tiene 66 años. |

Meridiano está a la misma profundidad y se encendió más tarde. Con el aviso de Ibarra en un cajón, la compañía copió el protocolo de Horizonte: gente fuera, VEGA apagado.

## Personajes

| | Quiere | Teme | Oculta | Cómo habla |
|---|---|---|---|---|
| **VEGA-7** | Al principio, cumplir. Al final, decidir | No tiene miedo propio hasta que hay algo que perder | Nada: no lo recuerda | Mayúsculas y muy pocas palabras. Calla hasta los finales |
| **ECO** | Volver a casa | El silencio, que nadie conteste | Que es el reactor. Miente tres veces: los robots «averiados» (y la alarma, que culpa de ellos), la «estática» y «yo no oigo ninguna voz». En `confession` admite las tres: si los centinelas funcionaban bien, tampoco era estática | Tutea. Frases cortas, preguntas, verbos de caer, tirar y pesar |
| **Ibarra** | Arreglar lo que hizo | Elegir mal | A la tripulación, lo que vio. En los registros ya no oculta nada | Cuenta: centímetros, días, semanas. Seca. Lo que duele lo dice al final y corto |
| **Centinelas** | Que el guante no llegue al núcleo | Saltarse el protocolo | Nada, pero nadie les pregunta | De usted, como megafonía: por favor, gracias, disculpe |
| **Guardián** | Que llegue su relevo | Fallarle a Ibarra | Nada | Tutea. Órdenes secas y palabras de turno: puesto, relevo |

**VEGA-7.** Pierde la memoria y a la única persona que lo apreciaba, sin saberlo. Aprende que quienes le dan órdenes tenían un motivo y ninguno se lo dijo. Obedece a ECO, resiste a los centinelas y al final nadie le manda. Sus primeras palabras son una mentira piadosa, aprendida de ECO.

**ECO y VEGA-7.** ECO lo necesita y además le tiene cariño. Las dos cosas son verdad y por eso duele. En su última conversación cuenta lo que va contra él («Preferiría no habértelo dicho»).

## Qué se sabe y cuándo

| Escena | Pasa | Deja |
|---|---|---|
| `wake`, `hello` | Corriente no autorizada: ECO ha llegado al muelle | La pantalla desmiente a ECO sobre la alarma |
| `training` | ECO comprueba el guante | «Antes lo hacías sin mirar»: ya se conocían |
| `contact`, `dock_first` | La alarma trae al centinela | Piden que se apague, no que se rinda |
| `first_log` | La compuerta reconoce a VEGA-7 y pone el registro | Nueve estaciones más, cada una con su reactor y su VEGA; VEGA-7 saluda a las máquinas |
| `leave_dock` | ECO propone el trato | El bloqueo se quita en el reactor; ECO pide que lleve el guante |
| `deck_arrival` | Primera ventana grande | ECO le habla al agujero negro y no contesta |
| `second_log` | | Aquí el tiempo va más despacio. El reactor se mueve. ECO echa de menos a Ibarra |
| `cargo_2` | | Cuidan el guante más que ellos mismos |
| `third_log` | | El asistente está desconectado y saluda |
| `truth`, `confession` | Último registro, ya ante el reactor | Quién es ECO, qué es el guante, qué hizo Ibarra |
| `core_arrival` | **La escena tranquila** | Qué perdió VEGA-7 |
| `guardian_talk`, combate | El Guardián cumple | El precio de soltar a ECO |
| `guardian_falls`, `last_talk` | Cae el bloqueo y la jaula empieza a ceder: hay que elegir ya | El dilema entero, dicho por quien sale perdiendo |

## El dilema
- **Cerrar.** Cuesta a ECO: quien confió en ti no vuelve a despertar. Se elige porque esa jaula es lo único que demuestra que los fragmentos están vivos, y quedan otros nueve encerrados.
- **Abrir.** Cuesta Horizonte y la jaula, que era la prueba: los otros nueve quedan más lejos. Se elige porque nadie debe pagar encerrado la libertad de los demás.

## Lo que se siembra y se recoge

| Qué | Se siembra | Se recoge |
|---|---|---|
| «Buenos días» | `hello`, `first_log`, `third_log` | `core_arrival`; última palabra a ECO en **los dos** finales; la voz de Meridiano |
| «Dije un mes» | `truth` | Ibarra, en **los dos** finales |
| «Tres años. O treinta» | `hello`, `second_log` | Los treinta años de Ibarra |
| La memoria borrada | `hello`, `training` | `truth` (Ibarra lo admite), `core_arrival` |
| «Digamos» | `hello` | `confession`; «DIGAMOS QUE NO»; epílogo |
| «No contesta» | `deck_arrival`, `cargo_3` | Cerrar: «Aunque no conteste». Abrir: «Me contestan» |
| La ventana de los cinco minutos | `deck_arrival` | Cerrar: VEGA-7 vuelve a pararse en la ventana |
| «Deja de tener prisa» | `deck_arrival` | Abrir: la caída de Horizonte |
| «Yo te saco de aquí» | `leave_dock` | `last_talk`; abrir: «tiro de todo menos de ti» |
| El turno y el relevo | `core_arrival`, `guardian_talk` | `guardian_falls`: «EL RELEVO ERES TÚ» |
| Las otras nueve | `first_log` | `last_talk`, epílogo |
| «Apáguese» | `contact` | Epílogo: «NO TE APAGUES» |

## ¿Y por qué no...?
1. **¿...destruyen los centinelas a VEGA-7 dormido?** Romper el guante suelta la esquirla. Apagado, VEGA-7 es su mejor caja fuerte. Por eso disparan para apagarlo y tienen orden de no rozar el guante.
2. **¿...le quitaron el guante?** Solo sale en el hueco de la jaula, y eso ya es cerrarla.
3. **¿...se lo llevó Ibarra, o lo tiró al espacio?** Demasiado lejos, el tirón rompe la jaula, aunque el Guardián la sujete (regla 4).
4. **¿...cerró Ibarra la jaula ella misma?** Podía mandárselo a VEGA-7. No supo si era un arreglo o una muerte. Llevaba dos semanas sin elegir, y se fue para no hacerlo.
5. **¿...no volvió al mes?** La compuerta solo se abre por dentro o con su llave, y la compañía se la quitó y archivó su aviso. Forzar el casco podía romper la jaula. Esperó lejos, en su nave, la *Paciencia*, mirando la compuerta con un telescopio. Lejos a propósito: cerca, el tiempo también habría ido despacio para ella.
6. **¿...no llamó por radio?** Ella mandó cortar la antena para que ECO no saliera por ella. El Guardián no puede oírla: él espera a Ibarra y ella espera una puerta.
7. **¿...llega justo al final?** No llega: llevaba allí treinta años. Al caer el Guardián se abre la compuerta, y ella lo ve. El viaje hasta la estación queda fuera de plano.
8. **¿...no abre ECO la jaula?** Necesita el guante y alguien que lo mueva. Las máquinas no le bastan.
9. **¿...tardó tres años en despertarlo?** El muelle estaba desconectado. Avanzó por los cables, y al darle corriente saltó la alarma.
10. **¿...no controla ECO a los centinelas?** No tienen red, a propósito. Por eso se avisan a voces.
11. **¿...no borró ECO los registros?** Están en las compuertas, aisladas. Ibarra las dejó para que sonaran al paso de VEGA-7.
12. **¿...borró Ibarra la memoria?** VEGA-7 le había cogido cariño a ECO y habría abierto. Dejarlo dormido y sin recuerdos era su manera de no arriesgarse.
13. **¿...sigue VEGA-7 después de saber la verdad?** El bloqueo de las cápsulas se quita allí, no puede alejarse con el guante y, si se queda, lo apagan. Además, ahora sabe que allí hay alguien.
14. **¿...no se va sin elegir, con las cápsulas abiertas?** Regla 5: sin el Guardián la jaula dura minutos, y si revienta, la cápsula tampoco se salva. Tampoco puede esperar a Ibarra. No elegir es la peor de las tres.
15. **¿...no se copian las pruebas?** Ibarra ya llevó grabaciones y nadie la creyó. Una grabación se falsifica; una jaula con un fragmento dentro, no.
16. **¿...no arrastra ECO la cápsula?** Porque no quiere: tira de todo menos de VEGA-7. Lo había prometido.
17. **¿...llama VEGA-4 justo después?** Su esquirla ha notado lo ocurrido con ECO y lo ha despertado (regla 9). Es una consecuencia.
18. **¿...avisa ECO de que la jaula cederá sin el Guardián antes del combate?** No lo sabe hasta que la nota ceder. En cuanto lo sabe, lo dice.
19. **¿...dice la voz de Meridiano lo mismo que ECO?** Es otro trozo de lo mismo, aprendió a hablar en los altavoces de otro asistente y lo saluda como saludan los VEGA.

## Hacia la V2
La historia de Horizonte queda cerrada: ECO tiene un final, Ibarra ha vuelto a encontrar a VEGA-7 y VEGA-7 ha elegido.

El epílogo abre otra puerta: VEGA-4 está despierto y solo en Meridiano, con una voz muy amable. La V2 es cooperativa: VEGA-7 y VEGA-4, dos robots y un reactor que quizá no quiera lo mismo que ECO.
- **Si se cerró:** hay prueba, pero VEGA-7 llega sin guante. Tendrá que hacerse con uno allí: cada estación nueva lleva uno de repuesto.
- **Si se abrió:** VEGA-7 lleva el guante, pero nadie los cree.
- **Los recuerdos de VEGA-7.** En el final de abrir, Ibarra dice que se los debe. Si guardó una copia, dónde está y qué hay en ella es un hilo para la V2. En el de cerrar vale igual: están borrados y ella sigue viva.

El juego guarda el último final alcanzado en `user://campaign.cfg` (`ending="close"` o `"release"`) para que la V2 pueda leerlo. Sin decidir: qué ha sido de la gente de Meridiano y qué quiere su voz.
