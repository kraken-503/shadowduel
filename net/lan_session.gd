extends Node

signal rooms_changed(rooms: Array)
signal status_changed(message: String)
signal remote_connected(peer_id: int)
signal remote_disconnected(peer_id: int)
signal client_connected
signal connection_failed
signal input_packet_received(peer_id: int, packet: PackedByteArray)
signal frame_packet_received(packet: PackedByteArray)

const GAME_PORT := 28742
const DISCOVERY_PORT := 28741
const PROTOCOL_TAG := "SHADOWDUEL/1"
const BEACON_INTERVAL := 1.0
const ROOM_TTL := 4.0

var _udp := PacketPeerUDP.new()
var _rooms: Dictionary = {}
var _hosting := false
var _room_name := "Moonlit Dojo"
var _beacon_clock := 0.0
var _status := "Offline"
var _leave_requested := false
var _active_peer_id := 0

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	_start_discovery_socket()

func _process(delta: float) -> void:
	if _hosting:
		_beacon_clock += delta
		if _beacon_clock >= BEACON_INTERVAL:
			_beacon_clock = 0.0
			_send_beacon()
	_read_beacons()
	_prune_rooms()

func _start_discovery_socket() -> void:
	if _udp.is_bound():
		return
	_udp.set_broadcast_enabled(true)
	var err := _udp.bind(DISCOVERY_PORT, "0.0.0.0", 32768)
	if err != OK:
		_set_status("Discovery unavailable; manual IP still works (%s)." % error_string(err))

func _read_beacons() -> void:
	if not _udp.is_bound():
		return
	while _udp.get_available_packet_count() > 0:
		var packet := _udp.get_packet()
		var message := packet.get_string_from_utf8()
		var parts := message.split("|")
		if parts.size() < 3 or parts[0] != PROTOCOL_TAG:
			continue
		var ip := _udp.get_packet_ip()
		if ip.is_empty() or ip == get_local_ipv4():
			continue
		var game_port := int(parts[2])
		if game_port <= 0 or game_port > 65535:
			continue
		_rooms[ip] = {
			"name": parts[1],
			"ip": ip,
			"port": game_port,
			"seen": Time.get_ticks_msec()
		}
		rooms_changed.emit(_rooms.values())

func _prune_rooms() -> void:
	var now := Time.get_ticks_msec()
	var changed := false
	for ip in _rooms.keys():
		if now - int(_rooms[ip]["seen"]) > int(ROOM_TTL * 1000.0):
			_rooms.erase(ip)
			changed = true
	if changed:
		rooms_changed.emit(_rooms.values())

func _send_beacon() -> void:
	if not _udp.is_bound():
		return
	_udp.set_broadcast_enabled(true)
	_udp.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	var payload := "%s|%s|%d" % [PROTOCOL_TAG, _room_name, GAME_PORT]
	_udp.put_packet(payload.to_utf8_buffer())

func start_host(room_name: String = "Moonlit Dojo") -> int:
	leave_network(false)
	_start_discovery_socket()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(GAME_PORT, 1)
	if err != OK:
		_set_status("Could not host on UDP %d: %s" % [GAME_PORT, error_string(err)])
		return err
	multiplayer.multiplayer_peer = peer
	_hosting = true
	_room_name = room_name.strip_edges().substr(0, 24)
	if _room_name.is_empty():
		_room_name = "Moonlit Dojo"
	_beacon_clock = BEACON_INTERVAL
	_leave_requested = false
	_set_status("Hosting on %s:%d" % [get_local_ipv4(), GAME_PORT])
	return OK

func join_host(ip: String) -> int:
	var clean_ip := ip.strip_edges()
	if clean_ip.is_empty():
		return ERR_INVALID_PARAMETER
	leave_network(false)
	_start_discovery_socket()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(clean_ip, GAME_PORT)
	if err != OK:
		_set_status("Could not connect: %s" % error_string(err))
		return err
	multiplayer.multiplayer_peer = peer
	_hosting = false
	_leave_requested = false
	_set_status("Connecting to %s:%d…" % [clean_ip, GAME_PORT])
	return OK

func leave_network(close_discovery: bool = true) -> void:
	_leave_requested = true
	_hosting = false
	_active_peer_id = 0
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	if close_discovery and _udp.is_bound():
		_udp.close()
	_rooms.clear()
	if close_discovery:
		_set_status("Offline")

func get_rooms() -> Array:
	return _rooms.values()

func get_active_peer_id() -> int:
	return _active_peer_id

func get_game_port() -> int:
	return GAME_PORT

func send_input_packet(packet: PackedByteArray) -> void:
	if multiplayer.multiplayer_peer != null and not _hosting:
		rpc_id(1, "receive_input_packet", packet)

func send_frame_packet(peer_id: int, packet: PackedByteArray) -> void:
	if multiplayer.multiplayer_peer != null and _hosting and peer_id == _active_peer_id:
		rpc_id(peer_id, "receive_frame_packet", packet)

@rpc("any_peer", "call_remote", "reliable")
func receive_input_packet(packet: PackedByteArray) -> void:
	if not multiplayer.is_server() or not _hosting or packet.size() != 6:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 0 or sender != _active_peer_id:
		return
	input_packet_received.emit(sender, packet)

@rpc("authority", "call_remote", "reliable")
func receive_frame_packet(packet: PackedByteArray) -> void:
	if _hosting or packet.size() != 12:
		return
	frame_packet_received.emit(packet)

func get_local_ipv4() -> String:
	var addresses := IP.get_local_addresses()
	for address in addresses:
		if address.begins_with("192.168.") or address.begins_with("10."):
			return address
		if address.begins_with("172."):
			var parts := address.split(".")
			if parts.size() >= 2:
				var second := int(parts[1])
				if second >= 16 and second <= 31:
					return address
	return "127.0.0.1"

func is_hosting() -> bool:
	return _hosting

func status_text() -> String:
	return _status

func _set_status(message: String) -> void:
	_status = message
	status_changed.emit(message)

func _on_peer_connected(peer_id: int) -> void:
	if _hosting:
		_active_peer_id = peer_id
		_set_status("Opponent connected — syncing match…")
		remote_connected.emit(peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	if peer_id == _active_peer_id:
		_active_peer_id = 0
	_set_status("Opponent disconnected.")
	remote_disconnected.emit(peer_id)

func _on_connected_to_server() -> void:
	_set_status("Connected — waiting for host…")
	client_connected.emit()

func _on_connection_failed() -> void:
	_set_status("Connection failed. Check both devices are on the same LAN.")
	connection_failed.emit()

func _on_server_disconnected() -> void:
	_active_peer_id = 0
	_set_status("Host disconnected.")
	remote_disconnected.emit(1)
