# Diseño de Doble Turno

## Idea

El protagonista es policía de día y asesino de noche. Mata por cuentas personales o a gente que quedó impune.
Se cree un justiciero; el juego no le da la razón. La tensión está en que cada noche deja trabajo para su otro yo.

## Ciclo

1. **Día.** Marcos, tu compañero y amigo, puede ponerte a prueba con una pregunta. Eliges uno de dos servicios (ver «Misiones»).
   Después puedes borrar las pistas de anoche sin que te vean.
2. **Noche.** Eliges entre dos objetivos y compras equipo, que deja recibos. Sigues al objetivo, atacas por la espalda y haces desaparecer el cuerpo.

Cada noche hay más policías, con mejor vista, y más cámaras. Desde la tercera piden refuerzos en coche.

## Reglas

- **3 vidas** compartidas entre día y noche. Pierdes una si te atrapan, o si de noche te recogen del suelo con la capucha puesta.
- **Azoteas:** andando no te caes. Trotar contra el pretil te desequilibra, con aviso; correr contra él te tira. De día cuesta la mitad del dinero.
- **Peleas:** a quien pegas responde según su carácter: se defiende, huye o se rinde. Si te tumban, pierdes dinero.
- **Investigación (0 a 100).** Cada crimen suma 5 + 2 x día. Cada pista sin borrar suma 10, cada compra 4 y una mala coartada 8.

## Misiones

**De día** no se repiten hasta agotarlas:

| Servicio | Qué haces |
|---|---|
| Patrulla | Revisar tres puntos calientes |
| Tirón | Atrapar a un ladrón a la carrera |
| Testigos | Interrogar sobre tu propio crimen |
| Persecución | Pegarte a un coche a la fuga hasta que pare |
| Urgencia | Llevar a un herido al hospital a contrarreloj |
| Seguimiento | Seguir a un sospechoso sin acercarte ni alejarte demasiado |
| Atraco | Reducir a dos ladrones por la espalda antes de que huyan |
| Tráfico | Multar cuatro coches; uno es de Marcos |
| Escena del crimen | Recoger tres indicios; uno es tuyo. Entregarlo o guardártelo |
| Rehén | Acercarte caminando y elegir bien las palabras |
| Accidente | Cortar el tráfico con conos y sacar al conductor |
| Desorientado | Encontrar a un anciano preguntando y llevarlo a casa a su paso |
| Mochila | Desalojar a los curiosos a contrarreloj |
| Protección | Escoltar a pie a un testigo y reducir a quien vaya a por él |
| Alarma | Leer el rastro y registrar el callejón correcto; si fallas, echa a correr |
| Control | Escuchar a tres conductores y decidir a quién registrar |
| Convoy | Escoltar un furgón en coche y cortar el paso a quien lo ataca |
| Riña | Separar a dos hombres preguntando lo que nadie ha preguntado |
| Ronda a pie | Hablar con tres vecinos de verdad |
| Humo | Avisar puerta por puerta antes de que se llene de humo |
| Rescate | Sacar en lancha a un bañista a la deriva |
| Bronca | Calmar, o reducir a golpes, a un borracho en un bar |
| Senderista | Subir a la cascada y bajar a un herido a su paso |
| Montaña | Recoger en helicóptero a un escalador en lo alto de la cascada y llevarlo al aeropuerto |
| Fugitivo | Hablar con cuatro viajeros en la terminal y decidir a cuál detener |
| Playa | Fijarse en quién se agacha junto a las toallas y detenerlo |
| Contrabando | Pegarse a una lancha con otra hasta que pare y recoger los fardos |
| Azotea | Subir por dentro de un edificio y atrapar a un ladrón entre la maquinaria |
| Búsqueda aérea | Sobrevolar el valle hasta ver el humo de una avioneta caída |

**De noche** la ficha del objetivo avisa de cómo se protege:

| Tipo | Qué exige |
|---|---|
| Rutina | Seguirlo y esperar |
| Protección | Encontrar el hueco entre dos escoltas |
| Cita | Atacar a oscuras en el parque |
| Encierro | Llamarle desde una cabina para que salga |
| Coche | Sabotearlo para que se quede mirando el motor |
| Fortaleza | Colarse en el puerto, con guardias y cámaras |
| Paranoico | Acercarse a alguien que se gira a menudo |
| Obra iluminada | Cortar la luz para dejar a oscuras focos, cámaras y guardias |
| Escolta de uniforme | Quitarle el uniforme al guardia aislado y pasar por uno de ellos, caminando |
| Al volante | Embestir su coche para que se baje |
| Dos socios | Esperar a que el que le cubre la espalda se aparte a fumar |
| Imitador | Alcanzarlo antes de que él alcance a una mujer |
| Señuelo | Distinguir al objetivo del policía que se hace pasar por él |
| Huida | Alcanzarla antes de que llegue a su coche; si llega, seguirla por carretera |
| Sin rostro | Robar su agenda de un coche vigilado para saber quién es |
| Yate | Abordar su barco en mitad del estrecho |
| Acampada | Buscarlo junto a la laguna del valle, sin calles ni farolas |
| Aeroclub | Entrar entre hangares vigilados mientras prepara su avioneta |
| En lo alto | Sorprenderlo en una azotea, o empujarlo cuando se asoma |
| En la arena | Seguirlo por la playa de noche, con un escolta |

Dos recursos para todas: el **aviso falso** desde una cabina, que aleja a los policías cercanos, y la **sala de pruebas** de la comisaría, un robo opcional que quita 15 puntos a la investigación.

## Ritmos

Caminar (1,75 m/s) no hace ruido, trotar (3,6) se oye a 2,4 m y correr (6,6), a 6 m. La lluvia y el viento tapan los pasos.
Saltar pasa por encima de lo que no llega a la cintura; al trote o corriendo, en la calle y en las azoteas, se salta solo.

## Trabajos manuales

`gesto.gd` anima cada trabajo con su herramienta: cinemática inversa en brazos y piernas, dedos que se cierran sobre el mango y efectos en el mundo.
Un toque empieza, moverse interrumpe y mientras dura cualquiera puede verte.

| Trabajo | Duración | Qué se ve |
|---|---|---|
| Enterrar en el pinar | 15 s | Cava con pala, empuja el cuerpo a la fosa, la tapa y la aplana |
| Obra | 10 s | Lo mete en un encofrado y lo cubre de hormigón a paladas |
| Puerto | 8 s | Lo ata a un saco de cemento y lo empuja al agua |
| Cargar, maletero | 3 s | Se lo echa al hombro; la tapa del coche se abre y se cierra |
| Cámaras y cuadros eléctricos | 4 a 6 s | Destornillador y disco fuera, o alicates, cables y chispas |
| Puertas, celda, valla | 4 a 6 s | Palanca, destornillador o cizallas |
| Pistas | 5 a 7 s | Quema la declaración con un mechero o recoge y friega los restos |

Deshacerse de un cuerpo exige sacarlo del maletero. Si dejas la fosa a medias, el cuerpo se queda allí y puedes volver a terminar.

## Choques

Al chocar, los dos coches se reparten la velocidad: el otro sale empujado y gira, la chapa se hunde donde ha sido el golpe, saltan cristales y se apagan los faros rotos.
Quien conduce se para con los intermitentes puestos y luego sigue. El daño resta velocidad a tu coche y, si es grave, echa humo.

## Coches

Se puede subir a cualquiera, de día y de noche. Si lleva gente, el conductor se baja: de uniforme lo requisas y el barrio se fía menos de ti;
de noche es un robo, y quien conducía huye y llama a la policía si no le haces colgar. Solo se resisten los que la misión necesita cerrados.
De día circulan entre una y tres patrullas, según el día, que a veces acuden a un aviso con la sirena, y puede haber alguno aparcado. Los compañeros te ceden el suyo.
Se ve a quien conduce cualquier vehículo, salvo el avión de línea. Si el coche se sale por un cortado, cae, se destroza y hay que volver a empezar: de día, hospital; de noche, una vida.

## Aeronaves

- **Helicóptero:** sube cuando el rotor ha cogido vueltas. Se posa en cualquier sitio llano, también en azoteas.
- **Avioneta y avión:** hay que coger velocidad en la pista; si van demasiado despacio, entran en pérdida.
- Un golpe fuerte las avería y el jugador acaba en el hospital. Se compran en el aeroclub o se toman prestadas.

## Mapa y objetos

- **Mapa:** se arrastra, se amplía y se reduce. Tiene buscador, categorías y fichas; «Cómo llegar» traza la ruta por las calles, también en el minimapa.
- **Objetos:** cada uno tiene su icono, nombre, color de categoría y uso. Uno queda a mano para usarlo sin abrir la bolsa. De lo que se gasta caben 5.
- **Prismáticos:** dicen qué es y a qué distancia está lo que se mira. **Linterna:** alumbra, pero de noche se te ve de más lejos. **Cuchillo:** duplica el daño en una pelea y asusta a quien lo ve.
- El juego se para mientras la libreta está abierta.

## Clima

Despejado, nublado, llovizna, lluvia, tormenta, niebla y ventoso, con cambios durante la partida.
La lluvia moja el suelo y forma charcos, la niebla y el agua acortan la vista de los vigilantes y el coche agarra y frena peor en mojado.

## Inteligencia de los personajes

- **Peatones** (`mente.gd`): cada uno es miedoso, curioso, valiente o despistado. Charlan, miran escaparates o el móvil, abren el paraguas o se refugian.
- **Vecinos** (`vecinos.gd`): de día se puede hablar con cualquiera. Opinan sobre la justicia, recuerdan si les has empujado y se fían más o menos de ti según el barrio.
  Un barrio que se fía da soplos (menos vigilancia esa noche), entrega grabaciones y tarda más en llamar a la policía. Defender al asesino levanta sospechas.
- **Calle:** cruzan por los pasos de cebra con su semáforo, se esquivan entre ellos, te siguen con la mirada y se quejan si los atropellas corriendo.
- **Testigos:** quien ve un ataque, un cuerpo o algo ilegal huye y llama a la policía. Hasta que termina la llamada se le puede obligar a colgar.
- **Policía de noche** (`nivel.gd`): ven algo más de 180° por delante (de lado tardan más en darse cuenta) y se reparten el trabajo. Uno persigue y los demás cortan el paso; si te pierden, registran la zona; si encuentran un cuerpo, dan la alarma.
- **Patrón:** si repites sitio para los cuerpos, la policía lo nota y lo vigila la noche siguiente.
- **Objetivos:** si oyen pasos detrás demasiado rato, se dan la vuelta.
- **Tráfico:** circula al azar, respeta los semáforos, frena ante la gente y adelanta a los coches parados.

- **Mujeres de la noche** (`nocturnas.gd`): cuatro mujeres adultas que trabajan en la calle en Malasombra y El Faro. Son informadoras: venden lo que han visto. Si defiendes a una de un cliente violento, te da una coartada.

Todo eso son reglas escritas en GDScript. Aparte, `cerebro.gd` permite hablar por escrito con los vecinos usando un modelo de lenguaje local y opcional:
las reglas deciden qué sabe cada uno y el modelo escribe toda la conversación, también las preguntas que propone. Cada vecino tiene nombre, edad, oficio, carácter y un secreto, y su respuesta trae un ánimo que cambia lo que hace (enfadarse, asustarse o pelear).
Funciona sin conexión y no envía datos.

## Los dos finales

Cómo te atrapan cambia la escena de la detención, no el final: **al escapar de prisión eliges entre dos carreteras**, la ciudad (final malo) o lejos de todo (final bueno).
Al terminar uno se ofrece el otro, y desde «Finales», en el menú principal, se juega cualquiera de los dos en cualquier momento.
Ese repaso empieza de cero y no guarda nada salvo que el final se ha visto: la partida guardada, si la hay, queda como estaba.

**La traición.** Gastas las 3 vidas. Marcos encontró tu capucha y es él quien llama a la policía.

**El error.** Sobrevives seis noches o la investigación llega a 100. La doble vida agota y cometes un error.
Sale de **lo que más descuidaste** (cámaras, cuerpos, testigos, compras o coartadas). Hay interrogatorio, juicio y prisión.

**Final malo: La lista infinita.** Vuelves a la ciudad como fugitivo y matas a los cuatro policías que te detuvieron, Marcos el último.
Al terminar no sientes nada, así que la lista crece: primero otro país, luego todos. El castigo es que nunca hay un último nombre.

**Final bueno: Tierra.** No vuelves: acabas en una granja, plantando patatas y repasando lo que hiciste.
No es perdón. Es la decisión de no hacer más daño.

**Por qué funcionan juntos.** Los dos pasan por la misma prisión y la misma valla. Lo que cambia es el motivo para salir:
uno sale con nombres en la cabeza y el otro quiere que se callen. El malo responde a una traición y convierte la justicia en excusa;
el bueno no tiene a quién culpar y por eso puede parar.

## Ciudad

- **Nueva Almudena:** 9 x 9 manzanas (unos 500 m de lado), con centro de rascacielos, parque, puerto, obra, pinar y comisaría.
- **Puerto Claro:** la ciudad de enfrente, con paseo marítimo, playa y faro. Se llega por el puente o por mar.
- **Valle del Salto:** al oeste, con carretera, río, laguna, sendero y cascada.
- **Aeropuerto de Almudena:** al sur, con terminal, torre, pista, aeroclub y helipuertos. Hay vuelos regulares que despegan y aterrizan.
- **Edificios:** todos tienen un comercio abierto y un portal con ascensor al último piso y a la azotea. Arriba, las salidas están señaladas y hay escaleras entre el último piso, la azotea y la calle.
- **Señales:** pórticos en las calles principales indican el puente, la playa, el aeropuerto y el valle.

Los peatones y el tráfico se recolocan cerca del jugador, así que hay vida en cualquier calle con un coste fijo.

## Decisiones técnicas

- Los personajes se mueven sobre una rejilla A* de 2 m, sin física. Solo el jugador y los coches usan física.
- Los edificios y el mobiliario van en MultiMesh por distritos. Los materiales se comparten.
- Las misiones son corrutinas que esperan al pulso del propio nivel: al cambiar de nivel, mueren con él.
- Las pruebas automáticas teletransportan al jugador. Comprueban reglas, transiciones y finales, **no** la dificultad.
