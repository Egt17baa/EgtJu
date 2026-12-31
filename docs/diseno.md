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

- **3 vidas** compartidas entre día y noche. Pierdes una si te atrapan.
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

Dos recursos para todas: el **aviso falso** desde una cabina, que aleja a los policías cercanos, y la **sala de pruebas** de la comisaría, un robo opcional que quita 15 puntos a la investigación.

## Los dos finales

**Final malo: La lista infinita.** Gastas las 3 vidas. Marcos encontró tu capucha y es él quien llama a la policía.
Escapas de prisión, vuelves a la ciudad como fugitivo y matas a los cuatro policías que te detuvieron, Marcos el último.
Al terminar no sientes nada, así que la lista crece: primero otro país, luego todos. El castigo es que nunca hay un último nombre.

**Final bueno: Tierra.** Sobrevives seis noches o la investigación llega a 100. La doble vida agota y cometes un error.
El error sale de **lo que más descuidaste** (cámaras, cuerpos, testigos, compras o coartadas). Hay interrogatorio, juicio y prisión.
Escapas, pero no vuelves: acabas en una granja, plantando patatas y repasando lo que hiciste.
No es perdón. Es la decisión de no hacer más daño.

**Por qué funcionan juntos.** Los dos pasan por la misma prisión y la misma valla. Lo que cambia es el motivo para salir:
uno sale con nombres en la cabeza y el otro quiere que se callen. El malo responde a una traición y convierte la justicia en excusa;
el bueno no tiene a quién culpar y por eso puede parar.

## Ciudad

Nueva Almudena: 9 x 9 manzanas (unos 500 m de lado), con centro de rascacielos, parque, puerto, obra, pinar y comisaría.
Los peatones y el tráfico se recolocan cerca del jugador, así que hay vida en cualquier calle con un coste fijo.

## Decisiones técnicas

- Los personajes se mueven sobre una rejilla A* de 2 m, sin física. Solo el jugador y los coches usan física.
- Los edificios y el mobiliario van en MultiMesh por distritos. Los materiales se comparten.
- Las misiones son corrutinas que esperan al pulso del propio nivel: al cambiar de nivel, mueren con él.
- Las pruebas automáticas teletransportan al jugador. Comprueban reglas, transiciones y finales, **no** la dificultad.
