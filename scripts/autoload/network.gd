extends Node

## Réseau (Phase 23, étape B2) — autoload "Network".
## Connexion ENet (héberger / rejoindre via l'IP du VPN), salon, lancement de partie.
## L'hôte (peer 1) fait autorité sur l'état du salon : les autres lui envoient des
## demandes (rejoindre, changer d'équipe), il valide puis diffuse l'état à tous.
##
## B2 : la partie démarre chez tout le monde avec les mêmes équipes, mais chaque PC
## simule encore SA partie (synchronisation = étape B3).

signal lobby_updated
signal connected_to_lobby          # hébergement réussi, ou connexion acceptée par l'hôte
signal connection_failed(message: String)

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4         # 2v2 pour l'instant
const MAX_PER_TEAM: int = 2
const TEAM_COUNT: int = 2

## peer_id → {"name": String, "team": int}. Copie identique chez tous (diffusée par l'hôte).
var lobby: Dictionary = {}
## Pseudo et périphérique du joueur de CE PC (choisis dans l'écran Multijoueur)
var local_name: String = "Joueur"
var local_device: int = MatchConfig.Device.KEYBOARD_MOUSE
## player_id (jeu) → pseudo, rempli au lancement
var player_names: Dictionary = {}
## player_id (jeu) → peer_id (réseau), rempli au lancement. Hors ligne : vide.
var player_peers: Dictionary = {}
## Message à afficher au retour au menu (ex. "L'hôte a quitté la partie.")
var pending_message: String = ""

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

# --- État ---

func is_online() -> bool:
	return multiplayer.multiplayer_peer != null \
		and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)

func is_host() -> bool:
	return is_online() and multiplayer.is_server()

func my_peer_id() -> int:
	return multiplayer.get_unique_id()

## Peer réseau qui contrôle ce joueur (autorité sur son héros). Hors ligne : 1.
func peer_of_player(player_id: int) -> int:
	return player_peers.get(player_id, 1)

## Vrai sur le PC qui simule le monde : l'hôte en ligne, et toujours hors ligne
## (Godot considère le jeu hors ligne comme "serveur"). Toute la logique de jeu
## (monstres, dégâts, vagues, économie…) ne tourne que là (Phase 23, B3).
func is_simulation_authority() -> bool:
	return multiplayer.is_server()

## Dans un RPC "any_peer" reçu par l'hôte : vrai si l'expéditeur contrôle ce joueur
## (un PC ne peut agir que pour son propre héros).
func sender_controls(player_id: int) -> bool:
	return multiplayer.get_remote_sender_id() == peer_of_player(player_id)

## Vrai chez l'hôte en ligne : il doit diffuser l'état / les événements aux autres.
func should_broadcast() -> bool:
	return is_online() and is_simulation_authority()

func team_members(team: int) -> Array[int]:
	var ids: Array[int] = []
	for peer_id in lobby:
		if lobby[peer_id]["team"] == team:
			ids.append(peer_id)
	ids.sort()
	return ids

## Crée un MultiplayerSynchronizer à ajouter comme ENFANT du nœud à répliquer.
## props : chemins relatifs à ce nœud (".:position", "Visual:rotation"…), répliqués
## en continu par `authority` (peer) vers les autres, toutes les `interval` secondes.
func make_synchronizer(props: Array, authority: int = 1, interval: float = 0.033,
		sync_name: String = "Sync") -> MultiplayerSynchronizer:
	var cfg := SceneReplicationConfig.new()
	for p in props:
		var path := NodePath(p)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = sync_name
	sync.replication_config = cfg
	sync.replication_interval = interval
	sync.set_multiplayer_authority(authority)
	return sync

## L'hôte peut lancer quand chaque équipe a au moins un joueur (1v1 en ligne possible).
func can_launch() -> bool:
	if not is_host():
		return false
	for t in TEAM_COUNT:
		if team_members(t).is_empty():
			return false
	return true

# --- Héberger / rejoindre / quitter ---

## Renvoie un message d'erreur, ou "" si OK.
func host(player_name: String) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(DEFAULT_PORT, MAX_PLAYERS - 1)
	if err != OK:
		return "Impossible d'héberger sur le port %d (déjà utilisé ?)." % DEFAULT_PORT
	multiplayer.multiplayer_peer = peer
	local_name = player_name
	lobby = {1: {"name": player_name, "team": 0}}
	lobby_updated.emit()
	connected_to_lobby.emit()
	return ""

## Renvoie un message d'erreur immédiat, ou "" si la tentative de connexion est lancée
## (le résultat arrive par connected_to_lobby / connection_failed).
func join(ip: String, player_name: String) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), DEFAULT_PORT)
	if err != OK:
		return "Adresse invalide : %s" % ip
	multiplayer.multiplayer_peer = peer
	local_name = player_name
	return ""

func leave() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	lobby.clear()
	player_names.clear()
	player_peers.clear()

## Choisir son équipe (validé par l'hôte).
func request_team(team: int) -> void:
	if is_host():
		_apply_team(1, team)
	elif is_online():
		_request_team.rpc_id(1, team)

## Hôte : lance la partie chez tout le monde.
func launch() -> void:
	if not can_launch():
		return
	# Numéros de joueur : équipe 0 puis équipe 1, par ordre d'arrivée (peer_id)
	var teams: Array = []
	var peer_to_player: Dictionary = {}
	var next_pid := 0
	for t in TEAM_COUNT:
		var team_pids: Array = []
		for peer_id in team_members(t):
			peer_to_player[peer_id] = next_pid
			team_pids.append(next_pid)
			next_pid += 1
		teams.append(team_pids)
	_start_match.rpc({"teams": teams, "peer_to_player": peer_to_player, "lobby": lobby})

# --- Messages réseau ---

## Client → hôte : "je veux entrer dans le salon".
@rpc("any_peer", "reliable")
func _request_join(player_name: String) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if lobby.size() >= MAX_PLAYERS:
		_rejected.rpc_id(sender, "Le salon est plein (%d joueurs)." % MAX_PLAYERS)
		return
	# Placé dans l'équipe la moins remplie
	var team := 0 if team_members(0).size() <= team_members(1).size() else 1
	lobby[sender] = {"name": player_name.substr(0, 20), "team": team}
	_broadcast_lobby()

## Client → hôte : "je veux changer d'équipe".
@rpc("any_peer", "reliable")
func _request_team(team: int) -> void:
	if is_host():
		_apply_team(multiplayer.get_remote_sender_id(), team)

func _apply_team(peer_id: int, team: int) -> void:
	if not lobby.has(peer_id) or team < 0 or team >= TEAM_COUNT:
		return
	if lobby[peer_id]["team"] == team or team_members(team).size() >= MAX_PER_TEAM:
		return
	lobby[peer_id]["team"] = team
	_broadcast_lobby()

func _broadcast_lobby() -> void:
	_sync_lobby.rpc(lobby)

## Hôte → tous (lui compris) : état du salon.
@rpc("authority", "call_local", "reliable")
func _sync_lobby(data: Dictionary) -> void:
	var was_in_lobby := lobby.has(my_peer_id())
	lobby = data
	lobby_updated.emit()
	if not was_in_lobby and lobby.has(my_peer_id()) and not is_host():
		connected_to_lobby.emit()

## Hôte → un client refusé.
@rpc("authority", "reliable")
func _rejected(message: String) -> void:
	leave.call_deferred()  # pas de fermeture du peer au milieu du traitement d'un RPC
	connection_failed.emit(message)

## Hôte → tous (lui compris) : lancement de la partie.
@rpc("authority", "call_local", "reliable")
func _start_match(data: Dictionary) -> void:
	var peer_to_player: Dictionary = data["peer_to_player"]
	var my_pid: int = peer_to_player.get(my_peer_id(), 0)
	player_names.clear()
	player_peers.clear()
	var lobby_at_launch: Dictionary = data["lobby"]
	for peer_id in peer_to_player:
		player_names[peer_to_player[peer_id]] = lobby_at_launch[peer_id]["name"]
		player_peers[peer_to_player[peer_id]] = peer_id
	var cfg := MatchConfig.new()
	cfg.mode = "online"
	cfg.teams = data["teams"]
	cfg.local_players = [my_pid]
	cfg.local_devices = [local_device]
	SceneManager.start_match(cfg)

# --- Événements de connexion ---

func _on_connected_to_server() -> void:
	_request_join.rpc_id(1, local_name)

func _on_connection_failed() -> void:
	leave()
	connection_failed.emit("Connexion impossible. Vérifie l'IP de l'hôte et que le VPN est actif.")

func _on_peer_connected(_peer_id: int) -> void:
	pass  # le client se présente lui-même avec _request_join

func _on_peer_disconnected(peer_id: int) -> void:
	if is_host() and lobby.has(peer_id):
		lobby.erase(peer_id)
		_broadcast_lobby()

func _on_server_disconnected() -> void:
	leave()
	pending_message = "L'hôte a quitté la partie."
	SceneManager.goto("main_menu")
