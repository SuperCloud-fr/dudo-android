import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'salon_models.dart';
import 'salon_system_strings.dart';

/// Identité de l'app sur le réseau. Le WAF de la zone peut exiger ce préfixe
/// (`Dudo/`) sur `/api/v1/*` pour écarter les scanners et les navigateurs ;
/// le suffixe entre parenthèses n'est qu'informatif (logs, débogage).
const String dudoUserAgent = 'Dudo/1 (Android)';

/// Dedicated client for WebSocket dials. `WebSocket.connect` *adds* the
/// `User-Agent` header when one is passed in `headers`, which appends to
/// dart:io's default (`Dart/x.y (dart:io), Dudo/...`) and breaks a prefix
/// match at the edge. A custom client owns the header instead.
final HttpClient _socketClient = HttpClient()..userAgent = dudoUserAgent;

/// Raised when the edge refuses a salon creation (429 + retry-after).
class SalonRequestThrottled implements Exception {
  SalonRequestThrottled(this.retryAfter);

  final int retryAfter;

  @override
  String toString() => ' SalonRequestThrottled($retryAfter)';
}

/// Client mirror of the Worker's chat bucket: a burst of 3 then one
/// message per second. Chat and reactions share the same bucket there,
/// and 3 refusals evict the socket (1008), so the app must pace itself
/// and say so.
mixin _ChatBucket {
  static const _capacity = 3;
  static const _refillPerSecond = 1.0;

  double _tokens = _capacity.toDouble();
  DateTime _lastTick = DateTime.now();
  int _remainingWait = 1;

  bool _spendChat() {
    final now = DateTime.now();
    final elapsed = now.difference(_lastTick).inMilliseconds / 1000.0;
    final tokens = _tokens + elapsed * _refillPerSecond;
    _lastTick = now;
    if (tokens >= 1) {
      // Spend the token AFTER capping the free refill at capacity.
      _tokens = (tokens > _capacity ? _capacity.toDouble() : tokens) - 1;
      return true;
    }
    _tokens = tokens;
    final wait = (1 - tokens).ceil();
    _remainingWait = wait < 1 ? 1 : wait;
    return false;
  }

  int get _chatWait => _remainingWait;
}

/// A `game` or `snapshot` payload relayed by the Worker from the host
/// (host-authoritative play). Every client replays it locally.
@immutable
class RelayedTableMessage {
  const RelayedTableMessage({
    required this.kind,
    required this.fromSeat,
    required this.payload,
  });

  final String kind;
  final int fromSeat;
  final Object? payload;
}

/// The Worker renames a mid-game dropper to `Name (à l'eau)` and keeps the
/// seat reclaimable; the app reads this marker to know the engine's owner
/// is gone. Kept byte-identical to the Worker's string (U+00E0, U+2019).
const String _awayMarker = ' (\u00e0 l\u2019eau)';

/// Live multiplayer session against the Cloudflare Worker (dudo-worker repo).
///
/// The Worker lobby is authoritative: code generation, seats and crew are
/// broadcast by the Durable Object. The game itself stays host-authoritative:
/// the host's phone runs the engine and broadcasts payloads that are
/// re-emitted on [tableEvents] for the game screen wiring.
///
/// Candidate hosts ([baseUrls]) are tried in order; the first one whose
/// handshake completes wins and is remembered in [activeBaseUrl], so the
/// app keeps working while a candidate is offline. Since 2026-11 the
/// Worker serves the site and the API on dudo.supercloud.fr and the old
/// api.* host no longer resolves.
class NetworkSalonSession extends SalonSession
    with _ChatBucket, WidgetsBindingObserver
    implements SalonBackend {
  NetworkSalonSession({
    List<String>? baseUrls,
    this.createSalonCode,
    this.salonProbe,
    this.channelFactory,
    this.handshakeTimeout = const Duration(seconds: 8),
    this.reconnectDelay = const Duration(milliseconds: 1200),
    this.livenessStroke = const Duration(seconds: 75),
    this.livenessTick = const Duration(seconds: 5),
    this.outboundPingInterval = const Duration(seconds: 15),
  }) : baseUrls = List<String>.unmodifiable(baseUrls ?? defaultBaseUrls) {
    // Phone sleep cuts the WS; observe the lifecycle so a locked screen
    // suspends the recovery machinery and an unlock reconnects ONCE with
    // a plain sentence instead of a failure loop.
    WidgetsBinding.instance.addObserver(this);
    // The server pings every 20s; we answer pong (outbound keepalive) and
    // watch inbound silence: a dead flow gets closed and recovered instead
    // of letting bids travel into the void.
    _watchdog = Timer.periodic(livenessTick, (_) {
      _checkLiveness();
    });
    // Outbound pings: the server answers (auto-pong, hibernation-safe).
    // Answered pongs are just frames to _lastServerFrame, so the watchdog
    // reads them as proof of life — the client proves the flow each beat.
    _outboundPing = Timer.periodic(outboundPingInterval, (_) {
      if (_disposed || _appSuspended || _channel == null) return;
      _sendJson(const <String, dynamic>{'type': 'ping'});
    });
  }

  static const List<String> defaultBaseUrls = ['https://dudo.supercloud.fr'];

  final List<String> baseUrls;

  /// The server whose handshake worked; null until the first connection.
  String? activeBaseUrl;

  /// Injectable "open a salon" (POST {base}/salons) for tests.
  final Future<String?> Function(String base, String hostName)? createSalonCode;

  /// Injectable "does this code exist?" probe for tests. Production walks
  /// the Worker's public `/salons/{code}/state` route; null = no answer.
  final Future<bool?> Function(String base, String code)? salonProbe;

  /// Injectable WebSocket factory for tests.
  final WebSocketChannel Function(Uri uri)? channelFactory;

  /// How long each handshake attempt waits before trying the next host.
  final Duration handshakeTimeout;

  /// Pause before trying to re-establish a dropped socket.
  final Duration reconnectDelay;

  /// Worker-side seat of this device, set when the salon state lands.
  int you = -1;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _frames;
  Completer<SalonJoinResult>? _joinCompleter;
  Completer<void>? _startCompleter;
  bool _closedByServer = false;

  /// Host-side intent "this round is over" that must survive a dead socket:
  /// replayed until the Worker echoes `started=false` (see sendGameOver).
  bool _gameOverPending = false;

  int _messageSequence = 0;
  final Set<String> _seenMessageIds = <String>{};
  final Queue<String> _messageIdOrder = Queue<String>();

  @override
  void resetThread() {
    _seenMessageIds.clear();
    _messageIdOrder.clear();
    super.resetThread();
  }

  /// True from the moment Android freezes the app (screen locked) to its
  /// resume, so socket losses during the doze stay silent here and the
  /// resume tells the story once, in one sentence.
  bool _appSuspended = false;

  /// Last frame the server sent us, any kind included. The watchdog reads
  /// it: a silent socket (no pong, no chat, no table) for a minute means
  /// the flow died without a close frame - close it and recover properly.
  DateTime _lastServerFrame = DateTime.now();

  /// Silence threshold and cadence of the watchdog; overridable so tests
  /// do not need 75 real seconds to prove a dead flow gets recovered.
  final Duration livenessStroke;
  final Duration livenessTick;

  /// Outbound keepalive cadence. The server also pings, but with the
  /// hibernation-safe auto-pong the INBOUND proof of life is our own
  /// outbound ping answered; this keeps both sides honest.
  final Duration outboundPingInterval;

  /// Periodic liveness check; also the client half of the keepalive: our
  /// pongs back to the server's pings keep the flow alive through NATs.
  Timer? _watchdog;

  /// Outbound keepalive pings (server answers with the auto-pong pair).
  Timer? _outboundPing;

  /// Grows between failed recovery attempts so an unreachable salon stops
  /// hammering the network; reset on each success.
  int _recoveryFailures = 0;

  /// The last game epoch seen in a salon frame (Worker-stamped). A change
  /// between frames kills [lastSnapshot] and [hostTakeover] — a new game
  /// began, the previous one's picture is history.
  int _seenSalonEpoch = -1;

  /// Last "once" stamp per failure kind, for the keyed thread dedupe.
  final Map<String, DateTime> _onceStamps = <String, DateTime>{};

  /// One retry at a time: both the close event and the failed handshake
  /// can race to schedule the next one, the flag keeps exactly one.
  bool _recoveryScheduled = false;
  bool _disposed = false;
  bool _recovering = false;
  Timer? _recoveryTimer;

  /// True while a create/join handshake owns the line. A recovery timer
  /// firing mid-handshake must NOT steal the line: `_attemptHandshake`
  /// opens with a close of whatever socket is live, so an ungated
  /// recovery would kill a healthy in-flight dial.
  bool _dialing = false;

  /// Monotonic dial token: a handshake superseded by a newer dial (a
  /// create/join started while a recovery dial was still in flight) must
  /// unwind WITHOUT closing the newer dial's socket or clearing its
  /// fields — closing shared state blind was the second salon killer.
  int _dialToken = 0;

  final StreamController<RelayedTableMessage> _tableEvents =
      StreamController<RelayedTableMessage>.broadcast();

  /// Host-relayed game payloads, keyed by kind (`game` or `snapshot`).
  Stream<RelayedTableMessage> get tableEvents => _tableEvents.stream;

  bool get connected => _channel != null;

  /// Sends a host-authoritative payload (bid, dudo, calza, nextRound,
  /// rematch). Used by the guests; [HostGameRelay] broadcasts big snapshots
  /// with [sendSnapshot].
  void sendGame(Map<String, dynamic> payload) {
    _sendJson(<String, dynamic>{'type': 'game', 'payload': payload});
  }

  /// Sends a full table snapshot (host side only).
  void sendSnapshot(Map<String, dynamic> payload) {
    _sendJson(<String, dynamic>{'type': 'snapshot', 'payload': payload});
  }

  /// Host only: announces the game is over so the Worker reopens the salon
  /// (lobby) — otherwise its `started` flag stays true forever and any new
  /// phone gets refused with "La partie a d\u00e9j\u00e0 commenc\u00e9e".
  ///
  /// The socket may be dead when this fires (quit while the phone was
  /// dozing): the frame would vanish into the void. The intent is kept and
  /// replayed on every fresh salon state until the Worker answers with a
  /// `started=false` echo — see [_applySalonState].
  void sendGameOver() {
    if (role != SalonRole.host) return;
    _gameOverPending = true;
    _sendJson(const <String, dynamic>{'type': 'gameOver'});
  }

  @override
  Iterable<int> get awaySeats sync* {
    if (!isStarting) return;
    for (final player in players) {
      if (player.name.endsWith(_awayMarker)) yield player.seat;
    }
  }

  // -------------------------------------------------------------- creation

  @override
  Future<void> createSalon(String host, int bots) async {
    role = SalonRole.host;
    botCount = bots.clamp(0, 5);
    hostName = host;
    myName = host;
    code = '';
    players.clear();
    isStarting = false;
    hostGone = false;
    _gameOverPending = false;
    // A brand-new table wipes any "the server closed us" history: only a
    // fresh session state may dial again.
    _closedByServer = false;
    // A fresh table owns the line: a recovery timer armed by a PREVIOUS
    // failure would fire seconds into the new salon, close its healthy
    // socket (the server logs a host leave and tears the lobby down) and
    // farm failure lines. This was the ~6-9 s salon killer.
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    _recoveryScheduled = false;
    _recoveryFailures = 0;
    // A fresh table starts a clean thread, even when no server answers.
    resetThread();
    _onceStamps.clear();
    notifyListeners();

    String? lastFailure;
    final wanted = botCount;
    for (final base in baseUrls) {
      try {
        if (await _openSalon(base, host, wanted)) return;
      } catch (error) {
        if (error is SalonRequestThrottled) {
          pushSystemMessage(SalonSystem.throttledCreate(error.retryAfter));
          return;
        }
        lastFailure = _friendlyError(error);
      }
    }
    code = '';
    activeBaseUrl = null;
    pushSystemMessage(
      SalonSystem.createFailed(lastFailure == null ? '' : ' ($lastFailure)'),
    );
  }

  Future<bool> _openSalon(String base, String host, int botWanted) async {
    final hook = createSalonCode;
    final openedCode = hook != null
        ? await hook(base, host)
        : await _postSalonCode(base, host);
    if (openedCode == null) return false;
    code = openedCode.toUpperCase();
    final result = await _attemptHandshake(base, host);
    if (!result.ok) return false;
    activeBaseUrl = base;
    _sendBots(botWanted);
    pushSystemMessage(SalonSystem.created(code));
    return true;
  }

  Future<String?> _postSalonCode(String base, String host) async {
    final client = HttpClient()
      ..connectionTimeout = handshakeTimeout
      ..userAgent = dudoUserAgent;
    try {
      // API v1 (2026-11): the Worker keeps /salons as a legacy alias; the
      // app speaks the versioned surface. A 429 carries retry-after.
      final request = await client
          .postUrl(Uri.parse('$base/api/v1/salons'))
          .timeout(handshakeTimeout);
      request.headers
        ..set(HttpHeaders.contentTypeHeader, 'application/json')
        ..set(HttpHeaders.acceptHeader, 'application/json');
      request.write(jsonEncode({'name': host}));
      final response = await request.close().timeout(handshakeTimeout);
      if (response.statusCode == 429) {
        // The edge protects creation per IP; surface the wait instead of
        // blindly hammering the other hosts.
        final waitRaw = response.headers.value(HttpHeaders.retryAfterHeader);
        final wait = int.tryParse(waitRaw ?? '') ?? 1;
        throw SalonRequestThrottled(wait);
      }
      if (response.statusCode != 201) {
        return null;
      }
      final body = jsonDecode(
        await response.transform(utf8.decoder).join(),
      ) as Map<String, dynamic>;
      final codeValue = body['code'];
      return codeValue is String && codeValue.length == 6 ? codeValue : null;
    } finally {
      client.close();
    }
  }

  // --------------------------------------------------------------- joining

  @override
  Future<SalonJoinResult> joinSalon(String joinCode, String guest) async {
    final cleaned = joinCode.trim().toUpperCase();
    final allowed = RegExp('^[${SalonSession.alphabet}]{6}\$');
    if (!allowed.hasMatch(cleaned)) {
      return SalonJoinResult(ok: false, message: SalonSystem.sixChars);
    }

    role = SalonRole.guest;
    hostName = '';
    myName = guest;
    code = cleaned;
    players.clear();
    isStarting = false;
    hostGone = false;
    _gameOverPending = false;
    // A brand-new table wipes any "the server closed us" history.
    _closedByServer = false;
    // Same killer as createSalon: a pending recovery timer from a previous
    // failure must not fire into the new handshake.
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    _recoveryScheduled = false;
    _recoveryFailures = 0;
    // A new table starts a clean thread (recovery never goes through here).
    resetThread();
    _onceStamps.clear();
    notifyListeners();

    String? refusal;
    for (final base in baseUrls) {
      SalonJoinResult result;
      try {
        result = await _attemptHandshake(base, guest);
        if (result.ok) {
          activeBaseUrl = base;
          pushSystemMessage(SalonSystem.connectedTab(code));
          return result;
        }
        // A firm answer from a reachable server (salon complet, partie
        // en cours…) ends the search; only an empty failure means the
        // server never answered and we try the next one.
        if (result.message != null) return result;
      } catch (error) {
        refusal = _friendlyError(error);
      }
      // Silence here has two very different causes: a dead network, or a
      // code nobody ever opened — the Worker refuses that upgrade with a
      // bare 404 the app can only read as "not upgraded". The plain
      // /state probe tells them apart; a dead network keeps the old story.
      if (await _salonMissing(base)) {
        return SalonJoinResult(ok: false, message: SalonSystem.salonUnknown);
      }
    }
    return SalonJoinResult(
      ok: false,
      message:
          'Salon injoignable pour l\u2019instant.'
          '${refusal == null ? '' : ' ($refusal)'}',
    );
  }

  /// Opens the WebSocket, sends the join frame and waits for the first
  /// server answer. Returns sans message when nothing came in time.
  Future<SalonJoinResult> _attemptHandshake(String base, String name) async {
    // No stale whispering: any previous listener is cut before the new
    // socket is wired, otherwise a single server frame can arrive twice
    // (old flow + new flow) — double bubbles, double system lines. The
    // fields clear synchronously; the close itself is not awaited: a
    // peer that will never ACK must not delay the new handshake.
    unawaited(_shutSocket());
    final completer = Completer<SalonJoinResult>();
    _joinCompleter = completer;
    WebSocketChannel? channel;
    // From here to the outcome (answer, failure or throw) the line is
    // owned: a recovery timer firing meanwhile must stand down instead of
    // closing this very socket.
    _dialing = true;
    final token = ++_dialToken;
    try {
      channel = await _connect(base);
      if (_disposed || token != _dialToken) {
        // Superseded: a newer dial owns the line already — leave its
        // fields strictly alone.
        await _closeChannel(channel);
        return const SalonJoinResult(ok: false);
      }
      _channel = channel;
      _frames = channel.stream.listen(
        _onServerFrame,
        onDone: _handleChannelClosed,
        onError: (Object error) {
          if (completer.isCompleted) return;
          completer.complete(const SalonJoinResult(ok: false));
        },
      );
      await channel.ready.timeout(handshakeTimeout);
      if (token != _dialToken) {
        unawaited(_shutOwn(channel));
        return const SalonJoinResult(ok: false);
      }
      _sendJson({'type': 'join', 'name': name});
      final result = await completer.future.timeout(
        handshakeTimeout,
        onTimeout: () {
          if (identical(_joinCompleter, completer)) {
            _joinCompleter = null;
          }
          return const SalonJoinResult(ok: false);
        },
      );
      if (identical(_joinCompleter, completer)) {
        _joinCompleter = null;
      }
      if (!result.ok) {
        // Close OUR channel only: a concurrent newer dial may own the
        // fields by now.
        unawaited(_shutOwn(channel));
      }
      return result;
    } catch (error) {
      if (identical(_joinCompleter, completer)) {
        _joinCompleter = null;
      }
      unawaited(_shutOwn(channel));
      rethrow;
    } finally {
      if (token == _dialToken) {
        _dialing = false;
      }
    }
  }

  Future<WebSocketChannel> _connect(String base) async {
    // API v1 (2026-11): the versioned WS surface; the legacy /salons
    // path remains a Worker-side alias.
    final uri = Uri.parse('$base/api/v1/salons/$code/ws')
        .replace(scheme: base.startsWith('https://') ? 'wss' : 'ws');
    final factory = channelFactory;
    if (factory != null) {
      return factory(uri);
    }
    // The edge sees this handshake like any other request: send the app's
    // name so a UA gate can let it through and drop generic scanners.
    return IOWebSocketChannel.connect(
      uri,
      customClient: _socketClient,
      connectTimeout: handshakeTimeout,
    );
  }

  // ------------------------------------------------------------- contracts

  @override
  void addBot() {
    if (role != SalonRole.host || isStarting) return;
    _sendJson(const <String, dynamic>{'type': 'addBot'});
  }

  @override
  void removeBot() {
    if (role != SalonRole.host || isStarting) return;
    _sendJson(const <String, dynamic>{'type': 'removeBot'});
  }

  @override
  void setBotName(int botSeat, String name) {
    // The Worker assigns bot names; individual renames come later.
  }

  @override
  Future<void> sendReaction(String emoji) async {
    if (isSpectator) return;
    if (_channel == null) {
      pushSystemMessage(SalonSystem.deadReaction);
      return;
    }
    if (!_spendChat()) {
      pushSystemMessage(SalonSystem.chatRate(_chatWait));
      return;
    }
    final clientId = _newMessageId();
    _sendJson(<String, dynamic>{
      'type': 'reaction',
      'emoji': emoji,
      'clientId': clientId,
    });
    _appendDialogue(
      {
        'seat': you >= 0 ? you : 0,
        'name': myName,
        'emoji': emoji,
        'clientId': clientId,
      },
      bodyOf: (_) => '',
      emojiOf: (raw) => '${raw['emoji'] ?? ''}',
    );
  }

  @override
  Future<void> sendChat(String body) async {
    final text = body.trim();
    if (text.isEmpty) return;
    if (_channel == null) {
      pushSystemMessage(SalonSystem.deadChat);
      return;
    }
    if (!_spendChat()) {
      pushSystemMessage(SalonSystem.chatRate(_chatWait));
      return;
    }
    final clientId = _newMessageId();
    _sendJson(<String, dynamic>{
      'type': 'chat',
      'text': text,
      'clientId': clientId,
    });
    _appendDialogue({
      'seat': you >= 0 ? you : 0,
      'name': myName,
      'text': text,
      'clientId': clientId,
    }, bodyOf: (raw) => '${raw['text'] ?? ''}');
  }

  @override
  Future<void> sendReport(
    String clientId,
    String reason, {
    String author = '',
    String text = '',
  }) async {
    if (clientId.isEmpty || _channel == null) return;
    if (!_spendChat()) return;
    _sendJson(<String, dynamic>{
      'type': 'report',
      'clientId': clientId,
      'reason': reason,
      'author': author,
      'text': text,
    });
  }

  @override
  Future<void> startGame() async {
    if (_disposed || role != SalonRole.host || isStarting) return;
    // Several taps while the Worker answers must not queue several rounds.
    final pending = _startCompleter;
    if (pending != null) return pending.future;
    final completer = Completer<void>();
    _startCompleter = completer;
    _sendJson(const <String, dynamic>{'type': 'start'});
    await completer.future.timeout(handshakeTimeout, onTimeout: () {});
    final confirmed = completer.isCompleted;
    if (identical(_startCompleter, completer)) {
      _startCompleter = null;
    }
    if (confirmed && !_disposed) {
      isStarting = true;
      notifyListeners();
    }
  }

  void _sendBots(int count) {
    for (var index = 0; index < count; index++) {
      _sendJson(const <String, dynamic>{'type': 'addBot'});
    }
  }

  void _sendJson(Object payload) {
    final channel = _channel;
    if (channel == null || _disposed) return;
    try {
      channel.sink.add(jsonEncode(payload));
    } catch (_) {
      // Socket dying; the close sweep handles the rest.
    }
  }

  Future<void> _shutSocket() async {
    final subscription = _frames;
    _frames = null;
    final channel = _channel;
    _channel = null;
    unawaited(subscription?.cancel());
    if (channel != null) {
      await _closeChannel(channel);
    }
  }

  /// The ownership-safe sibling of [_shutSocket]: closes OUR channel, but
  /// only clears the shared fields if they still point at it. A handshake
  /// superseded by a newer dial must never close the newer dial's socket
  /// or rip its listener out — that was the fresh-salon killer.
  Future<void> _shutOwn(WebSocketChannel? channel) async {
    if (channel == null) return;
    final frames = _frames;
    if (identical(_channel, channel)) {
      _frames = null;
      _channel = null;
      unawaited(frames?.cancel());
    }
    await _closeChannel(channel);
  }

  Future<void> _closeChannel(WebSocketChannel channel) async {
    try {
      // Bounded: a peer that will never ACK (dead radio mid-handshake)
      // must not hold the recovery machinery forever.
      await channel.sink.close().timeout(const Duration(seconds: 2));
    } catch (_) {
      // déjà parti
    }
  }

  // -------------------------------------------------------------- intake

  void _onServerFrame(Object? raw) {
    if (_disposed || raw == null) return;
    final String text;
    try {
      text = raw is String ? raw : utf8.decode(raw as List<int>);
    } catch (_) {
      return;
    }
    Map<String, dynamic> frame;
    try {
      frame = jsonDecode(text) as Map<String, dynamic>;
    } on FormatException catch (_) {
      return;
    }
    _handleServerFrame(frame);
  }

  void _handleServerFrame(Map<String, dynamic> frame) {
    // Every frame, whatever its kind, proves the flow is alive.
    _lastServerFrame = DateTime.now();
    switch (frame['type'] as String? ?? '') {
      case 'ping':
        // Answer the server's liveness probe; this pong is also OUR
        // outbound keepalive keeping the NAT entry alive.
        _sendJson(const <String, dynamic>{'type': 'pong'});
      case 'pong':
        break;
      case 'salon':
        _applySalonState((frame['salon'] as Map<String, dynamic>?) ?? {});
      case 'started':
        final waiting = _startCompleter;
        if (waiting != null && !waiting.isCompleted) {
          waiting.complete();
        }
        isStarting = true;
        notifyListeners();
      case 'closed':
        pushSystemMessage(
          SalonSystem.closed('${frame['reason'] ?? 'taverne vide'}'),
        );
        _closedByServer = true;
        _shutSocket();
      case 'error':
        final message = '${frame['message'] ?? 'Erreur inconnue'}';
        final join = _joinCompleter;
        if (join != null && !join.isCompleted) {
          _joinCompleter = null;
          join.complete(SalonJoinResult(ok: false, message: message));
        } else {
          pushSystemMessage(message);
        }
      case 'chat':
        _appendDialogue(
          frame['chat'],
          bodyOf: (chat) => '${chat['text'] ?? ''}',
        );
      case 'reaction':
        _appendDialogue(
          frame['reaction'],
          bodyOf: (_) => '',
          emojiOf: (reaction) => '${reaction['emoji'] ?? ''}',
        );
      case 'game':
        _relayTable('game', frame);
      case 'snapshot':
        final payload = frame['payload'];
        if (payload is Map<String, dynamic>) {
          // Keep the last picture the engine owner broadcast: a mid-game
          // handover to this phone rebuilds the engine from it.
          lastSnapshot = payload;
        }
        _relayTable('snapshot', frame);
      default:
        break;
    }
  }

  void _applySalonState(Map<String, dynamic> state) {
    final salonCode = '${state['code'] ?? ''}';
    if (salonCode.isNotEmpty) code = salonCode.toUpperCase();
    you = (state['you'] as num?)?.toInt() ?? -1;
    isStarting = state['started'] as bool? ?? false;
    // The Worker stamps a game epoch in every salon frame, bumped at
    // every `start` (fresh deal or rematch). A phone that dozed through
    // the previous game's end misses its `started=false` frame and would
    // otherwise keep last round's snapshot — the takeover restore then
    // resurrects the OLD table ("back at round 12", live report). An
    // epoch change means a new game began: the stale picture dies.
    final epoch = (state['epoch'] as num?)?.toInt() ?? -1;
    if (epoch != _seenSalonEpoch) {
      _seenSalonEpoch = epoch;
      lastSnapshot = null;
      hostTakeover = false;
    }
    // Mid-game join without a seat: the Worker seats the socket at -1.
    // The flag clears as soon as a real seat shows up (gameOver auto-seat).
    isSpectator = you < 0 && isStarting;
    hostSeat = (state['hostSeat'] as num?)?.toInt() ?? 0;
    // The role follows the engine's owner seat, not the join handshake:
    // a mid-game handover flips a guest to host (and an old host who
    // comes back after losing the bar to a guest, to guest).
    final wasHost = role == SalonRole.host;
    role = you >= 0 && you == hostSeat ? SalonRole.host : SalonRole.guest;
    if (!isStarting) {
      // The Worker heard the gameOver: the intent is fulfilled.
      _gameOverPending = false;
      // The table is a lobby again: a previous game's snapshot must not
      // be mistaken for the state of the next one.
      lastSnapshot = null;
      hostTakeover = false;
    } else if (_gameOverPending) {
      // Still "started" while a quit is pending: our earlier gameOver was
      // lost to a dead socket (doze). Re-announce it; idempotent.
      _sendJson(const <String, dynamic>{'type': 'gameOver'});
    } else {
      // Mid-game handover to this phone (guest seat now owns the engine):
      // one-shot flag consumed by the lobby screen to restore the engine
      // from [lastSnapshot] instead of dealing a fresh round.
      hostTakeover = !wasHost && role == SalonRole.host;
    }
    final playerList = state['players'] as List<dynamic>? ?? const [];
    players
      ..clear()
      ..addAll([
        for (final raw in playerList)
          if (raw is Map<String, dynamic>)
            SalonPlayer(
              seat: (raw['seat'] as num?)?.toInt() ?? -1,
              name: '${raw['name'] ?? '?'}',
              isHost: ((raw['seat'] as num?)?.toInt() ?? -1) == hostSeat,
              isBot: raw['bot'] as bool? ?? false,
            ),
      ])
      ..sort((a, b) => a.seat.compareTo(b.seat));
    botCount = players.where((player) => player.isBot).length;
    // The engine lives on the host's phone: if the host seat carries the
    // Worker's "à l'eau" marker while the table is still started, every
    // guest is staring at a frozen mirror. Say it once, loudly.
    SalonPlayer? hostPlayer;
    for (final player in players) {
      if (player.seat == hostSeat) hostPlayer = player;
    }
    final hostAway =
        isStarting &&
        hostPlayer != null &&
        hostPlayer.name.endsWith(_awayMarker);
    final wasGone = hostGone;
    hostGone = hostAway;
    if (hostGone && !wasGone) {
      pushSystemMessage(SalonSystem.hostGone);
    }
    notifyListeners();

    // The join handshake completes as soon as our seat is in the table —
    // or the Worker seated us as a spectator (you=-1, game running).
    final join = _joinCompleter;
    if (join != null && !join.isCompleted && (you >= 0 || isSpectator)) {
      _joinCompleter = null;
      join.complete(SalonJoinResult(ok: true, spectator: isSpectator));
    }
  }

  void _appendDialogue(
    Object? raw, {
    required String Function(Map<String, dynamic>) bodyOf,
    String Function(Map<String, dynamic>)? emojiOf,
  }) {
    if (raw is! Map<String, dynamic>) {
      return;
    }
    final seat = (raw['seat'] as num?)?.toInt() ?? -1;
    final stringBody = bodyOf(raw).trim();
    final stringEmoji = emojiOf?.call(raw);
    final clientId = raw['clientId'] is String
        ? (raw['clientId'] as String)
        : null;
    if (stringBody.isEmpty && (stringEmoji ?? '').isEmpty) {
      return;
    }

    // Stable ids reconcile our optimistic echo with the Worker echo, even
    // if other chat frames arrived in between. They also suppress duplicate
    // delivery/retries on every seat, not only on the sender's phone.
    if (clientId != null) {
      if (_seenMessageIds.contains(clientId)) return;
      _rememberMessageId(clientId);
    } else {
      // Compatibility with an older Worker during rolling upgrades: match
      // only a recent optimistic bubble by the same seat and exact payload.
      final legacyEcho = messages.reversed
          .take(16)
          .any(
            (message) =>
                message.isMine &&
                message.clientId != null &&
                message.authorSeat == seat &&
                message.body == stringBody &&
                message.emoji == stringEmoji &&
                DateTime.now().difference(message.at) <
                    const Duration(seconds: 10),
          );
      if (legacyEcho) return;
    }

    messages.add(
      SalonMessage(
        authorSeat: seat,
        authorName: '${raw['name'] ?? '?'}',
        body: stringBody,
        emoji: stringEmoji,
        kind: stringEmoji == null
            ? SalonMessageKind.chat
            : SalonMessageKind.emoji,
        at: DateTime.now(),
        isMine: seat == you,
        clientId: clientId,
      ),
    );
    notifyListeners();
  }

  String _newMessageId() =>
      '${DateTime.now().microsecondsSinceEpoch}-${_messageSequence++}';

  void _rememberMessageId(String id) {
    _seenMessageIds.add(id);
    _messageIdOrder.addLast(id);
    // Keep duplicate protection bounded for long-lived salon sessions.
    while (_messageIdOrder.length > 256) {
      _seenMessageIds.remove(_messageIdOrder.removeFirst());
    }
  }

  void _relayTable(String kind, Map<String, dynamic> frame) {
    _tableEvents.add(
      RelayedTableMessage(
        kind: kind,
        fromSeat: (frame['from'] as num?)?.toInt() ?? -1,
        payload: frame['payload'],
      ),
    );
  }

  void _handleChannelClosed() {
    final join = _joinCompleter;
    if (join != null && !join.isCompleted) {
      join.complete(const SalonJoinResult(ok: false));
    }
    if (_disposed || _closedByServer) {
      notifyListeners();
      return;
    }
    // The relay dropped us unexpectedly: try one automatic recovery. The
    // close code travels in the message so a phone-side mystery shows up
    // in the thread instead of staying silent (e.g. 1006 = transport lost
    // without a proper close frame).
    final closeCode = _channel?.closeCode;
    final closeReason = _channel?.closeReason;
    // The server handed our seat to another socket ("Siège repris sur un
    // autre téléphone"): a TERMINAL state. Dialing back would steal the
    // seat in return — two phones trading the host engine forever, two
    // parallel games (live salon 9VP2FY). Stand down; the sailor returns
    // by joining again when they choose to.
    if (closeReason != null && closeReason.contains('Siège repris')) {
      _closedByServer = true;
      unawaited(_shutSocket());
      pushSystemMessage(SalonSystem.seatStolen);
      notifyListeners();
      return;
    }
    final detail = closeCode == null
        ? ''
        : ' (fermeture $closeCode${closeReason == null || closeReason.isEmpty ? '' : ' — $closeReason'})';
    // Drop the dead flow's fields RIGHT NOW, in every path: a stale
    // _channel reads like "the socket survived" to the resume handler,
    // the watchdog and the senders.
    unawaited(_shutSocket());
    // While the phone dozes, the socket dies quietly: no failure loop in
    // the thread, the resume handles the reconnect.
    if (_appSuspended) {
      return;
    }
    pushSystemMessage(SalonSystem.lost(detail));
    _scheduleRecovery(_nextRecoveryDelay());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _appSuspended = true;
        // Timers frozen by the OS fire back-to-back on resume and miss —
        // drop the queued retry, the resume handles one clean attempt.
        _recoveryTimer?.cancel();
        _recoveryTimer = null;
        // The queued retry no longer exists: leave the flag set and
        // _scheduleRecovery refuses everything after the unlock — the
        // session stayed dead on its "connexion perdue" line forever.
        _recoveryScheduled = false;
      case AppLifecycleState.inactive:
      case AppLifecycleState.resumed:
        final wasSuspended = _appSuspended;
        _appSuspended = false;
        // A salon the server closed is terminal: no phoneSlept story, no
        // dial — a dead salon only farms failure lines on resume.
        if (!wasSuspended || _disposed || code.isEmpty || _closedByServer) {
          return;
        }
        if (_channel != null) {
          final silence = DateTime.now().difference(_lastServerFrame);
          if (silence < livenessStroke) return; // socket survived the doze
          // No frame since before the sleep: a zombie flow. The close
          // event already ran (or never will) — drop it like the watchdog
          // would and take one clean reconnect.
          unawaited(_shutSocket());
        }
        pushSystemMessage(SalonSystem.phoneSlept);
        // One clean attempt on unlock — force through any stale flag.
        _recoveryScheduled = false;
        _scheduleRecovery();
    }
  }

  /// A silent socket (nothing inbound for 75s while the app is awake) is a
  /// dead flow: the server pings every 20s, so true silence means the
  /// transport dropped without a close frame. Close it ourselves and run
  /// the recovery - this is what kept mirrors frozen and made bets vanish.
  void _checkLiveness() {
    if (_disposed || _appSuspended || _channel == null) return;
    final silence = DateTime.now().difference(_lastServerFrame);
    if (silence < livenessStroke) return;
    debugPrint(
      'salon: silence de ${silence.inSeconds}s, je coupe et je reprends',
    );
    pushSystemMessage(SalonSystem.watchdogCut);
    // Cut the flow AND mute its listener. _shutSocket reads the fields, so
    // hand it nothing: close the captured channel and cancel the captured
    // subscription ourselves, then clear the fields.
    final frames = _frames;
    final socket = _channel;
    _frames = null;
    _channel = null;
    unawaited(frames?.cancel());
    if (socket != null) {
      unawaited(_closeChannel(socket));
    }
    _scheduleRecovery();
  }

  void _scheduleRecovery([Duration? when]) {
    if (_recoveryScheduled) return; // one retry at a time, by design
    _recoveryScheduled = true;
    _recoveryTimer?.cancel();
    _recoveryTimer = Timer(when ?? reconnectDelay, () {
      _recoveryScheduled = false;
      unawaited(_recover());
    });
  }

  /// Exploding backoff after repeated failures: 1.2s, 2.4s, 4.8s… capped
  /// at 15s so an unreachable salon breathes instead of hammering.
  Duration _nextRecoveryDelay() {
    final delayMs =
        (reconnectDelay.inMilliseconds * (1 << _recoveryFailures.clamp(0, 4)))
            .clamp(reconnectDelay.inMilliseconds, 15000);
    return Duration(milliseconds: delayMs);
  }

  Future<void> _recover() async {
    // A salon closed by the server stays closed: no recovery dial.
    // A live socket or an in-flight create/join handshake mean the same:
    // recovery would close that healthy channel (the server would log a
    // leave and tear a host lobby down) — the late-timer salon killer.
    if (_disposed ||
        _recovering ||
        _closedByServer ||
        _dialing ||
        _channel != null) {
      return;
    }
    _recovering = true;
    final base = activeBaseUrl ?? baseUrls.first;
    try {
      final result = await _attemptHandshake(base, myName);
      if (result.ok) {
        _recoveryFailures = 0;
        // The story may be told again on the NEXT outage: drop the stamps.
        _onceStamps.clear();
        pushSystemMessage(SalonSystem.recovered(code));
        // Ask the host for a fresh table snapshot (mid-game recovery).
        sendGame(const <String, dynamic>{'kind': 'resync'});
        return;
      }
      _recoveryFailures++;
      final reason = result.message ?? SalonSystem.noServerReply;
      if (result.message != null) {
        // "Siège encore tenu": the seat's owner is still connected — a
        // Worker rule, not a dead salon. The seat frees within a
        // heartbeat (the next 20 s ping); keep retrying instead of
        // standing down.
        final held = reason.contains('encore tenu');
        if (!held) {
          _closedByServer = true;
        }
        _threadOnce(
          SalonSystem.salonRefused(reason),
          key: held ? 'held' : 'refused',
        );
        return;
      }
      _threadOnce(SalonSystem.unreachableTrack(reason), key: 'unreachable');
    } catch (error) {
      // On a phone, "why" is everything: DNS, proxy, captive portal. The
      // raw error stays in adb; the thread gets a human label only.
      debugPrint('salon: reconnexion a échoué : $error');
      // WebSocketChannelException "not upgraded" = the server answered an
      // HTTP code instead of 101: ghosted sockets (429) on our side, or a
      // phone-side captor (captive portal, VPN). The /healthz probe tells
      // which one — the status lands in the thread.
      var probe = '';
      if ('$error'.contains('not upgraded')) {
        probe = await _healthProbe(base);
      }
      _recoveryFailures++;
      _threadOnce(
        SalonSystem.unreachableBackoff('${_friendlyError(error)}$probe'),
        key: 'unreachable',
      );
    } finally {
      _recovering = false;
      if (!_disposed) notifyListeners();
      if (!_disposed &&
          _channel == null &&
          !_closedByServer &&
          !_appSuspended) {
        // The socket is still down: chase it. One scheduler at a time.
        _scheduleRecovery(_nextRecoveryDelay());
      }
    }
  }

  /// True only when the server FIRMLY says this code has no salon. A
  /// probe that cannot answer (dead network, 429, garbage) returns false
  /// so the caller keeps its "injoignable" story instead of blaming the
  /// code. The Worker's `/state` is the salon's own view, not a guess.
  Future<bool> _salonMissing(String base) async {
    final probe = salonProbe;
    bool? exists;
    try {
      exists = probe != null ? await probe(base, code) : await _httpSalonExists(base);
    } catch (error) {
      debugPrint('salon: sonde du code impossible : $error');
      exists = null;
    }
    return exists == false;
  }

  Future<bool?> _httpSalonExists(String base) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4)
      ..userAgent = dudoUserAgent;
    try {
      final request = await client
          .getUrl(Uri.parse('$base/api/v1/salons/$code/state'))
          .timeout(const Duration(seconds: 4));
      final response = await request.close().timeout(
        const Duration(seconds: 4),
      );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) return null;
      final data = jsonDecode(body);
      return data is Map && data['active'] == true;
    } finally {
      client.close();
    }
  }

  /// A non-101 answer to a WS upgrade needs a witness. The site serves
  /// `/healthz` with `{"ok":true}`: if the probe reads it, the phone's
  /// network reaches the Worker fine and the refusal came FROM the server
  /// (ghosted sockets, 429) — otherwise the flow is hijacked phone-side.
  Future<String> _healthProbe(String base) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6)
      ..userAgent = dudoUserAgent;
    try {
      final request = await client
          .getUrl(Uri.parse('$base/healthz'))
          .timeout(const Duration(seconds: 6));
      final response = await request.close().timeout(
        const Duration(seconds: 6),
      );
      final body = (await response.transform(utf8.decoder).join()).trim();
      final short = body.length > 22 ? '${body.substring(0, 22)}…' : body;
      return SalonSystem.networkResponse('${response.statusCode}', short);
    } catch (error) {
      return SalonSystem.networkProbeFailed(_friendlyError(error));
    } finally {
      client.close();
    }
  }

  /// A short, human label for a network failure — the thread must never
  /// read like a stack trace ("WebSocketChannelException: SocketException:
  /// Connection reset by peer (OS Error…)"). The raw error stays in adb.
  static String _friendlyError(Object error) {
    final raw = '$error';
    if (raw.contains('TimeoutException')) {
      return 'le serveur n\u2019a pas répondu';
    }
    if (raw.contains('SocketException')) {
      return 'réseau indisponible';
    }
    return 'la connexion a échoué';
  }

  /// Same failure twice in a minute reads like spam in the thread. The
  /// recovery machinery dedupes by KIND (key), not by exact text: the raw
  /// error inside the line varies (DNS, refused, timeout…), so a text
  /// comparison would let the same story repeat minute after minute.
  void _threadOnce(String body, {String? key}) {
    if (_disposed) return;
    final id = key ?? body;
    final now = DateTime.now();
    _onceStamps.removeWhere(
      (_, at) => now.difference(at) >= const Duration(seconds: 60),
    );
    final last = _onceStamps[id];
    if (last != null && now.difference(last) < const Duration(seconds: 60)) {
      return;
    }
    _onceStamps[id] = now;
    pushSystemMessage(body);
  }

  // -------------------------------------------------------------- cleanup

  /// Test hooks: drive the watchdog by hand instead of racing the event
  /// loop under a loaded suite.
  @visibleForTesting
  void debugAgeLastFrameForTest([Duration? age]) {
    _lastServerFrame = DateTime.now().subtract(
      age ?? const Duration(seconds: 600),
    );
  }

  @visibleForTesting
  void debugRunLivenessForTest() => _checkLiveness();

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _watchdog?.cancel();
    _watchdog = null;
    _outboundPing?.cancel();
    _outboundPing = null;
    _recoveryTimer?.cancel();
    _recoveryTimer = null;
    // Settle an in-flight handshake: its timeout would otherwise wake up
    // after dispose and talk to a dead ChangeNotifier.
    final join = _joinCompleter;
    if (join != null && !join.isCompleted) {
      _joinCompleter = null;
      join.complete(const SalonJoinResult(ok: false));
    }
    // Same for a start waiting on the Worker: its 8s timeout would
    // otherwise stay pending and wake up against a dead session.
    final start = _startCompleter;
    if (start != null && !start.isCompleted) {
      start.complete();
    }
    _frames?.cancel();
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      unawaited(channel.sink.close());
    }
    unawaited(_tableEvents.close());
    super.dispose();
  }
}
