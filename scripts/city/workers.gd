class_name Workers
## Waiting for work on another processor core, without getting stuck.


## Work that makes meshes sometimes asks the graphics system something, and that is only answered
## here, on the main core. Only waiting would mean that both wait for each other forever. It may
## even be somebody else's work: few tasks run at the same time, and the rest stand in line.
## So the main core always waits with this, never with WorkerThreadPool alone.
static func wait_for(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		RenderingServer.force_sync()
		OS.delay_usec(200)
	WorkerThreadPool.wait_for_task_completion(task)
