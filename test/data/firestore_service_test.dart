// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sds_mobile_tracker/core/constants/app_constants.dart';
import 'package:sds_mobile_tracker/data/models/daily_update_log_model.dart';
import 'package:sds_mobile_tracker/data/models/schedule_config_model.dart';
import 'package:sds_mobile_tracker/data/models/tracking_item_model.dart';
import 'package:sds_mobile_tracker/data/services/firestore_service.dart';

class MockFirebaseFirestore extends Mock implements FirebaseFirestore {}

class MockCollectionReference extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class MockDocumentReference extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

class MockQuery extends Mock implements Query<Map<String, dynamic>> {}

class MockQuerySnapshot extends Mock
    implements QuerySnapshot<Map<String, dynamic>> {}

class MockQueryDocumentSnapshot extends Mock
    implements QueryDocumentSnapshot<Map<String, dynamic>> {}

class MockDocumentSnapshot extends Mock
    implements DocumentSnapshot<Map<String, dynamic>> {}

class MockWriteBatch extends Mock implements WriteBatch {}

void main() {
  setUpAll(() {
    registerFallbackValue(const Settings());
    registerFallbackValue(SetOptions(merge: true));
    registerFallbackValue(<String, dynamic>{});
    registerFallbackValue(MockDocumentReference());
  });

  late MockFirebaseFirestore mockFirestore;
  late MockCollectionReference usersCollection;
  late MockDocumentReference userDoc;
  late MockCollectionReference projectsCollection;
  late MockCollectionReference trackingItemsCollection;
  late MockCollectionReference logsCollection;
  late MockCollectionReference scheduleConfigsCollection;
  late FirestoreService service;

  final now = DateTime(2026, 12, 18, 9, 30);
  const uid = 'user_123';

  setUp(() {
    mockFirestore = MockFirebaseFirestore();
    usersCollection = MockCollectionReference();
    userDoc = MockDocumentReference();
    projectsCollection = MockCollectionReference();
    trackingItemsCollection = MockCollectionReference();
    logsCollection = MockCollectionReference();
    scheduleConfigsCollection = MockCollectionReference();

    when(() => mockFirestore.collection('users')).thenReturn(usersCollection);
    when(() => usersCollection.doc(uid)).thenReturn(userDoc);
    when(() => userDoc.collection('projects')).thenReturn(projectsCollection);
    when(
      () => userDoc.collection('tracking_items'),
    ).thenReturn(trackingItemsCollection);
    when(
      () => userDoc.collection('daily_update_logs'),
    ).thenReturn(logsCollection);
    when(
      () => userDoc.collection('schedule_configs'),
    ).thenReturn(scheduleConfigsCollection);

    service = FirestoreService(firestore: mockFirestore);
  });

  group('FirestoreService.enableOfflinePersistence', () {
    test('sets Settings with persistenceEnabled: true', () {
      when(() => mockFirestore.settings = any()).thenReturn(const Settings());

      service.enableOfflinePersistence();

      verify(
        () => mockFirestore.settings = const Settings(persistenceEnabled: true),
      ).called(1);
    });
  });

  group('FirestoreService.saveDailyLog', () {
    test(
      'throws ArgumentError when note is empty or whitespace-only',
      () async {
        final emptyLog = DailyUpdateLogModel(
          id: 'item_01_2026-12-18',
          itemId: 'item_01',
          date: '2026-12-18',
          status: TrafficLightStatus.green,
          note: '   \n\t ',
          createdAt: now,
          updatedAt: now,
        );

        await expectLater(
          () => service.saveDailyLog(uid, emptyLog),
          throwsArgumentError,
        );

        verifyNever(() => logsCollection.doc(any()));
      },
    );

    test('writes log document when note is valid', () async {
      final logDoc = MockDocumentReference();
      when(() => logsCollection.doc('item_01_2026-12-18')).thenReturn(logDoc);
      when(() => logDoc.set(any())).thenAnswer((_) async {});

      final validLog = DailyUpdateLogModel(
        id: 'item_01_2026-12-18',
        itemId: 'item_01',
        date: '2026-12-18',
        status: TrafficLightStatus.yellow,
        note: 'Đang chờ review PR',
        createdAt: now,
        updatedAt: now,
      );

      await service.saveDailyLog(uid, validLog);

      final captured = verify(() => logDoc.set(captureAny())).captured;
      expect(captured, hasLength(1));
      final payload = captured.single as Map<String, dynamic>;
      expect(payload['id'], 'item_01_2026-12-18');
      expect(payload['status'], 'YELLOW');
      expect(payload['note'], 'Đang chờ review PR');
    });
  });

  group('FirestoreService.seedDefaultDataIfEmpty', () {
    test('skips seeding when tracking_items already has documents', () async {
      final limitedQuery = MockQuery();
      final querySnapshot = MockQuerySnapshot();
      final existingDoc = MockQueryDocumentSnapshot();

      when(() => trackingItemsCollection.limit(1)).thenReturn(limitedQuery);
      when(() => limitedQuery.get()).thenAnswer((_) async => querySnapshot);
      when(() => querySnapshot.docs).thenReturn([existingDoc]);

      await service.seedDefaultDataIfEmpty(uid, now: now);

      verifyNever(() => mockFirestore.batch());
    });

    test(
      'batch-writes 2 projects, 10 tracking items, and 1 default config when empty',
      () async {
        final limitedQuery = MockQuery();
        final querySnapshot = MockQuerySnapshot();
        final batch = MockWriteBatch();

        when(() => trackingItemsCollection.limit(1)).thenReturn(limitedQuery);
        when(() => limitedQuery.get()).thenAnswer((_) async => querySnapshot);
        when(() => querySnapshot.docs).thenReturn(const []);
        when(() => mockFirestore.batch()).thenReturn(batch);

        when(() => projectsCollection.doc(any())).thenAnswer((_) {
          return MockDocumentReference();
        });
        when(() => trackingItemsCollection.doc(any())).thenAnswer((_) {
          return MockDocumentReference();
        });
        final configDoc = MockDocumentReference();
        when(() => scheduleConfigsCollection.doc('default')).thenReturn(
          configDoc,
        );
        when(() => batch.commit()).thenAnswer((_) async {});

        await service.seedDefaultDataIfEmpty(uid, now: now);

        // 2 projects + 10 tracking items + 1 schedule config = 13 batch.set calls
        verify(() => batch.set<Map<String, dynamic>>(any(), any())).called(13);
        verify(() => projectsCollection.doc('proj_superapp')).called(1);
        verify(() => projectsCollection.doc('proj_ca')).called(1);
        for (var i = 1; i <= 10; i++) {
          final id = 'item_${i.toString().padLeft(2, '0')}';
          verify(() => trackingItemsCollection.doc(id)).called(1);
        }
        verify(() => scheduleConfigsCollection.doc('default')).called(1);
        verify(() => batch.commit()).called(1);
      },
    );
  });

  group('FirestoreService.saveFcmToken', () {
    test('merges fcmToken onto user document', () async {
      when(() => userDoc.set(any(), any())).thenAnswer((_) async {});

      await service.saveFcmToken(uid, 'fcm_token_abc');

      final captured = verify(
        () => userDoc.set(captureAny(), captureAny()),
      ).captured;
      final data = captured[0] as Map<String, dynamic>;
      final options = captured[1] as SetOptions;
      expect(data['uid'], uid);
      expect(data['fcmToken'], 'fcm_token_abc');
      expect(data.containsKey('updatedAt'), isTrue);
      expect(options.merge, isTrue);
    });
  });

  group('FirestoreService.saveScheduleConfig', () {
    test('saves schedule config with SetOptions(merge: true)', () async {
      final configDoc = MockDocumentReference();
      when(() => scheduleConfigsCollection.doc('default')).thenReturn(configDoc);
      when(() => configDoc.set(any(), any())).thenAnswer((_) async {});

      final config = ScheduleConfigModel(
        workingDays: const [1, 2, 3, 4, 5],
        holidays: const ['2026-12-25'],
        morningReminderTime: '08:30',
        eodReminderTime: '17:45',
        weeklySummaryDay: DateTime.friday,
        weeklySummaryTime: '16:00',
        telegramEnabled: true,
        telegramChatId: '-100999',
        jiraEnabled: true,
        jiraBaseUrl: 'https://sds.atlassian.net',
        jiraEmail: 'lead@sds.vn',
        jiraProjectKeys: const ['SDS'],
        createdAt: now,
        updatedAt: now,
      );

      await service.saveScheduleConfig(uid, config);

      final captured = verify(
        () => configDoc.set(captureAny(), captureAny()),
      ).captured;
      final payload = captured[0] as Map<String, dynamic>;
      final options = captured[1] as SetOptions;
      expect(payload['morningReminderTime'], '08:30');
      expect(payload['holidays'], ['2026-12-25']);
      expect(payload.containsKey('createdAt'), isTrue);
      expect(options.merge, isTrue);
    });
  });

  group('FirestoreService streams', () {
    test(
      'watchTrackingItems sorts items client-side by sortOrder ascending',
      () async {
        final snapshot = MockQuerySnapshot();
        final doc2 = MockQueryDocumentSnapshot();
        final doc1 = MockQueryDocumentSnapshot();

        when(() => doc2.id).thenReturn('item_02');
        when(() => doc2.data()).thenReturn(
          TrackingItemModel(
            id: 'item_02',
            title: 'Second',
            category: AppConstants.categoryQualityTech,
            description: 'Desc 2',
            sortOrder: 2,
            createdAt: now,
            updatedAt: now,
          ).toMap(),
        );

        when(() => doc1.id).thenReturn('item_01');
        when(() => doc1.data()).thenReturn(
          TrackingItemModel(
            id: 'item_01',
            title: 'First',
            category: AppConstants.categoryQualityTech,
            description: 'Desc 1',
            sortOrder: 1,
            createdAt: now,
            updatedAt: now,
          ).toMap(),
        );

        when(() => snapshot.docs).thenReturn([doc2, doc1]);
        when(
          () => trackingItemsCollection.snapshots(),
        ).thenAnswer((_) => Stream.value(snapshot));

        final items = await service.watchTrackingItems(uid).first;

        expect(items.map((e) => e.id).toList(), ['item_01', 'item_02']);
      },
    );

    test(
      'watchLogsInRange queries date range and sorts client-side by date',
      () async {
        final q1 = MockQuery();
        final q2 = MockQuery();
        final snapshot = MockQuerySnapshot();
        final docLate = MockQueryDocumentSnapshot();
        final docEarly = MockQueryDocumentSnapshot();

        when(
          () => logsCollection.where(
            'date',
            isGreaterThanOrEqualTo: '2026-12-14',
          ),
        ).thenReturn(q1);
        when(
          () => q1.where('date', isLessThanOrEqualTo: '2026-12-18'),
        ).thenReturn(q2);
        when(() => q2.snapshots()).thenAnswer((_) => Stream.value(snapshot));

        when(() => docLate.id).thenReturn('item_01_2026-12-18');
        when(() => docLate.data()).thenReturn(
          DailyUpdateLogModel(
            id: 'item_01_2026-12-18',
            itemId: 'item_01',
            date: '2026-12-18',
            status: TrafficLightStatus.green,
            note: 'Done',
            createdAt: now,
            updatedAt: now,
          ).toMap(),
        );

        when(() => docEarly.id).thenReturn('item_01_2026-12-15');
        when(() => docEarly.data()).thenReturn(
          DailyUpdateLogModel(
            id: 'item_01_2026-12-15',
            itemId: 'item_01',
            date: '2026-12-15',
            status: TrafficLightStatus.green,
            note: 'Done earlier',
            createdAt: now,
            updatedAt: now,
          ).toMap(),
        );

        when(() => snapshot.docs).thenReturn([docLate, docEarly]);

        final logs = await service
            .watchLogsInRange(uid, '2026-12-14', '2026-12-18')
            .first;

        expect(logs.map((e) => e.date).toList(), ['2026-12-15', '2026-12-18']);
      },
    );

    test(
      'watchScheduleConfig returns default ScheduleConfigModel when doc missing',
      () async {
        final configDoc = MockDocumentReference();
        final docSnapshot = MockDocumentSnapshot();

        when(
          () => scheduleConfigsCollection.doc('default'),
        ).thenReturn(configDoc);
        when(
          () => configDoc.snapshots(),
        ).thenAnswer((_) => Stream.value(docSnapshot));
        when(() => docSnapshot.exists).thenReturn(false);

        final config = await service.watchScheduleConfig(uid).first;

        expect(config.id, 'default');
        expect(config.workingDays, AppConstants.defaultWorkingDays);
        expect(config.morningReminderTime, '09:00');
      },
    );

    test(
      'watchScheduleConfig parses stored ScheduleConfigModel when doc exists',
      () async {
        final configDoc = MockDocumentReference();
        final docSnapshot = MockDocumentSnapshot();

        when(
          () => scheduleConfigsCollection.doc('default'),
        ).thenReturn(configDoc);
        when(
          () => configDoc.snapshots(),
        ).thenAnswer((_) => Stream.value(docSnapshot));
        when(() => docSnapshot.exists).thenReturn(true);
        when(() => docSnapshot.id).thenReturn('default');
        when(() => docSnapshot.data()).thenReturn(
          const ScheduleConfigModel(
            morningReminderTime: '08:30',
            telegramEnabled: true,
          ).toMap(),
        );

        final config = await service.watchScheduleConfig(uid).first;

        expect(config.morningReminderTime, '08:30');
        expect(config.telegramEnabled, isTrue);
      },
    );
  });
}
