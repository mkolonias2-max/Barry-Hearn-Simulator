extends Node

func _ready():
	if not Engine.has_singleton("TableBridge"):
		print("TABLE_CHECK_FAILED missing plugin")
		return
	var java=Engine.get_singleton("TableBridge")
	var steps=["returned","classic","interrupted","returned"]
	for k in range(steps.size()):
		var ticket=Crypto.new().generate_random_bytes(16).hex_encode()
		if not java.launch(ticket,JSON.stringify({"players":[{},{}],"ticket":ticket})):
			print("TABLE_CHECK_FAILED launch")
			return
		var status="waiting"
		while status=="waiting":
			await get_tree().create_timer(0.13).timeout
			status=java.status(ticket)
		var checkpoint=JSON.parse_string(java.saved(ticket))
		if status!=steps[k] or not checkpoint is Dictionary or checkpoint.ticket!=ticket:
			print("TABLE_CHECK_FAILED bad callback")
			return
		java.retire(ticket)
		print("TABLE_CHECK_STEP ",k," ",status)
	print("TABLE_HOST_VERIFIED")
