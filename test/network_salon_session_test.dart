import 'dart:async';
import 'dart:convert';

import 'package:dudo/salon/network_salon_session.dart';
import 'package:dudo/salon/salon_models.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';

import 'salon_test_helpers.dart';

bool feedClosed(FakeWebSocketChannel channel) => channel.closed;

List<String> addBotFrames(List<String> sent) =>
    sent.where((frame) => frame.contains('"addBot"')).toList();

List<String> joinFrames(List<String> sent) =>
    sent.where((frame) => frame.contains('"join"')).toList();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('createSalon adopte le siège hôte et ajoute ses IA', () async {
    final harness = Harness();
    final done = harness.session.createSalon('Cap Hôte', 3);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    expect(framesOf(channel.sent, 'join'), hasLength(1));
    expect(
      channel.sent.firstWhere((frame) => frame.contains('"join"')),
      contains('Cap Hôte'),
    );

    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await done;
    await settle();

    expect(harness.session.connected, isTrue);
    expect(harness.session.role, SalonRole.host);
    expect(harness.session.code, 'S99FTH');
    expect(harness.session.activeBaseUrl, 'https://dudo.supercloud.fr');
    expect(harness.session.you, 0);
    expect(addBotFrames(channel.sent), hasLength(3));
    expect(
      harness.session.messages.last,
      isA<SalonMessage>()
          .having((message) => message.kind, 'kind', SalonMessageKind.system)
          .having(
            (message) => message.body,
            'body',
            contains('Ton salon est prêt'),
          ),
    );
  });

  test('les états du salon mettent l\u2019équipage à jour', () async {
    final harness = Harness();
    final done = harness.session.createSalon('Cap Hôte', 1);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          {'seat': 1, 'name': 'Barbe-Noire', 'bot': true},
        ],
      ),
    );
    await done;

    channel.serverSends(
      salonFrame(
        you: 0,
        started: true,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          {'seat': 1, 'name': 'Barbe-Noire', 'bot': true},
          {'seat': 2, 'name': 'Anne', 'bot': false},
        ],
      ),
    );
    await settle();

    expect(harness.session.players, hasLength(3));
    expect(harness.session.bots.map((player) => player.name), ['Barbe-Noire']);
    expect(
      harness.session.players.firstWhere((player) => player.seat == 0).isHost,
      isTrue,
    );
    expect(
      harness.session.players.firstWhere((player) => player.seat == 2).isHost,
      isFalse,
    );
    expect(harness.session.isStarting, isTrue);
  });

  test('chat et réactions relayés, avec \u2019mine\u2019 par siège', () async {
    final harness = Harness();
    final done = harness.session.createSalon('Cap Hôte', 0);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          {'seat': 1, 'name': 'Anne', 'bot': false},
        ],
      ),
    );
    await done;

    final baseline = harness.session.messages.length;
    await harness.session.sendChat('En route !');
    expect(framesOf(channel.sent, 'chat').first, contains('En route !'));
    expect(harness.session.messages, hasLength(baseline + 1));
    expect(harness.session.messages.last.body, 'En route !');
    expect(harness.session.messages.last.clientId, isNotNull);
    final clientId =
        (jsonDecode(framesOf(channel.sent, 'chat').first)
                as Map<String, dynamic>)['clientId']
            as String;

    // An unrelated frame may beat the server echo back to the sender.
    channel.serverSends(<String, dynamic>{
      'type': 'chat',
      'chat': {'seat': 1, 'name': 'Anne', 'text': 'Salut capitaine !'},
    });
    // The same id is echoed twice to simulate a retry/duplicate delivery.
    final ownEcho = <String, dynamic>{
      'type': 'chat',
      'chat': {
        'seat': 0,
        'name': 'Cap Hôte',
        'text': 'En route !',
        'clientId': clientId,
      },
    };
    channel.serverSends(ownEcho);
    channel.serverSends(ownEcho);
    channel.serverSends(<String, dynamic>{
      'type': 'reaction',
      'reaction': {'seat': 1, 'name': 'Anne', 'emoji': '🍺'},
    });
    channel.serverSends(<String, dynamic>{
      'type': 'chat',
      'chat': {'seat': 0, 'name': 'Cap Hôte', 'text': 'Toujours !'},
    });
    await settle();

    expect(harness.session.messages, hasLength(baseline + 4));
    expect(harness.session.messages[baseline].body, 'En route !');
    expect(harness.session.messages[baseline].isMine, isTrue);
    expect(harness.session.messages[baseline + 1].body, 'Salut capitaine !');
    expect(harness.session.messages[baseline + 1].isMine, isFalse);
    expect(harness.session.messages[baseline + 2].kind, SalonMessageKind.emoji);
    expect(harness.session.messages[baseline + 3].body, 'Toujours !');
    expect(harness.session.messages[baseline + 3].isMine, isTrue);
  });

  test('startGame côté hôte attend le \u2019started\u2019 du Worker', () async {
    final harness = Harness();
    final creation = harness.session.createSalon('Cap Hôte', 0);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          {'seat': 1, 'name': 'Anne', 'bot': false},
        ],
      ),
    );
    await creation;

    final started = harness.session.startGame();
    await settle();
    expect(framesOf(channel.sent, 'start'), hasLength(1));
    channel.serverSends(
      salonFrame(
        you: 0,
        started: true,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          {'seat': 1, 'name': 'Anne', 'bot': false},
        ],
      ),
    );
    channel.serverSends(const <String, dynamic>{'type': 'started'});
    await started;
    expect(harness.session.isStarting, isTrue);
  });

  test('startGame concurrent → un seul start émis vers le Worker', () async {
    final harness = Harness();
    final creation = harness.session.createSalon('Cap Hôte', 0);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          {'seat': 1, 'name': 'Anne', 'bot': false},
        ],
      ),
    );
    await creation;

    final first = harness.session.startGame();
    final second = harness.session.startGame();
    final third = harness.session.startGame();
    await settle();
    expect(framesOf(channel.sent, 'start'), hasLength(1));

    channel.serverSends(const <String, dynamic>{'type': 'started'});
    await Future.wait([first, second, third]);
    expect(harness.session.isStarting, isTrue);
  });

  test(
    'startGame sans confirmation du Worker ne prétend pas démarré',
    () async {
      final harness = Harness(timeoutMillis: 40);
      final creation = harness.session.createSalon('Cap Hôte', 0);
      await settle();
      final channel = harness.channel(
        'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
      );
      await untilOneSent(channel);
      channel.serverSends(
        salonFrame(
          you: 0,
          players: <Map<String, dynamic>>[
            {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
            {'seat': 1, 'name': 'Anne', 'bot': false},
          ],
        ),
      );
      await creation;

      await harness.session.startGame();
      expect(harness.session.isStarting, isFalse);
      // A second press may retry once the pending attempt expired.
      await harness.session.startGame();
      expect(framesOf(channel.sent, 'start'), hasLength(2));
    },
  );

  test('startGame côté invité reste silencieux', () async {
    final harness = Harness();
    final joining = harness.session.joinSalon('S99FTH', 'Anne');
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 1,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          {'seat': 1, 'name': 'Anne', 'bot': false},
        ],
      ),
    );
    final result = await joining;
    expect(result.ok, isTrue);
    expect(harness.session.role, SalonRole.guest);
    expect(harness.session.you, 1);

    await harness.session.startGame();
    await settle();
    expect(framesOf(channel.sent, 'start'), isEmpty);
  });

  test('un refus ferme du serveur court-circuite les autres hôtes', () async {
    final harness = Harness();
    final joining = harness.session.joinSalon('S99FTH', 'Anne');
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(<String, dynamic>{
      'type': 'error',
      'message': 'Salon complet.',
    });
    final result = await joining;

    expect(result.ok, isFalse);
    expect(result.message, contains('Salon complet'));
    // Only the first host was ever contacted.
    expect(
      harness.channels.keys.any((key) => key.contains('workers.dev')),
      isFalse,
    );
  });

  test('joinSalon reçoit un code trop court sans réseau', () async {
    final harness = Harness();
    final result = await harness.session.joinSalon('ZZZ', 'Anne');
    expect(result.ok, isFalse);
    expect(result.message, contains('six caractères'));
    expect(harness.channels, isEmpty);
  });

  test('un code inconnu reçoit un refus net, pas une boucle', () async {
    var probes = 0;
    final session = NetworkSalonSession(
      handshakeTimeout: const Duration(milliseconds: 40),
      channelFactory: (uri) => FakeWebSocketChannel.unreachable(uri),
      salonProbe: (_, code) async {
        probes++;
        expect(code, 'ZZZZZZ');
        return false;
      },
    );
    final result = await session.joinSalon('zzzzzz', 'Anne');

    expect(result.ok, isFalse);
    expect(result.message, contains('Aucun salon'));
    expect(probes, 1);
    session.dispose();
  });

  test('une sonde muette garde le message réseau', () async {
    final session = NetworkSalonSession(
      handshakeTimeout: const Duration(milliseconds: 40),
      channelFactory: (uri) => FakeWebSocketChannel.unreachable(uri),
      salonProbe: (_, _) async => null,
    );
    final result = await session.joinSalon('ZZZZZZ', 'Anne');

    expect(result.ok, isFalse);
    expect(result.message, contains('injoignable'));
    session.dispose();
  });

  test('un nouveau salon efface le fil du précédent (réseau)', () async {
    final session = NetworkSalonSession(
      handshakeTimeout: const Duration(milliseconds: 40),
      channelFactory: (uri) => FakeWebSocketChannel.unreachable(uri),
    );
    session.pushSystemMessage('Ligne de l\u2019ancien salon');
    expect(session.messages, isNotEmpty);

    await session.createSalon('Cap Hôte', 1);

    expect(
      session.messages,
      hasLength(1),
      reason: 'le thread repart à neuf, ancien salon non retenu',
    );
    expect(
      session.messages.first.body,
      contains('Le salon n\'a pas pu être créé'),
      reason: 'seule la ligne de la nouvelle tentative subsiste',
    );
  });

  test('un nouveau salon efface le fil du précédent (local)', () async {
    final session = LocalSalonSession();
    await session.createSalon('Cap Hôte', 0);
    await session.sendChat('Hola la table !');
    expect(session.messages, hasLength(2));

    await session.createSalon('Cap Hôte', 0);

    expect(session.messages, hasLength(1));
    expect(session.messages.first.kind, SalonMessageKind.system);
    expect(session.messages.first.body, contains('Ton salon est prêt'));
  });

  test(
    'salon introuvable sur l\u2019hôte unique → échec sans message ferme',
    () async {
      final channels = <String, FakeWebSocketChannel>{};
      final session = NetworkSalonSession(
        handshakeTimeout: const Duration(milliseconds: 40),
        channelFactory: (uri) => channels.putIfAbsent(
          uri.toString(),
          () => FakeWebSocketChannel.unreachable(uri),
        ),
      );
      final result = await session.joinSalon('S99FTH', 'Anne');
      expect(result.ok, isFalse);
      expect(channels, hasLength(1));
      expect(session.connected, isFalse);
    },
  );

  test('salon fermé par le Worker → socket coupé et ligne système', () async {
    final harness = Harness();
    final creation = harness.session.createSalon('Cap Hôte', 0);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await creation;

    channel.serverSends(<String, dynamic>{
      'type': 'closed',
      'reason': 'L\u2019hôte a quitté la taverne.',
    });
    await settle();
    await Future<void>.delayed(const Duration(milliseconds: 30));

    expect(harness.session.connected, isFalse);
    expect(feedClosed(channel), isTrue);
    expect(
      harness.session.messages.last.body,
      contains('L\u2019hôte a quitté'),
    );
  });

  test('les payloads relayés du jeu ressortent sur le flux table', () async {
    final harness = Harness();
    final creation = harness.session.createSalon('Cap Hôte', 0);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await creation;

    final received = Completer<RelayedTableMessage>();
    harness.session.tableEvents.listen(received.complete);
    channel.serverSends(<String, dynamic>{
      'type': 'game',
      'from': 0,
      'payload': <String, dynamic>{'kind': 'bid', 'quantity': 3, 'face': 4},
    });
    await settle();

    final message = await received.future;
    expect(message.kind, 'game');
    expect(message.fromSeat, 0);
    expect((message.payload as Map<String, dynamic>)['kind'], 'bid');
  });

  test(
    'reconnexion automatique après coupure, puis demande de resync',
    () async {
      final created = <FakeWebSocketChannel>[];
      final session = NetworkSalonSession(
        handshakeTimeout: const Duration(milliseconds: 80),
        reconnectDelay: const Duration(milliseconds: 20),
        createSalonCode: (_, _) async => 'S99FTH',
        channelFactory: (uri) {
          final channel = FakeWebSocketChannel.confirmed(uri);
          created.add(channel);
          return channel;
        },
      );

      final creating = session.createSalon('Cap Hôte', 0);
      await settle();
      await untilOneSent(created.first);
      created.first.serverSends(
        salonFrame(
          you: 0,
          players: <Map<String, dynamic>>[
            {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          ],
        ),
      );
      await creating;
      expect(session.connected, isTrue);

      // The relay drops the socket unexpectedly.
      await created.first.serverCloses();
      for (var index = 0; index < 100 && created.length < 2; index++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(created, hasLength(2));
      expect(
        session.messages.any(
          (message) => message.body.contains('Connexion interrompue'),
        ),
        isTrue,
      );

      // The recovery handshake replays the join, then asks the host for a
      // fresh snapshot so a mid-game phone can resume.
      await untilOneSent(created[1]);
      created[1].serverSends(
        salonFrame(
          you: 0,
          players: <Map<String, dynamic>>[
            {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          ],
        ),
      );
      await settle(6);
      expect(session.connected, isTrue);
      expect(
        framesOf(
          created[1].sent,
          'game',
        ).any((frame) => frame.contains('"resync"')),
        isTrue,
      );
      expect(
        session.messages.any(
          (message) => message.body.contains('de retour dans le salon'),
        ),
        isTrue,
      );
      session.dispose();
    },
  );

  test('une ancienne socket coupée ne murmure plus dans le fil', () async {
    final created = <FakeWebSocketChannel>[];
    final session = NetworkSalonSession(
      handshakeTimeout: const Duration(milliseconds: 80),
      reconnectDelay: const Duration(milliseconds: 20),
      createSalonCode: (_, _) async => 'S99FTH',
      channelFactory: (uri) {
        final channel = FakeWebSocketChannel.confirmed(uri);
        created.add(channel);
        return channel;
      },
    );

    final creating = session.createSalon('Cap Hôte', 0);
    await settle();
    await untilOneSent(created.first);
    created.first.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await creating;

    // The relay drops the socket; the recovery dials another one.
    await created.first.serverCloses();
    for (var tick = 0; tick < 100 && created.length < 2; tick++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(created, hasLength(2));
    await untilOneSent(created[1]);
    created[1].serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await settle(6);

    // The OLD flow must have stopped listening — the double-delivery fix
    // guarantees no whisper can ever land in the thread again. (Peeking
    // frames into the closed fake controller would throw; the contract is
    // the cancellation itself.)
    expect(created.first.unlistened, isTrue, reason: 'flux fantôme mueté');
    session.dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('le client répond pong au ping du serveur (liveness partagé)', () async {
    final created = <FakeWebSocketChannel>[];
    final session = NetworkSalonSession(
      handshakeTimeout: const Duration(milliseconds: 80),
      reconnectDelay: const Duration(milliseconds: 20),
      createSalonCode: (_, _) async => 'S99FTH',
      channelFactory: (uri) {
        final channel = FakeWebSocketChannel.confirmed(uri);
        created.add(channel);
        return channel;
      },
    );

    final creating = session.createSalon('Cap Hôte', 0);
    await settle();
    await untilOneSent(created.first);
    created.first.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await creating;

    // The server probes liveness; the client must answer a pong frame.
    created.first.serverSends(const <String, dynamic>{'type': 'ping'});
    await settle(6);
    final pongs = framesOf(created.first.sent, 'pong');
    expect(pongs, hasLength(greaterThanOrEqualTo(1)));
    session.dispose();
  });

  test('un flux totalement muet est coupé puis remplacé (watchdog)', () async {
    final created = <FakeWebSocketChannel>[];
    final session = NetworkSalonSession(
      handshakeTimeout: const Duration(milliseconds: 80),
      reconnectDelay: const Duration(milliseconds: 20),
      livenessStroke: const Duration(milliseconds: 1200),
      livenessTick: const Duration(milliseconds: 300),
      createSalonCode: (_, _) async => 'S99FTH',
      channelFactory: (uri) {
        final channel = FakeWebSocketChannel.confirmed(uri);
        created.add(channel);
        return channel;
      },
    );

    final creating = session.createSalon('Cap Hôte', 0);
    await settle();
    await untilOneSent(created.first);
    created.first.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await creating;

    // The server never speaks again (no pings, no traffic): the watchdog
    // must cut the dessicated flow and run the recovery machinery. We age
    // the last frame by hand and pull the check directly: depending on
    // real timers under a loaded suite would be exactly the flake this
    // hook removes. What matters: channel #1 cut, successor dialled.
    session.debugAgeLastFrameForTest();
    session.debugRunLivenessForTest();
    for (var tick = 0; tick < 100 && created.length < 2; tick++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(feedClosed(created.first), isTrue, reason: 'le flux muet est coupé');
    expect(
      created.length,
      greaterThanOrEqualTo(2),
      reason: 'un successeur a été déroulé pour la reprise',
    );
    session.dispose();
  }, timeout: const Timeout(Duration(seconds: 30)));

  test(
    'une création en 429 informe du délai sans marteler les autres hôtes',
    () async {
      final session = NetworkSalonSession(
        baseUrls: const ['https://dudo.supercloud.fr', 'https://workers.dev'],
        createSalonCode: (_, _) async => throw SalonRequestThrottled(3),
        channelFactory: (uri) => FakeWebSocketChannel.confirmed(uri),
      );
      await session.createSalon('Cap Hôte', 1);

      expect(
        session.messages.last.body.toLowerCase(),
        contains('réessaie'),
        reason: 'le 429 doit expliquer la pause',
      );
      expect(session.connected, isFalse);
      expect(session.code, isEmpty);
    },
  );

  test('le seau de chat laisse une rafale de 3 puis refuse la 4e', () async {
    final harness = Harness();
    final done = harness.session.createSalon('Cap Hôte', 0);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await done;
    await settle();

    for (var round = 0; round < 3; round++) {
      await harness.session.sendChat('Message $round');
    }
    expect(framesOf(channel.sent, 'chat'), hasLength(3));

    await harness.session.sendChat('Le quatrième');
    expect(framesOf(channel.sent, 'chat'), hasLength(3));
    expect(
      harness.session.messages.last.body.toLowerCase(),
      contains('attends'),
      reason: 'le refus local doit être visible',
    );
  });

  test('un gameOver perdu pendant la coupure est rejoué au salon', () async {
    final harness = Harness();
    final done = harness.session.createSalon('Cap Hôte', 0);
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await done;
    await settle();

    // The host quits a started table: the intent goes out immediately.
    harness.session.sendGameOver();
    expect(framesOf(channel.sent, 'gameOver'), hasLength(1));

    // The socket was dead while sending: the Worker still reports
    // started=true, and every fresh salon state replays the intent.
    channel.serverSends(
      salonFrame(
        you: 0,
        started: true,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await settle();
    expect(framesOf(channel.sent, 'gameOver'), hasLength(2));

    // The Worker reopened the salon (started=false echo): the intent is
    // fulfilled and must NOT fire again on later frames.
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await settle();
    channel.serverSends(
      salonFrame(
        you: 0,
        started: true,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
        ],
      ),
    );
    await settle();
    expect(framesOf(channel.sent, 'gameOver'), hasLength(2));
  });

  test('la reprise du siège 0 rend le rôle hôte', () async {
    final harness = Harness();
    final joining = harness.session.joinSalon('S99FTH', 'Anne');
    await settle();
    final channel = harness.channel(
      'wss://dudo.supercloud.fr/api/v1/salons/S99FTH/ws',
    );
    await untilOneSent(channel);
    channel.serverSends(
      salonFrame(
        you: 1,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          {'seat': 1, 'name': 'Anne', 'bot': false},
        ],
      ),
    );
    final result = await joining;
    expect(result.ok, isTrue);
    expect(harness.session.role, SalonRole.guest);

    // The Worker hands the host seat back (reclaim after the original
    // host left): seat 0 is the host seat, whoever holds it.
    channel.serverSends(
      salonFrame(
        you: 0,
        players: <Map<String, dynamic>>[
          {'seat': 0, 'name': 'Anne', 'bot': false},
          {'seat': 1, 'name': 'Barbe-Noire', 'bot': true},
        ],
      ),
    );
    await settle();
    expect(harness.session.role, SalonRole.host);
  });

  test(
    'verrouiller pendant une reprise programmée ne bloque pas le salon',
    () async {
      final created = <FakeWebSocketChannel>[];
      final session = NetworkSalonSession(
        handshakeTimeout: const Duration(milliseconds: 80),
        reconnectDelay: const Duration(milliseconds: 20),
        createSalonCode: (_, _) async => 'S99FTH',
        channelFactory: (uri) {
          final channel = FakeWebSocketChannel.confirmed(uri);
          created.add(channel);
          return channel;
        },
      );

      final creating = session.createSalon('Cap Hôte', 0);
      await settle();
      await untilOneSent(created.first);
      created.first.serverSends(
        salonFrame(
          you: 0,
          players: <Map<String, dynamic>>[
            {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          ],
        ),
      );
      await creating;
      expect(session.connected, isTrue);

      // The socket drops while the app is awake: a recovery gets scheduled…
      await created.first.serverCloses();
      await settle();
      // …but the phone locks right away, canceling the pending retry.
      session.didChangeAppLifecycleState(AppLifecycleState.paused);
      await settle();

      // Unlock: one clean attempt must follow. Before the fix, the stale
      // scheduler flag swallowed it and the salon never came back.
      session.didChangeAppLifecycleState(AppLifecycleState.resumed);
      for (var index = 0; index < 100 && created.length < 2; index++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(created, hasLength(2));
      await untilOneSent(created[1]);
      created[1].serverSends(
        salonFrame(
          you: 0,
          players: <Map<String, dynamic>>[
            {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          ],
        ),
      );
      await settle(6);
      expect(session.connected, isTrue);
    },
  );

  test(
    'un socket mort pendant la veille est repris au déverrouillage',
    () async {
      final created = <FakeWebSocketChannel>[];
      final session = NetworkSalonSession(
        handshakeTimeout: const Duration(milliseconds: 80),
        reconnectDelay: const Duration(milliseconds: 20),
        createSalonCode: (_, _) async => 'S99FTH',
        channelFactory: (uri) {
          final channel = FakeWebSocketChannel.confirmed(uri);
          created.add(channel);
          return channel;
        },
      );

      final creating = session.createSalon('Cap Hôte', 0);
      await settle();
      await untilOneSent(created.first);
      created.first.serverSends(
        salonFrame(
          you: 0,
          players: <Map<String, dynamic>>[
            {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          ],
        ),
      );
      await creating;
      expect(session.connected, isTrue);

      // The phone dozes and the socket dies SILENTLY while suspended: no
      // close frame surfaces until the flow is dropped by hand.
      session.didChangeAppLifecycleState(AppLifecycleState.paused);
      await created.first.serverCloses();
      await settle();

      // Unlock: the dead flow must not read as "the socket survived the
      // doze" — the reconnect has to happen right away.
      session.didChangeAppLifecycleState(AppLifecycleState.resumed);
      for (var index = 0; index < 100 && created.length < 2; index++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(created, hasLength(2));
      await untilOneSent(created[1]);
      created[1].serverSends(
        salonFrame(
          you: 0,
          players: <Map<String, dynamic>>[
            {'seat': 0, 'name': 'Cap Hôte', 'bot': false},
          ],
        ),
      );
      await settle(6);
      expect(session.connected, isTrue);
    },
  );
}
