extends TestCase

var _started: int = 0


func test_the_queue_is_empty_before_quitting() -> void:
	_started = 0
	var tasks: Array[int] = []
	for i: int in 8:
		tasks.append(WorkerThreadPool.add_task(_work, false))
	check(_started < 8, "they wait for their turn")
	check(not await AppExit.drain(tree, 0), "gives up if there is no time")
	check(await AppExit.drain(tree), "then it waits")
	check_eq(_started, 8, "none is left in the queue")
	for task: int in tasks:
		WorkerThreadPool.wait_for_task_completion(task)


func _work() -> void:
	_started += 1
	OS.delay_msec(30)
