import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perc/app.dart';
import 'package:perc/models/article.dart';
import 'package:perc/services/article_service.dart';
import 'package:perc/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _user = {
  'id': 1,
  'name': 'Loki',
  'email': 'loki@example.com',
  'avatar_url': null,
  'auth_provider': 'demo',
  'is_admin': false,
  'created_at': '2026-07-12T00:00:00',
};

Map<String, dynamic> _article({
  int id = 1,
  String type = 'guide',
  String title = 'Limgrave Barat: Awal Perjalanan',
  int? nextId = 2,
}) => {
  'id': id,
  'type': type,
  'game_title': 'ELDEN RING',
  'category_label': type == 'guide' ? 'BAB 1' : 'REVIEW',
  'title': title,
  'subtitle': 'Panduan awal perjalanan.',
  'cover_image': 'https://example.com/cover.jpg',
  'author_name': 'WGH',
  'callout_text': type == 'guide' ? 'Beli Crafting Kit.' : null,
  'content': '## Mulai\nIkuti jalur menuju gereja.',
  'review_score': type == 'review' ? 10 : null,
  'verdict_label': type == 'review' ? 'MASTERPIECE' : null,
  'verdict_summary': type == 'review' ? 'Review ringkas.' : null,
  'platform_tag': type == 'review' ? 'PC · PS5' : null,
  'next_article_id': nextId,
  'created_at': '2026-07-12T00:00:00',
  'updated_at': '2026-07-12T00:00:00',
  'is_bookmarked': false,
  if (id == 1) 'next_article': {'id': 2, 'title': 'Artikel berikutnya'},
  if (id == 1) 'comment_count': 1,
};

Future<AuthService> _auth(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final auth = AuthService(client: client);
  await auth.initialize();
  return auth;
}

http.Response _json(Object body, {int statusCode = 200}) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: const {'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Article maps API response fields and detail metadata', () {
    final article = Article.fromJson(_article());

    expect(article.gameTitle, 'ELDEN RING');
    expect(article.type, 'guide');
    expect(article.calloutText, 'Beli Crafting Kit.');
    expect(article.nextArticleId, 2);
    expect(article.nextArticle?.title, 'Artikel berikutnya');
    expect(article.commentCount, 1);
    expect(article.isBookmarked, isFalse);
  });

  test(
    'AuthService persists JWT/profile and sends bearer token to /auth/me',
    () async {
      late String? authorization;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/demo')) {
          return _json({'access_token': 'demo-token', 'user': _user});
        }
        if (request.url.path.endsWith('/auth/me')) {
          authorization = request.headers['authorization'];
          return _json(_user);
        }
        return _json({'detail': 'not found'}, statusCode: 404);
      });
      final auth = await _auth(client);

      await auth.loginDemo();
      expect(auth.accessToken, 'demo-token');
      expect(auth.currentUser?.email, 'loki@example.com');
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('access_token'), 'demo-token');
      expect(
        preferences.getString('current_user'),
        contains('loki@example.com'),
      );

      await auth.fetchCurrentUser();
      expect(authorization, 'Bearer demo-token');
    },
  );

  test('ArticleService calls filter, bookmark and comment endpoints', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/auth/demo')) {
        return _json({'access_token': 'demo-token', 'user': _user});
      }
      if (request.url.path.endsWith('/articles/1/bookmark')) {
        return _json({'bookmarked': true});
      }
      if (request.url.path.endsWith('/articles/1/comments') &&
          request.method == 'POST') {
        return _json({
          'id': 3,
          'article_id': 1,
          'user_id': 1,
          'user_name': 'Loki',
          'user_initials': 'L',
          'avatar_url': null,
          'body': 'Helpful',
          'created_at': '2026-07-12T00:00:00',
        });
      }
      if (request.url.path.endsWith('/articles/1/comments')) {
        return _json([
          {
            'id': 1,
            'article_id': 1,
            'user_id': 1,
            'user_name': 'Loki',
            'user_initials': 'L',
            'avatar_url': null,
            'body': 'Nice guide',
            'created_at': '2026-07-12T00:00:00',
          },
        ]);
      }
      if (request.url.path.endsWith('/me/bookmarks')) {
        return _json([_article()]);
      }
      if (request.url.path.endsWith('/articles/1')) {
        return _json(_article());
      }
      if (request.url.path.endsWith('/articles')) return _json([_article()]);
      return _json({'detail': 'not found'}, statusCode: 404);
    });
    final auth = await _auth(client);
    await auth.loginDemo();
    final service = ArticleService(auth, client: client);

    final articles = await service.getArticles(
      type: 'guide',
      search: 'dark souls',
    );
    expect(articles.single.title, 'Limgrave Barat: Awal Perjalanan');
    expect(requests.last.url.queryParameters, {
      'type': 'guide',
      'search': 'dark souls',
    });
    expect(requests.last.headers['authorization'], 'Bearer demo-token');

    expect((await service.getArticleDetail(1)).nextArticle?.id, 2);
    expect((await service.getMyBookmarks()).single.isBookmarked, isFalse);
    expect(await service.toggleBookmark(1), isTrue);
    expect((await service.getComments(1)).single.body, 'Nice guide');
    expect((await service.postComment(1, 'Helpful')).body, 'Helpful');
  });

  testWidgets('guest sees articles returned by the API', (tester) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/articles')) {
        return _json([_article()]);
      }
      return _json({'detail': 'not found'}, statusCode: 404);
    });
    final auth = await _auth(client);
    final articleService = ArticleService(auth, client: client);

    await tester.pumpWidget(
      WghApp(authService: auth, articleService: articleService),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('stayLoggedOut')));
    await tester.pumpAndSettle();

    expect(find.text('Your next adventure.'), findsOneWidget);
    expect(find.text('Limgrave Barat: Awal Perjalanan'), findsOneWidget);
  });

  testWidgets('article cards open API detail and UP NEXT target', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/articles/1/comments')) {
        return _json([
          {
            'id': 1,
            'article_id': 1,
            'user_id': 1,
            'user_name': 'Loki',
            'user_initials': 'L',
            'avatar_url': null,
            'body': 'Helpful tip.',
            'created_at': '2026-07-12T00:00:00',
          },
        ]);
      }
      if (request.url.path.endsWith('/articles/2/comments')) return _json([]);
      if (request.url.path.endsWith('/articles/1')) {
        return _json(_article());
      }
      if (request.url.path.endsWith('/articles/2')) {
        return _json(
          _article(id: 2, title: 'Artikel berikutnya', nextId: null),
        );
      }
      if (request.url.path.endsWith('/articles')) return _json([_article()]);
      return _json({'detail': 'not found'}, statusCode: 404);
    });
    final auth = await _auth(client);
    final articleService = ArticleService(auth, client: client);

    await tester.pumpWidget(
      WghApp(authService: auth, articleService: articleService),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('stayLoggedOut')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('openArticle-1')));
    await tester.pumpAndSettle();

    expect(find.text('Limgrave Barat: Awal Perjalanan'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Mulai'),
      find.byType(ListView).last,
      const Offset(0, -350),
    );
    expect(find.text('Mulai'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Beli Crafting Kit.'),
      find.byType(ListView).last,
      const Offset(0, -350),
    );
    expect(find.text('Beli Crafting Kit.'), findsOneWidget);
    await tester.dragUntilVisible(
      find.byKey(const Key('nextArticle')),
      find.byType(ListView).last,
      const Offset(0, -350),
    );
    expect(find.text('UP NEXT'), findsOneWidget);
    await tester.tap(find.byKey(const Key('nextArticle')));
    await tester.pumpAndSettle();
    expect(find.text('Artikel berikutnya'), findsOneWidget);
  });
}
