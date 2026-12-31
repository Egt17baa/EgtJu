# Diseño de Doble Turno

## Idea

El protagonista es policía de día y asesino de noche. Mata por cuentas personales o a gente que quedó impune.
Se cree un justiciero; el juego no le da la razón. La tensión está en que cada noche deja trabajo para su otro yo.

## Ciclo

1. **Día.** Marcos, tu compañero y amigo, puede ponerte a prueba con una pregunta. Haces un servicio fácil (patrulla, ladrón o testigos).
   Después puedes borrar las pistas de anoche sin que te vean.
2. **Noche.** Eliges entre dos objetivos y compras equipo, que deja recibos. Sigues al objetivo, atacas por la espalda y haces desaparecer el cuerpo.

Cada noche hay más policías, con mejor vista, y más cámaras. Desde la tercera piden refuerzos en coche.

## Reglas

- **3 vidas** compartidas entre día y noche. Pierdes una si te atrapan.
- **Investigación (0 a 100).** Cada crimen suma 5 + 2 x día. Cada pista sin borrar suma 10, cada compra 4 y una mala coartada 8.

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
