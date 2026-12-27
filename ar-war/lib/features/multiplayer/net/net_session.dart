import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:ar_war/features/game/engine/clothes_signature.dart';
import 'package:ar_war/features/game/engine/streak.dart';
import 'package:flutter/foundation.dart';

enum NetPhase { connecting, lobby, playing, ended, closed }

class NetPlayer {
  NetPlayer({required this.id, required this.name, this.team = 0});
  final String id;
  String name;
  int team;
  double hp = 500;
  bool alive = true, online = true;
  int kills = 0, deaths = 0;

  /// Éliminations d'affilée sans mourir, comptées par l'hôte.
  int streak = 0;
  List<double>? signature;

  Map<String, Object?> toJson() => {'i': id, 'n': name, 't': team, 'h': hp.round(), 'a': alive, 'o': online, 'k': kills, 'd': deaths, 'x': streak, 's': signature?.map((e) => (e * 1000).round()).toList()};

  static NetPlayer fromJson(Map<String, dynamic> j) => NetPlayer(id: j['i'] as String, name: j['n'] as String, team: j['t'] as int)
    ..hp = (j['h'] as num).toDouble()
    ..alive = j['a'] as bool
    ..online = j['o'] as bool
    ..kills = j['k'] as int
    ..deaths = j['d'] as int
    ..streak = j['x'] as int? ?? 0
    ..signature = (j['s'] as List?)?.map((e) => (e as num) / 1000).toList();
}

class MatchRules {
  const MatchRules({this.minutes = 5, this.scoreLimit = 10, this.teams = false});
  final int minutes, scoreLimit;
  final bool teams;
  MatchRules copyWith({int? minutes, int? scoreLimit, bool? teams}) => MatchRules(minutes: minutes ?? this.minutes, scoreLimit: scoreLimit ?? this.scoreLimit, teams: teams ?? this.teams);
  Map<String, Object?> toJson() => {'m': minutes, 'l': scoreLimit, 't': teams};
  static MatchRules fromJson(Map<String, dynamic> j) => MatchRules(minutes: j['m'] as int, scoreLimit: j['l'] as int, teams: j['t'] as bool);
}

sealed class NetEvent {}

/// Un adversaire nous a touchés.
class NetHit extends NetEvent {
  NetHit(this.from, this.damage, this.head);
  final NetPlayer from;
  final double damage;
  final bool head;
}

/// Une élimination, visible par tous.
class NetKill extends NetEvent {
  NetKill(this.killer, this.victim, this.head, {this.byStreak = false});
  final NetPlayer? killer;
  final NetPlayer victim;
  final bool head;

  /// Par un drone ou une frappe aérienne, pas par un tir.
  final bool byStreak;
}

/// Un joueur a gagné une récompense de série. [onMe] : elle nous tombe dessus.
class NetStreak extends NetEvent {
  NetStreak(this.from, this.kind, {required this.onMe});
  final NetPlayer from;
  final StreakKind kind;
  final bool onMe;
}

/// Un adversaire nous éblouit, ou se cache derrière de la fumée.
class NetEffect extends NetEvent {
  NetEffect(this.from, this.strength, {required this.smoke});
  final NetPlayer from;
  final double strength;
  final bool smoke;
}

/// Partie en réseau local. Un téléphone héberge, les autres s'y connectent ; l'hôte tient le score et le temps,
/// chaque téléphone tient sa propre santé. Tout passe par le Wi-Fi (ou le partage de connexion), sans internet.
class NetSession extends ChangeNotifier {
  NetSession._(this.isHost, this.myName);

  static const port = 47811, beaconPort = 47810, maxPlayers = 8;
  static const _timeout = Duration(seconds: 9);

  final bool isHost;
  final String myName;
  String myId = 'host';
  NetPhase phase = NetPhase.connecting;
  MatchRules rules = const MatchRules();
  final players = <String, NetPlayer>{};
  double timeLeft = 0;
  String? error;

  final _events = StreamController<NetEvent>.broadcast();
  Stream<NetEvent> get events => _events.stream;

  NetPlayer? get me => players[myId];
  Iterable<NetPlayer> get enemies => players.values.where((p) => p.id != myId && p.online && (!rules.teams || p.team != me?.team));
  List<NetPlayer> get ranking => players.values.toList()..sort((a, b) => b.kills != a.kills ? b.kills - a.kills : a.deaths - b.deaths);
  int teamScore(int t) => players.values.where((p) => p.team == t).fold(0, (s, p) => s + p.kills);

  /// À plus d'un adversaire, chacun doit avoir été scanné pour savoir qui est touché.
  bool get needsScan => enemies.length > 1 && enemies.any((p) => p.signature == null);

  bool get won {
    final m = me;
    if (m == null || players.length < 2) return false;
    if (rules.teams) return teamScore(m.team) > teamScore(1 - m.team);
    final r = ranking;
    return r.first.id == myId && (r.length < 2 || r[1].kills < r.first.kills);
  }

  // ── Connexion ────────────────────────────────────────────────────────────

  ServerSocket? _server;
  Socket? _socket;
  RawDatagramSocket? _udp;
  final _clients = <String, _Peer>{};
  Timer? _timer;
  InternetAddress? _hostAddress;
  int _hostPort = port;
  String? _token;
  DateTime _lastHeard = DateTime.now();
  bool _dirty = false, _closed = false, _reconnecting = false;

  /// Port réellement ouvert par l'hôte (différent de [port] uniquement dans les tests).
  int get boundPort => _server?.port ?? _hostPort;

  static Future<NetSession> host(String name, {int port = NetSession.port, bool beacon = true}) async {
    final s = NetSession._(true, name);
    s._server = await ServerSocket.bind(InternetAddress.anyIPv4, port, shared: false);
    s._server!.listen(s._accept, onError: (Object _) {});
    s.players['host'] = NetPlayer(id: 'host', name: name);
    s.phase = NetPhase.lobby;
    if (beacon) await s._startBeacon();
    s._timer = Timer.periodic(const Duration(milliseconds: 200), (_) => s._hostTick(.2));
    return s;
  }

  static Future<NetSession> join(InternetAddress address, String name, {int port = NetSession.port}) async {
    final s = NetSession._(false, name)
      .._hostAddress = address
      .._hostPort = port;
    await s._connect();
    s._timer = Timer.periodic(const Duration(seconds: 1), (_) => s._clientTick());
    return s;
  }

  Future<void> _connect() async {
    final sock = await Socket.connect(_hostAddress!, _hostPort, timeout: const Duration(seconds: 5));
    sock.setOption(SocketOption.tcpNoDelay, true);
    _socket = sock;
    _lastHeard = DateTime.now();
    _listen(sock, _onHostMessage, () {
      if (identical(_socket, sock)) _lost();
    });
    _send(sock, {'c': 'hello', 'n': myName, 'k': _token});
  }

  void _listen(Socket s, void Function(Map<String, dynamic>) on, void Function() done) {
    unawaited(s.done.then<void>((_) {}, onError: (Object _) {}));
    s.cast<List<int>>().transform(const Utf8Decoder(allowMalformed: true)).transform(const LineSplitter()).listen((line) {
      if (line.isEmpty || line.length > 65536) return;
      try {
        on(jsonDecode(line) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('Réseau : message ignoré ($e)');
      }
    }, onError: (Object _) => done(), onDone: done, cancelOnError: true);
  }

  void _send(Socket? s, Map<String, Object?> m) {
    try {
      s?.write('${jsonEncode(m)}\n');
    } catch (_) {}
  }

  // ── Côté hôte ────────────────────────────────────────────────────────────

  void _accept(Socket sock) {
    try {
      sock.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}
    final peer = _Peer(sock);
    _listen(sock, (m) => _onClientMessage(peer, m), () => _drop(peer));
  }

  void _drop(_Peer peer) {
    final id = peer.id;
    if (id == null || !identical(_clients[id], peer)) return;
    _clients.remove(id);
    // En pleine partie on garde la place : le joueur peut revenir avec son score.
    if (phase == NetPhase.playing) {
      players[id]?.online = false;
    } else {
      players.remove(id);
    }
    _changed();
  }

  void _onClientMessage(_Peer peer, Map<String, dynamic> m) {
    peer.heard = DateTime.now();
    if (m['c'] == 'hello') {
      final token = m['k'] as String?;
      final back = token != null && players.containsKey(token);
      if (!back && (players.length >= maxPlayers || phase == NetPhase.playing)) {
        _send(peer.socket, {'c': 'refused', 'w': phase == NetPhase.playing ? 'La partie a déjà commencé' : 'La partie est complète'});
        return;
      }
      final id = back ? token : _newId();
      peer.id = id;
      _clients[id]?.socket.destroy();
      _clients[id] = peer;
      if (back) {
        players[id]!.online = true;
      } else {
        final name = _cleanName(m['n']);
        players[id] = NetPlayer(id: id, name: name, team: players.length.isOdd ? 1 : 0);
      }
      _send(peer.socket, {'c': 'welcome', 'i': id});
      _changed();
      _flush();
      return;
    }
    final id = peer.id;
    if (id == null || !players.containsKey(id)) return;
    _apply(id, m);
  }

  static String _cleanName(Object? n) {
    final s = '$n'.replaceAll(RegExp(r'[\x00-\x1F]'), '').trim();
    return s.isEmpty ? 'Joueur' : s.substring(0, math.min(14, s.length));
  }

  String _newId() {
    final r = math.Random.secure();
    return List.generate(12, (_) => r.nextInt(16).toRadixString(16)).join();
  }

  /// Règles du jeu, appliquées au même endroit pour l'hôte et les invités.
  void _apply(String from, Map<String, dynamic> m) {
    final p = players[from]!;
    switch (m['c']) {
      case 'bye':
        // Départ volontaire : la place est libérée, même en pleine partie.
        _clients.remove(from)?.socket.destroy();
        players.remove(from);
        _changed();
      case 'ping':
        _send(_clients[from]?.socket, {'c': 'pong'});
      case 'hp':
        p.hp = (m['h'] as num).toDouble();
        p.alive = m['a'] as bool;
        _dirty = true;
      case 'team':
        p.team = (m['t'] as int).clamp(0, 1);
        _changed();
      case 'scan':
        players[m['o']]?.signature = (m['s'] as List).map((e) => (e as num) / 1000).toList();
        _changed();
      case 'hit':
        final to = players[m['o']];
        if (phase != NetPhase.playing || to == null || !to.alive || to.id == from || rules.teams && to.team == p.team) return;
        final msg = {'c': 'hit', 'f': from, 'd': (m['d'] as num).clamp(0, 500), 'z': m['z'] == true};
        if (to.id == myId) {
          _onHostMessage(msg);
        } else {
          _send(_clients[to.id]?.socket, msg);
        }
      case 'fx':
        if (phase != NetPhase.playing) return;
        final msg = {'c': 'fx', 'f': from, 'k': m['k'] == 'smoke' ? 'smoke' : 'flash', 's': (m['s'] as num? ?? 1).clamp(0, 1)};
        for (final to in _against(p).where((e) => m['o'] == null || e.id == m['o'])) {
          _tell(to.id, msg);
        }
      case 'dead':
        if (phase != NetPhase.playing) return;
        final byStreak = m['x'] == true;
        p
          ..alive = false
          ..hp = 0
          ..streak = 0
          ..deaths += 1;
        final killer = players[m['b']], scored = killer != null && killer.id != from;
        if (scored) killer.kills++;
        // Les éliminations d'un drone ou d'une frappe comptent au score, mais ne nourrissent pas la série.
        final reward = scored && !byStreak ? StreakKind.at(++killer.streak) : null;
        _broadcast({'c': 'kill', 'b': killer?.id, 'v': from, 'z': m['z'] == true, 'x': byStreak});
        _changed();
        _flush();
        final best = rules.teams ? math.max(teamScore(0), teamScore(1)) : players.values.map((e) => e.kills).reduce(math.max);
        if (rules.scoreLimit > 0 && best >= rules.scoreLimit) return _end();
        if (reward != null) _reward(killer!, reward);
    }
  }

  Iterable<NetPlayer> _against(NetPlayer p) => players.values.where((e) => e.id != p.id && e.online && (!rules.teams || e.team != p.team));

  void _tell(String id, Map<String, Object?> m) => id == myId ? _onHostMessage(m.cast<String, dynamic>()) : _send(_clients[id]?.socket, m);

  /// Le drone vise le meilleur adversaire ; le brouillage et la frappe les touchent tous.
  void _reward(NetPlayer to, StreakKind kind) {
    final foes = _against(to).toList()..sort((a, b) => b.kills - a.kills);
    if (foes.isEmpty) return;
    _broadcast({'c': 'streak', 'f': to.id, 'k': kind.name, 'o': [for (final f in kind == StreakKind.drone ? foes.take(1) : foes) f.id]});
  }

  void _broadcast(Map<String, Object?> m) {
    for (final c in _clients.values) {
      _send(c.socket, m);
    }
    _onHostMessage(m);
  }

  void _changed() {
    _dirty = true;
    notifyListeners();
  }

  void _flush() {
    _dirty = false;
    final m = {'c': 'state', 'p': [for (final p in players.values) p.toJson()], 'r': rules.toJson(), 'f': phase.name, 't': timeLeft};
    for (final c in _clients.values) {
      _send(c.socket, m);
    }
  }

  int _ticks = 0;
  void _hostTick(double dt) {
    final now = DateTime.now();
    for (final c in _clients.values.toList()) {
      if (now.difference(c.heard) > _timeout) {
        c.socket.destroy();
        _drop(c);
      }
    }
    if (phase == NetPhase.playing) {
      timeLeft = math.max(0, timeLeft - dt);
      if (timeLeft <= 0) return _end();
    }
    if (_dirty || ++_ticks % 5 == 0) {
      _flush();
      notifyListeners();
    }
  }

  void setRules(MatchRules r) {
    if (!isHost) return;
    rules = r;
    _changed();
  }

  void startMatch() {
    if (!isHost || players.length < 2) return;
    for (final p in players.values) {
      p
        ..kills = 0
        ..deaths = 0
        ..streak = 0
        ..hp = 500
        ..alive = true;
    }
    timeLeft = rules.minutes * 60;
    phase = NetPhase.playing;
    _changed();
    _flush();
  }

  void _end() {
    phase = NetPhase.ended;
    _changed();
    _flush();
  }

  void backToLobby() {
    if (!isHost) return;
    players.removeWhere((_, p) => !p.online);
    phase = NetPhase.lobby;
    _changed();
    _flush();
  }

  // ── Côté invité ──────────────────────────────────────────────────────────

  void _onHostMessage(Map<String, dynamic> m) {
    _lastHeard = DateTime.now();
    switch (m['c']) {
      case 'welcome':
        myId = _token = m['i'] as String;
        if (phase == NetPhase.connecting) phase = NetPhase.lobby;
        notifyListeners();
      case 'refused':
        error = m['w'] as String;
        unawaited(close());
      case 'bye':
        error = 'L\'hôte a quitté la partie';
        unawaited(close());
      case 'state':
        final list = [for (final p in m['p'] as List) NetPlayer.fromJson(p as Map<String, dynamic>)];
        players
          ..clear()
          ..addEntries(list.map((p) => MapEntry(p.id, p)));
        rules = MatchRules.fromJson(m['r'] as Map<String, dynamic>);
        phase = NetPhase.values.byName(m['f'] as String);
        timeLeft = (m['t'] as num).toDouble();
        notifyListeners();
      case 'hit':
        final from = players[m['f']];
        if (from != null) _events.add(NetHit(from, (m['d'] as num).toDouble(), m['z'] == true));
      case 'kill':
        final v = players[m['v']];
        if (v != null) _events.add(NetKill(players[m['b']], v, m['z'] == true, byStreak: m['x'] == true));
      case 'streak':
        final from = players[m['f']], kind = StreakKind.values.asNameMap()[m['k']];
        if (from != null && kind != null) _events.add(NetStreak(from, kind, onMe: (m['o'] as List).contains(myId)));
      case 'fx':
        final from = players[m['f']];
        if (from != null) _events.add(NetEffect(from, (m['s'] as num).toDouble(), smoke: m['k'] == 'smoke'));
    }
  }

  void _clientTick() {
    if (_closed) return;
    _send(_socket, {'c': 'ping'});
    if (phase == NetPhase.playing) timeLeft = math.max(0, timeLeft - 1);
    if (DateTime.now().difference(_lastHeard) > _timeout) _lost();
  }

  void _lost() {
    if (_closed || _reconnecting) return;
    _socket?.destroy();
    unawaited(_reconnect());
  }

  Future<void> _reconnect() async {
    _reconnecting = true;
    for (var i = 0; i < 5 && !_closed; i++) {
      try {
        await _connect();
        _reconnecting = false;
        return;
      } catch (_) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    _reconnecting = false;
    if (_closed) return;
    error = 'Connexion à l\'hôte perdue';
    await close();
  }

  // ── Actions du joueur (hôte ou invité) ───────────────────────────────────

  void _act(Map<String, Object?> m) {
    if (_closed) return;
    if (isHost) {
      _apply(myId, m.cast<String, dynamic>());
    } else {
      _send(_socket, m);
    }
  }

  void setTeam(int t) => _act({'c': 'team', 't': t});
  void scanned(String id, List<double> signature) => _act({'c': 'scan', 'o': id, 's': signature.map((e) => (e * 1000).round()).toList()});
  void reportHealth(double hp, {required bool alive}) => _act({'c': 'hp', 'h': hp.round(), 'a': alive});
  void sendHit(String target, double damage, {required bool head}) => _act({'c': 'hit', 'o': target, 'd': damage, 'z': head});
  void reportDeath(String? killer, {required bool head, bool byStreak = false}) => _act({'c': 'dead', 'b': killer, 'z': head, 'x': byStreak});

  /// Éblouit [target], ou dit à tous les adversaires qu'on se cache derrière de la fumée.
  void sendFlash(String target, double strength) => _act({'c': 'fx', 'k': 'flash', 'o': target, 's': strength});
  void sendSmoke() => _act({'c': 'fx', 'k': 'smoke'});

  /// Qui vient d'être touché ? Évident en 1 contre 1, sinon par la couleur des vêtements.
  NetPlayer? resolveTarget(List<double>? seen) {
    final all = enemies.toList();
    if (all.length == 1) return all.first.alive ? all.first : null;
    if (seen == null) return null;
    // On compare à TOUS les joueurs : tirer sur un coéquipier ne doit pas blesser l'ennemi qui lui ressemble le plus.
    final id = ClothesSignature.bestMatch(seen, {
      for (final p in players.values)
        if (p.id != myId && p.online && p.signature != null) p.id: p.signature!,
    });
    final p = players[id];
    return p != null && p.alive && all.contains(p) ? p : null;
  }

  // ── Annonce sur le réseau ────────────────────────────────────────────────

  Future<void> _startBeacon() async {
    try {
      final u = _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      u.broadcastEnabled = true;
      Future<void> shout() async {
        if (_closed) return;
        final data = utf8.encode(jsonEncode({'g': 'arwar', 'n': myName, 'p': boundPort, 'c': players.length, 'o': phase == NetPhase.lobby}));
        final targets = {'255.255.255.255', for (final ip in await localAddresses()) '${ip.substring(0, ip.lastIndexOf('.'))}.255'};
        for (final t in targets) {
          try {
            u.send(data, InternetAddress(t), beaconPort);
          } catch (_) {}
        }
      }

      unawaited(shout());
      _beacon = Timer.periodic(const Duration(seconds: 1), (_) => shout());
    } catch (e) {
      debugPrint('Annonce réseau impossible : $e'); // le code de partie reste utilisable
    }
  }

  Timer? _beacon;

  @visibleForTesting
  void debugCut() => _lost();

  /// Adresses locales, la plus probable d'abord (Wi-Fi, puis partage de connexion).
  static Future<List<String>> localAddresses() async {
    try {
      final list = await NetworkInterface.list(type: InternetAddressType.IPv4);
      int rank(NetworkInterface n) {
        final s = n.name.toLowerCase();
        if (s.contains('wlan') || s.contains('wi-fi') || s.contains('ap') || s.contains('swlan')) return 0;
        if (s.contains('rmnet') || s.contains('ccmni') || s.contains('tun') || s.contains('vethernet')) return 2;
        return 1;
      }

      list.sort((a, b) => rank(a) - rank(b));
      return [for (final n in list) if (rank(n) < 2) for (final a in n.addresses) if (!a.isLoopback) a.address];
    } catch (_) {
      return const [];
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    phase = NetPhase.closed;
    notifyListeners();
    _timer?.cancel();
    _beacon?.cancel();
    _udp?.close();
    // On prévient les autres avant de couper : ils n'attendent pas une reconnexion inutile.
    for (final c in _clients.values.toList()) {
      _send(c.socket, {'c': 'bye'});
      try {
        await c.socket.flush().timeout(const Duration(milliseconds: 300));
      } catch (_) {}
      c.socket.destroy();
    }
    if (!isHost) {
      _send(_socket, {'c': 'bye'});
      try {
        await _socket?.flush().timeout(const Duration(milliseconds: 300));
      } catch (_) {}
    }
    _socket?.destroy();
    await _server?.close();
    await _events.close();
  }
}

class _Peer {
  _Peer(this.socket);
  final Socket socket;
  String? id;
  DateTime heard = DateTime.now();
}

class FoundRoom {
  FoundRoom(this.address, this.port, this.name, this.players, this.open, this.seen);
  final InternetAddress address;
  final int port, players;
  final String name;
  final bool open;
  final DateTime seen;
}

/// Écoute les parties annoncées sur le même réseau.
class RoomFinder {
  RawDatagramSocket? _udp;
  Timer? _clean;
  final rooms = ValueNotifier<List<FoundRoom>>(const []);

  Future<void> start() async {
    try {
      final u = _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, NetSession.beaconPort, reuseAddress: true);
      u.listen((e) {
        if (e != RawSocketEvent.read) return;
        final d = u.receive();
        if (d == null) return;
        try {
          final m = jsonDecode(utf8.decode(d.data)) as Map<String, dynamic>;
          if (m['g'] != 'arwar') return;
          final r = FoundRoom(d.address, m['p'] as int, m['n'] as String, m['c'] as int, m['o'] as bool, DateTime.now());
          rooms.value = [...rooms.value.where((x) => x.address != r.address), r]..sort((a, b) => a.name.compareTo(b.name));
        } catch (_) {}
      });
      _clean = Timer.periodic(const Duration(seconds: 2), (_) {
        final alive = rooms.value.where((r) => DateTime.now().difference(r.seen).inSeconds < 4).toList();
        if (alive.length != rooms.value.length) rooms.value = alive;
      });
    } catch (e) {
      debugPrint('Recherche de parties impossible : $e');
    }
  }

  void stop() {
    _clean?.cancel();
    _udp?.close();
    rooms.dispose();
  }
}
