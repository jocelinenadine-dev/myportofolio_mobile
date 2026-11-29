import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myportofolio_mobile/main.dart';
import 'package:myportofolio_mobile/models/experience.dart';
import 'package:myportofolio_mobile/models/project.dart';
import 'package:myportofolio_mobile/screens/experience_form.dart';
import 'package:myportofolio_mobile/screens/experience_list_screen.dart';
import 'package:myportofolio_mobile/services/api_client.dart';
import 'package:myportofolio_mobile/services/auth_state.dart';
import 'package:provider/provider.dart';

Map<String, dynamic> _sampleExperienceJson({
  String id = 'exp-1',
  String title = 'Google Student Ambassador',
  String description =
      'Menjadi duta mahasiswa untuk ekosistem teknologi kampus.',
  String category = 'ambassador',
  String? thumbnail,
  String startedAt = '2026-08-01T00:00:00Z',
  String? endedAt,
  String period = 'Aug 2026 - Present',
  bool isOngoing = true,
  int starsCount = 3,
  bool isStarred = false,
}) {
  return <String, dynamic>{
    'id': id,
    'title': title,
    'description': description,
    'category': category,
    'thumbnail': thumbnail,
    'started_at': startedAt,
    'ended_at': endedAt,
    'period': period,
    'is_ongoing': isOngoing,
    'stars_count': starsCount,
    'is_starred': isStarred,
  };
}

void main() {
  test(
    'Project JSON serialization uses snake_case and excludes id on toJson',
    () {
      final json = <String, dynamic>{
        'id': '123e4567-e89b-12d3-a456-426614174000',
        'title': 'MyPortfolio Mobile',
        'description': 'Aplikasi portofolio mobile berbasis Flutter.',
        'tech_stack': 'Flutter, Django REST Framework',
        'project_url':
            'https://github.com/jocelinenadine-dev/myportofolio_mobile',
      };

      final project = Project.fromJson(json);
      expect(project.id, '123e4567-e89b-12d3-a456-426614174000');
      expect(project.title, 'MyPortfolio Mobile');
      expect(project.techStack, 'Flutter, Django REST Framework');
      expect(project.projectImageUrl, '');

      final encoded = project.toJson();
      expect(encoded.containsKey('id'), isFalse);
      expect(encoded['tech_stack'], 'Flutter, Django REST Framework');
      expect(
        encoded['project_url'],
        'https://github.com/jocelinenadine-dev/myportofolio_mobile',
      );
    },
  );

  test('Experience JSON serialization uses snake_case and omits server-only fields on toJson', () {
    final json = _sampleExperienceJson(
      id: 'exp-uuid-001',
      title: 'Chairperson of MPK',
      description: 'Memimpin musyawarah perwakilan kelas selama satu periode.',
      category: 'organization',
      endedAt: '2026-11-10T00:00:00Z',
      isOngoing: false,
      starsCount: 5,
      isStarred: true,
    );

    final experience = Experience.fromJson(json);
    expect(experience.id, 'exp-uuid-001');
    expect(experience.title, 'Chairperson of MPK');
    expect(experience.categoryDisplay, 'Organization');
    expect(experience.startedAt, '2026-08-01T00:00:00Z');
    expect(experience.endedAt, '2026-11-10T00:00:00Z');
    expect(experience.isOngoing, isFalse);
    expect(experience.starsCount, 5);
    expect(experience.isStarred, isTrue);

    final encoded = experience.toJson();
    expect(encoded['title'], 'Chairperson of MPK');
    expect(encoded['category'], 'organization');
    expect(encoded['ended_at'], '2026-11-10T00:00:00Z');
    expect(encoded.containsKey('thumbnail'), isFalse);
    expect(encoded.containsKey('id'), isFalse);
    expect(encoded.containsKey('started_at'), isFalse);
    expect(encoded.containsKey('period'), isFalse);
    expect(encoded.containsKey('is_ongoing'), isFalse);
    expect(encoded.containsKey('stars_count'), isFalse);
    expect(encoded.containsKey('is_starred'), isFalse);
  });

  test('ApiClient and AuthState handle login, getProjects, createProject, and logout', () async {
    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/v1/auth/token/' &&
          request.method == 'POST') {
        return http.Response(jsonEncode({'token': 'test-token-123'}), 200);
      }
      if (request.url.path == '/api/v1/projects/' && request.method == 'GET') {
        return http.Response(
          jsonEncode([
            {
              'id': 'proj-1',
              'title': 'Portfolio Web',
              'description': 'Personal web built with Django.',
              'tech_stack': 'Django, DRF',
              'project_url': 'https://example.com/portfolio',
              'project_image_url': '',
            },
          ]),
          200,
        );
      }
      if (request.url.path == '/api/v1/projects/' && request.method == 'POST') {
        expect(request.headers['Authorization'], 'Token test-token-123');
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'id': 'proj-2', ...payload}), 201);
      }
      if (request.url.path == '/api/v1/auth/logout/' &&
          request.method == 'POST') {
        expect(request.headers['Authorization'], 'Token test-token-123');
        return http.Response('', 204);
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(
      client: mockHttp,
      baseUrl: 'http://localhost:8000',
    );
    final authState = AuthState(apiClient);

    expect(authState.isLoggedIn, isFalse);
    await authState.login('joceline', 'secret');
    expect(authState.isLoggedIn, isTrue);
    expect(authState.token, 'test-token-123');

    final projects = await apiClient.getProjects();
    expect(projects, hasLength(1));
    expect(projects.first.title, 'Portfolio Web');

    final created = await apiClient.createProject(
      const Project(
        title: 'Mobile App',
        description: 'Flutter client',
        techStack: 'Flutter',
        projectUrl: 'https://example.com/mobile',
      ),
      token: authState.token!,
    );
    expect(created.id, 'proj-2');
    expect(created.title, 'Mobile App');

    await authState.logout();
    expect(authState.isLoggedIn, isFalse);
    expect(authState.token, isNull);
  });

  test('ApiClient handles Experience CRUD (GET, POST, PATCH, DELETE), star toggle, and ApiException', () async {
    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/v1/experiences/' &&
          request.method == 'GET') {
        final category = request.url.queryParameters['category'];
        final items = [
          _sampleExperienceJson(id: 'exp-1', category: 'ambassador'),
          _sampleExperienceJson(
            id: 'exp-2',
            title: 'Research Assistant',
            category: 'research',
          ),
        ];
        final filtered = category == null
            ? items
            : items.where((item) => item['category'] == category).toList();
        return http.Response(jsonEncode(filtered), 200);
      }

      if (request.url.path == '/api/v1/experiences/' &&
          request.method == 'POST') {
        if (request.headers['Authorization'] != 'Token valid-token') {
          return http.Response('{"detail":"Invalid token."}', 401);
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body.containsKey('id'), isFalse);
        return http.Response(
          jsonEncode(
            _sampleExperienceJson(
              id: 'exp-3',
              title: body['title'] as String,
              description: body['description'] as String,
              category: body['category'] as String,
            ),
          ),
          201,
        );
      }

      if (request.url.path == '/api/v1/experiences/exp-3/' &&
          request.method == 'PATCH') {
        expect(request.headers['Authorization'], 'Token valid-token');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(
            _sampleExperienceJson(
              id: 'exp-3',
              title: body['title'] as String,
              description: body['description'] as String,
              category: body['category'] as String,
            ),
          ),
          200,
        );
      }

      if (request.url.path == '/api/v1/experiences/exp-3/star/' &&
          request.method == 'POST') {
        expect(request.headers['Authorization'], 'Token valid-token');
        return http.Response(
          jsonEncode({'id': 'exp-3', 'is_starred': true, 'stars_count': 4}),
          200,
        );
      }

      if (request.url.path == '/api/v1/experiences/exp-3/' &&
          request.method == 'DELETE') {
        expect(request.headers['Authorization'], 'Token valid-token');
        return http.Response('', 204);
      }

      return http.Response('Server Error', 500);
    });

    final apiClient = ApiClient(
      client: mockHttp,
      baseUrl: 'http://localhost:8000',
    );

    final all = await apiClient.getExperiences();
    expect(all, hasLength(2));

    final researchOnly = await apiClient.getExperiences(category: 'research');
    expect(researchOnly, hasLength(1));
    expect(researchOnly.first.title, 'Research Assistant');

    final created = await apiClient.createExperience(
      const Experience(
        title: 'COMPFEST Committee',
        description: 'Mengelola operasional acara teknologi nasional.',
        category: 'committee',
      ),
      token: 'valid-token',
    );
    expect(created.id, 'exp-3');
    expect(created.title, 'COMPFEST Committee');

    final updated = await apiClient.updateExperience('exp-3', {
      'title': 'COMPFEST Lead Committee',
      'description': 'Memimpin operasional acara teknologi nasional.',
      'category': 'committee',
    }, token: 'valid-token');
    expect(updated.title, 'COMPFEST Lead Committee');

    final starResult = await apiClient.toggleExperienceStar(
      'exp-3',
      token: 'valid-token',
    );
    expect(starResult.isStarred, isTrue);
    expect(starResult.starsCount, 4);

    await apiClient.deleteExperience('exp-3', token: 'valid-token');

    expect(
      () => apiClient.createExperience(
        const Experience(
          title: 'Unauthorized',
          description: 'Harus gagal dengan status 401.',
          category: 'organization',
        ),
        token: 'expired-token',
      ),
      throwsA(
        isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
      ),
    );
  });

  testWidgets('MyPortfolio Mobile smoke, project list, and experience detail', (
    WidgetTester tester,
  ) async {
    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/v1/projects/' && request.method == 'GET') {
        return http.Response(
          jsonEncode([
            {
              'id': 'proj-1',
              'title': 'Portfolio Mobile',
              'description': 'Integrated with Django REST Framework.',
              'tech_stack': 'Flutter, DRF',
              'project_url': 'https://example.com/project',
              'project_image_url': '',
            },
          ]),
          200,
        );
      }
      if (request.url.path == '/api/v1/experiences/' &&
          request.method == 'GET') {
        return http.Response(
          jsonEncode([
            _sampleExperienceJson(
              id: 'exp-1',
              title: 'Google Student Ambassador',
              description: 'Menginisiasi workshop teknologi di Fasilkom UI.',
            ),
          ]),
          200,
        );
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(
      client: mockHttp,
      baseUrl: 'http://localhost:8000',
    );
    await tester.pumpWidget(MyApp(apiClient: apiClient));

    // Verifikasi halaman utama dan kartu identitas.
    expect(find.text('MyPortfolio'), findsOneWidget);
    expect(find.text('2506656835'), findsOneWidget);
    expect(find.text('Joceline Nadine Immanuella'), findsOneWidget);
    expect(find.text('PBP A'), findsOneWidget);

    // Membuka daftar proyek secara publik tanpa login.
    await tester.ensureVisible(find.text('Lihat Proyek'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Proyek'));
    await tester.pumpAndSettle();

    expect(find.text('Achievements: Projects'), findsOneWidget);
    expect(find.text('Portfolio Mobile'), findsOneWidget);

    await tester.tap(find.text('Portfolio Mobile'));
    await tester.pumpAndSettle();
    expect(find.text('Integrated with Django REST Framework.'), findsOneWidget);

    // Kembali ke ProjectListScreen lalu kembali ke Home lewat LeftDrawer.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Lihat Pengalaman'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat Pengalaman'));
    await tester.pumpAndSettle();

    expect(find.text('Portfolio: Experiences'), findsOneWidget);
    expect(find.text('Google Student Ambassador'), findsOneWidget);

    await tester.tap(find.text('Google Student Ambassador'));
    await tester.pumpAndSettle();
    expect(
      find.text('Menginisiasi workshop teknologi di Fasilkom UI.'),
      findsOneWidget,
    );
  });

  testWidgets('ExperienceListScreen handles error retry and empty state', (
    WidgetTester tester,
  ) async {
    var attempts = 0;
    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/v1/experiences/' &&
          request.method == 'GET') {
        attempts += 1;
        if (attempts == 1) {
          return http.Response('Service Unavailable', 503);
        }
        return http.Response(jsonEncode([]), 200);
      }
      return http.Response('Not Found', 404);
    });

    final apiClient = ApiClient(
      client: mockHttp,
      baseUrl: 'http://localhost:8000',
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: apiClient),
          ChangeNotifierProvider<AuthState>(
            create: (_) => AuthState(apiClient),
          ),
        ],
        child: const MaterialApp(home: ExperienceListScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Failed to load experiences'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('No experiences found.'), findsOneWidget);
  });

  testWidgets(
    'Unauthenticated Tambah Pengalaman redirects to LoginScreen, then allows POST',
    (WidgetTester tester) async {
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/v1/auth/token/' &&
            request.method == 'POST') {
          return http.Response(jsonEncode({'token': 'session-token-999'}), 200);
        }
        if (request.url.path == '/api/v1/experiences/' &&
            request.method == 'POST') {
          expect(request.headers['Authorization'], 'Token session-token-999');
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode(
              _sampleExperienceJson(
                id: 'exp-new',
                title: payload['title'] as String,
                description: payload['description'] as String,
                category: payload['category'] as String,
              ),
            ),
            201,
          );
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = ApiClient(
        client: mockHttp,
        baseUrl: 'http://localhost:8000',
      );
      await tester.pumpWidget(MyApp(apiClient: apiClient));

      // Menekan kartu Tambah Pengalaman saat belum login memicu LoginScreen.
      await tester.ensureVisible(find.text('Tambah Pengalaman'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah Pengalaman'));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke MyPortfolio'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Username'),
        'joceline',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Password'),
        'rahasia123',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
      await tester.pumpAndSettle();

      // Setelah login sukses, otomatis membuka ExperienceFormPage.
      expect(find.text('Add Experience Form'), findsOneWidget);

      // Menguji validasi kosong sebelum mengisi form.
      await tester.ensureVisible(find.text('Simpan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Judul pengalaman tidak boleh kosong!'), findsOneWidget);

      // Mengisi form valid dan mengirim POST.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Judul / Posisi Pengalaman'),
        'BEM Fasilkom UI',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Deskripsi Pengalaman'),
        'Mengkoordinasikan program kerja pengembangan mahasiswa.',
      );
      await tester.ensureVisible(find.text('Simpan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Pengalaman berhasil disimpan!'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'ExperienceFormPage clears AuthState and prompts re-login on HTTP 401',
    (WidgetTester tester) async {
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/v1/experiences/' &&
            request.method == 'POST') {
          return http.Response('{"detail":"Invalid token."}', 401);
        }
        if (request.url.path == '/api/v1/auth/logout/' &&
            request.method == 'POST') {
          return http.Response('{"detail":"Invalid token."}', 401);
        }
        return http.Response('Not Found', 404);
      });

      final apiClient = ApiClient(
        client: mockHttp,
        baseUrl: 'http://localhost:8000',
      );
      final authState = AuthState(apiClient, initialToken: 'stale-token');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ApiClient>.value(value: apiClient),
            ChangeNotifierProvider<AuthState>.value(value: authState),
          ],
          child: const MaterialApp(home: ExperienceFormPage()),
        ),
      );

      expect(authState.isLoggedIn, isTrue);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Judul / Posisi Pengalaman'),
        'Asisten Dosen PBP',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Deskripsi Pengalaman'),
        'Membantu pelaksanaan praktikum mingguan mahasiswa.',
      );
      await tester.ensureVisible(find.text('Simpan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      // Token dihapus dari AuthState dan pengguna diarahkan ke LoginScreen.
      expect(authState.isLoggedIn, isFalse);
      expect(authState.token, isNull);
      expect(find.text('Masuk ke MyPortfolio'), findsOneWidget);
    },
  );
}
