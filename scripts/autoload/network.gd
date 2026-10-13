extends Node

## Réseau (Phase 23) — autoload "Network".
## Connexion ENet (héberger / rejoindre via l'IP du VPN), salon, lancement de partie.
## L'hôte (peer 1) fait autorité sur l'état du salon : les autres lui envoient des
## demandes (rejoindre, changer d'équipe), il valide puis diffuse l'état à tous.
##
## En partie (B3) : l'hôte simule tout, les autres PC envoient leurs actions et lisent
## des copies miroirs (cf. docs/ARCHITECTURE.md). B3c : un joueur déconnecté peut
## revenir en partie ("Rejoindre" avec le même pseudo) ; retour au salon en fin de partie.

signal lobby_updated
signal connected_to_lobby          # hébergement réussi, ou connexion acceptée par l'hôte
signal connection_failed(message: String)
## Hôte, en partie : un joueur a perdu la connexion (Match met la partie en pause)
signal player_disconnected(player_id: int)
## Hôte : un peer vient de charger sa scène de partie (Match renvoie l'état si c'est
## un joueur qui revient)
signal scene_peer_ready(peer_id: int)

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4         # 2v2 pour l'instant
const MAX_PER_TEAM: int = 2
const TEAM_COUNT: int = 2
## Détection d'une coupure (ms) : plus rapide que le défaut ENet (jusqu'à 30 s)
const PEER_TIMEOUT_MIN: int = 3000
const PEER_TIMEOUT_MAX: int = 10000

## peer_id → {"name": String, "team": int}. Copie identique chez tous (diffusée par l'hôte).
var lobby: Dictionary = {}
## Pseudo et périphérique du joueur de CE PC (choisis dans l'écran Multijoueur)
var local_name: String = "Joueur"
var local_device: int = MatchConfig.Device.KEYBOARD_MOUSE
## player_id (jeu) → pseudo, rempli au lancement
var player_names: Dictionary = {}
## player_id (jeu) → peer_id (réseau), rempli au lancement. Hors ligne : vide.
var player_peers: Dictionary = {}
## Message à afficher au retour au menu / au salon (ex. "L'hôte a quitté la partie.")
var pending_message: String = ""

# --- Partie en cours (B3c) ---
var in_match: bool = false
## Partie terminée (écran de fin) : plus de pause ni de reconnexion sur déconnexion
var match_finished: bool = false
## Peers dont la scène de partie est chargée (copie diffusée par l'hôte). Les
## synchroniseurs n'envoient rien aux autres (visibility filter) : un joueur qui
## revient ne reçoit les monstres / héros qu'une fois sa scène prête.
var scene_ready_peers: Array[int] = []
## Hôte : joueurs déconnectés qui peuvent encore revenir (player_id → pseudo)
var disconnected_names: Dictionary = {}
## Joueurs partis pour de bon ("Continuer sans lui") : héros retiré
var abandoned_players: Array[int] = []
## Chez un joueur qui revient : {"archetypes": {pid: id}, "setup_done": bool}
var rejoin_info: Dictionary = {}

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

## Joueur contrôlé par ce peer, ou -1.
func player_of_peer(peer_id: int) -> int:
	for pid in player_peers:
		if player_peers[pid] == peer_id:
			return pid
	return -1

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

func is_peer_scene_ready(peer_id: int) -> bool:
	return peer_id in scene_ready_peers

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
## on_change : propriétés envoyées seulement quand elles changent (vérifiées toutes les
## `interval` secondes) — PV, statuts, compteurs : beaucoup moins de trafic.
## Seulement vers les peers dont la scène de partie est prête (is_peer_scene_ready) ;
## toujours actif, même en pause (pour qu'un joueur qui revient soit servi).
func make_synchronizer(props: Array, authority: int = 1, interval: float = 0.033,
		sync_name: String = "Sync", on_change: Array = []) -> MultiplayerSynchronizer:
	var cfg := SceneReplicationConfig.new()
	for p in props + on_change:
		var path := NodePath(p)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE
			if p in on_change else SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = sync_name
	sync.replication_config = cfg
	sync.replication_interval = interval
	sync.delta_interval = interval
	sync.set_multiplayer_authority(authority)
	sync.process_mode = Node.PROCESS_MODE_ALWAYS
	sync.add_visibility_filter(is_peer_scene_ready)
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
	_clear_match_state()

func _clear_match_state() -> void:
	in_match = false
	match_finished = false
	scene_ready_peers.clear()
	disconnected_names.clear()
	abandoned_players.clear()
	rejoin_info = {}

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
	var names: Dictionary = {}
	var next_pid := 0
	for t in TEAM_COUNT:
		var team_pids: Array = []
		for peer_id in team_members(t):
			peer_to_player[peer_id] = next_pid
			names[next_pid] = lobby[peer_id]["name"]
			team_pids.append(next_pid)
			next_pid += 1
		teams.append(team_pids)
	_start_match.rpc({"teams": teams, "peer_to_player": peer_to_player, "names": names})

## Hôte : tout le monde revient au salon (fin de partie ou partie arrêtée).
func return_to_lobby(message: String = "") -> void:
	if is_host():
		_back_to_lobby.rpc(message)

# --- Partie en cours : scène prête, reconnexion (B3c) ---

## Chaque PC, quand sa scène de partie est chargée (Match._ready).
func notify_scene_ready() -> void:
	if is_host():
		add_scene_ready_peer(1)
	elif is_online():
		_scene_ready.rpc_id(1)

@rpc("any_peer", "reliable")
func _scene_ready() -> void:
	if is_host():
		add_scene_ready_peer(multiplayer.get_remote_sender_id())

## Hôte : ouvre la réplication vers ce peer et prévient tout le monde.
func add_scene_ready_peer(peer_id: int) -> void:
	if peer_id not in scene_ready_peers:
		scene_ready_peers.append(peer_id)
	_sync_ready_peers.rpc(scene_ready_peers)
	scene_peer_ready.emit(peer_id)


@rpc("authority", "call_local", "reliable")
func _sync_ready_peers(peers: Array) -> void:
	scene_ready_peers.assign(peers)

## Hôte : un joueur déconnecté revient avec le même pseudo → il reprend sa place.
## Renvoie false si aucun joueur déconnecté ne porte ce pseudo.
func _try_rejoin(peer_id: int, player_name: String) -> bool:
	for pid in disconnected_names:
		if String(disconnected_names[pid]).to_lower() != player_name.to_lower():
			continue
		disconnected_names.erase(pid)
		_set_player_peer.rpc(pid, peer_id)
		var team := 0
		for t in GameManager.config.teams.size():
			if pid in GameManager.config.teams[t]:
				team = t
		lobby[peer_id] = {"name": player_names.get(pid, player_name), "team": team}
		var peer_to_player := {}
		for p in player_peers:
			peer_to_player[player_peers[p]] = p
		# Archétypes déjà choisis, et sélection héros + draft déjà faite ou non
		var archetypes := {}
		for hero in get_tree().get_nodes_in_group("hero"):
			if hero.archetype != null:
				archetypes[hero.player_id] = hero.archetype.id
		var setup_done := not GameManager.player(pid).spell_book.chosen_families.is_empty()
		_start_match.rpc_id(peer_id, {
			"teams": GameManager.config.teams, "peer_to_player": peer_to_player,
			"names": player_names, "abandoned": abandoned_players,
			"rejoin": {"archetypes": archetypes, "setup_done": setup_done},
		})
		_broadcast_lobby()
		return true
	return false

## Tous : le joueur pid est maintenant contrôlé par ce peer (reconnexion) → autorité
## du synchroniseur de son héros mise à jour.
@rpc("authority", "call_local", "reliable")
func _set_player_peer(pid: int, peer_id: int) -> void:
	player_peers[pid] = peer_id
	var hero := get_tree().get_first_node_in_group("hero_%d" % pid)
	if hero and hero.has_node("OwnerSync"):
		hero.get_node("OwnerSync").set_multiplayer_authority(peer_id)

# --- Messages réseau ---

## Client → hôte : "je veux entrer dans le salon" (ou revenir dans la partie en cours).
@rpc("any_peer", "reliable")
func _request_join(player_name: String) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if in_match:
		if match_finished or not _try_rejoin(sender, player_name):
			_rejected.rpc_id(sender, "Une partie est en cours. Seul un joueur déconnecté peut la " \
				+ "rejoindre, avec le même pseudo.")
		return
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
	if not was_in_lobby and lobby.has(my_peer_id()) and not is_host() and not in_match:
		connected_to_lobby.emit()

## Hôte → un client refusé.
@rpc("authority", "reliable")
func _rejected(message: String) -> void:
	leave.call_deferred()  # pas de fermeture du peer au milieu du traitement d'un RPC
	connection_failed.emit(message)

## Hôte → tous (lui compris), ou → un joueur qui revient : lancement de la partie.
## data : "teams", "peer_to_player", "names" (+ "abandoned", "rejoin" à la reconnexion).
@rpc("authority", "call_local", "reliable")
func _start_match(data: Dictionary) -> void:
	var peer_to_player: Dictionary = data["peer_to_player"]
	var my_pid: int = peer_to_player.get(my_peer_id(), 0)
	_clear_match_state()
	in_match = true
	player_names = data["names"].duplicate()
	player_peers.clear()
	for peer_id in peer_to_player:
		player_peers[peer_to_player[peer_id]] = peer_id
	abandoned_players.assign(data.get("abandoned", []))
	rejoin_info = data.get("rejoin", {})
	var cfg := MatchConfig.new()
	cfg.mode = "online"
	cfg.teams = data["teams"].duplicate(true)
	cfg.local_players = [my_pid]
	cfg.local_devices = [local_device]
	SceneManager.start_match(cfg)
	# Joueurs déjà partis pour de bon : retirés de leur équipe (comme chez l'hôte)
	for pid in abandoned_players:
		GameManager.team_of(pid).player_ids.erase(pid)

## Hôte → tous (lui compris) : retour au salon, connexion conservée.
@rpc("authority", "call_local", "reliable")
func _back_to_lobby(message: String) -> void:
	_clear_match_state()
	pending_message = message
	GameManager.reset()
	get_tree().paused = false
	SceneManager.goto("lobby")

# --- Événements de connexion ---

func _on_connected_to_server() -> void:
	_set_peer_timeout(1)
	_request_join.rpc_id(1, local_name)

func _on_connection_failed() -> void:
	leave()
	connection_failed.emit("Connexion impossible. Vérifie l'IP de l'hôte et que le VPN est actif.")

func _on_peer_connected(peer_id: int) -> void:
	if is_host():
		_set_peer_timeout(peer_id)
	# le client se présente lui-même avec _request_join

func _set_peer_timeout(peer_id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null:
		return
	var packet_peer := enet.get_peer(peer_id)
	if packet_peer:
		packet_peer.set_timeout(0, PEER_TIMEOUT_MIN, PEER_TIMEOUT_MAX)

func _on_peer_disconnected(peer_id: int) -> void:
	if not is_host():
		return
	if lobby.has(peer_id):
		lobby.erase(peer_id)
		_broadcast_lobby()
	if peer_id in scene_ready_peers:
		scene_ready_peers.erase(peer_id)
		_sync_ready_peers.rpc(scene_ready_peers)
	if in_match and not match_finished:
		var pid := player_of_peer(peer_id)
		if pid >= 0 and pid not in abandoned_players:
			disconnected_names[pid] = player_names.get(pid, "Joueur %d" % (pid + 1))
			player_disconnected.emit(pid)

func _on_server_disconnected() -> void:
	leave()
	pending_message = "Connexion perdue avec l'hôte (déconnexion ou partie quittée)."
	SceneManager.goto("main_menu")
