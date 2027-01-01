class_name TestStory
extends RefCounted
## A short story with every kind of step that is walked, for the tests: what it says means
## nothing. It happens in the TestLevel, whose names are the ones of the real places.

const ENDINGS: Array[String] = ["close", "release"]


## As it would come from the file. Each time another one, to spoil it.
static func data() -> Dictionary:
	return {
		"speakers": {"eco": "ECO", "guardian": "GUARDIÁN", "sentinel": "CENTINELA", "vega_4": "VEGA-4", "berrocal": "BERROCAL",
			"odile": "ODILE", "lito": "LITO", "nela": "NELA"},
		"upgrades": {},
		"chapters": [
			{"title": "Uno", "level": "hangar", "steps": [
				{"id": "walk", "type": "marks", "hint": "Entra", "start": "hangar_start", "speed": 6.0,
					"watchers": [{"place": "gate_02", "aside": "gate_00"}],
					"acts": [{"at": "start", "act": "container_placed"}],
					"barks": [{"at": "start", "speaker": "eco", "text": "Uno."}],
					"marks": [
						{"place": "empty_pad", "radius": 3.0, "text": "Ve a uno", "look": "board",
							"barks": [{"at": "go", "speaker": "eco", "text": "Ve ahí."}, {"at": "stay", "speaker": "odile", "text": "Aquí estás ya."},
								{"at": "done", "speaker": "eco", "text": "Bien."}],
							"acts": [{"at": "stay", "act": "engine_half"}]},
						{"place": "board", "radius": 2.5, "text": "Ve a dos", "drips": true, "barks": []}]},
				{"id": "pull", "type": "tow", "load": "container", "to": "container_to", "radius": 3.0, "speed": 3.0,
					"text": "Llévalo", "hint": "Acércate",
					"barks": [{"at": "start", "speaker": "eco", "text": "Eso."}, {"at": "hook", "speaker": "eco", "text": "Ya va."},
						{"at": "half", "speaker": "eco", "text": "Pesa."}, {"at": "done", "speaker": "eco", "text": "Puesto."}],
					"acts": [{"at": "done", "act": "container_placed"}]},
				{"id": "line", "type": "tether", "line": "line", "goal": "lever", "limit": "limit", "home": "line_home", "radius": 3.0,
					"text": "Ve", "back_text": "Vuelve", "hint": "Anda", "back_hint": "Corre",
					"barks": [{"at": "start", "speaker": "eco", "text": "Ahí."}, {"at": "line", "speaker": "eco", "text": "No sigas, no sigas."},
						{"at": "done", "speaker": "eco", "text": "Ya."}],
					"acts": [{"at": "limit", "act": "engine_torn"}]},
				{"id": "south", "type": "combat", "warning": 1.0, "area": "hangar_south", "waves": [{"walkers": 1, "drones": 0}],
					"barks": [], "acts": [{"at": "cleared", "act": "ship_ready"}]},
				{"id": "asked", "type": "ask", "shot": "hangar_vega", "seconds": 0.5, "prompt": "¿Sí?",
					"options": [{"id": "yes", "title": "Sí", "text": "Sí."}, {"id": "no", "title": "No", "text": "No."}]},
				{"id": "after", "type": "marks", "hint": "Entra", "marks": [{"place": "gate_00", "radius": 2.0, "text": "Ve", "barks": []}]},
			]},
			{"title": "Dos", "level": "plaza", "steps": [
				{"id": "any", "type": "marks", "order": "any", "text": "Llama a las tres", "hint": "Entra", "start": "plaza_start",
					"marks": [
						{"place": "odile_door", "radius": 2.0, "barks": [{"at": "stay", "speaker": "odile", "text": "Hola."}]},
						{"place": "lito_door", "radius": 2.0, "barks": [{"at": "stay", "speaker": "lito", "text": "Hola."},
							{"at": "stay", "speaker": "nela", "text": "Hola.", "if": "asked/yes"}]},
						{"place": "nela_door", "radius": 2.0, "barks": [{"at": "stay", "speaker": "nela", "text": "Hola."}],
							"acts": [{"at": "done", "act": "uncover"}]}]},
				{"id": "scene", "type": "cutscene", "shots": [{"id": "house_41", "seconds": 1.0, "point": "bed", "act": "open_41"}]},
				{"id": "bees", "type": "swarm", "flowers": ["flowers_1", "flowers_2", "flowers_3", "flowers_4", "flowers_5", "flowers_6"],
					"home": "hive", "radius": 2.5, "speed": 4.0, "guards": {"after": 3, "places": ["guard_a", "guard_b"]},
					"text": "Llévalas", "home_text": "A casa", "hint": "Pasa cerca", "home_hint": "Entra",
					"barks": [{"at": "start", "speaker": "eco", "text": "Abejas."}, {"at": "group_1", "speaker": "nela", "text": "Una."},
						{"at": "done", "speaker": "nela", "text": "¡Bien!"}],
					"acts": [{"at": "group_6", "act": "dawn"}, {"at": "done", "act": "bees_home"}]},
				{"id": "silence", "type": "marks", "hint": "Anda", "marks": [{"place": "airlock", "radius": 2.0, "text": "Ve", "barks": []}]},
			]},
			{"title": "Tres", "level": "beach", "steps": [
				{"id": "jump", "type": "leap", "text": "Salta", "hint": "Entra",
					"jumps": [{"from": "out_1", "to": "in_1", "seconds": 3.0}, {"from": "out_2", "to": "in_2", "seconds": 3.0, "held": 3.0}],
					"acts": [{"at": "start", "act": "lock_opens"}, {"at": "jump_1", "act": "take_tag"}, {"at": "done", "act": "out_falls"}]},
				{"id": "fight", "type": "combat", "warning": 1.0, "area": "field", "from": ["guard_1", "guard_2"],
					"waves": [{"walkers": 2, "drones": 0}, {"walkers": 0, "drones": 1}], "barks": [],
					"acts": [{"at": "wave_2", "act": "salute"}]},
			]},
			{"title": "Cuatro", "level": "reactor", "steps": [
				{"id": "pairs", "type": "marks", "hint": "Entra", "marks": [{"place": [2.5, -4.0], "radius": 2.0, "text": "Ve", "barks": []}]},
				{"id": "end", "type": "choice", "prompt": "¿Y?", "options": [{"id": "close", "title": "a", "text": "a"},
					{"id": "release", "title": "b", "text": "b"}]},
				{"id": "last", "type": "marks", "ending": "close", "hint": "Entra", "marks": [{"place": [0.0, 20.0], "radius": 2.0, "text": "Ve", "barks": []}]},
			]},
		],
	}


static func step(told: Dictionary, id: String) -> Dictionary:
	for chapter: Dictionary in told["chapters"] as Array:
		for one: Dictionary in chapter["steps"] as Array:
			if one["id"] == id:
				return one
	return {}
