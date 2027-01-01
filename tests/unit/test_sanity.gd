extends TestCase


func test_project_name() -> void:
	check_eq(ProjectSettings.get_setting("application/config/name"), "Vórtice")
