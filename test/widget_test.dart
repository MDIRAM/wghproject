import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perc/app.dart';
import 'package:perc/models/article.dart';
import 'package:perc/models/user.dart';
import 'package:perc/screens/article_screen.dart';
import 'package:perc/screens/comments_screen.dart';
import 'package:perc/screens/home_screen.dart';
import 'package:perc/screens/profile_screen.dart';
import 'package:perc/screens/search_screen.dart';
import 'package:perc/services/article_service.dart';
import 'package:perc/services/auth_service.dart';
import 'package:perc/services/graphql_service.dart';
import 'package:perc/widgets/article_card.dart';
import 'package:perc/widgets/article_feed.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _user = {
  'id': 1,
  'username': 'google-user',
  'email': 'google-user@example.com',
  'avatar_url': null,
  'created_at': '2026-07-12T00:00:00',
};

Map<String, dynamic> _article({
  int id = 1,
  String type = 'guide',
  String section = 'games',
  String title = 'Limgrave Barat: Awal Perjalanan',
}) => {
  'id': id,
  'title': title,
  'slug': 'limgrave-barat',
  'type': type,
  'section': section,
  'gameTitle': 'Elden Ring',
  'summary': 'Panduan awal perjalanan.',
  'content': '## Mulai\nIkuti jalur menuju gereja.',
  'coverImageUrl': '/uploads/cover.jpg',
  'calloutTip': type == 'guide' ? 'Beli Crafting Kit.' : null,
  'reviewScore': type == 'review' ? 9.5 : null,
  'verdict': type == 'review' ? 'EXCELLENT' : null,
  'nextArticleId': 2,
  'createdAt': '2026-07-12T00:00:00',
  'isBookmarked': false,
  'nextArticle': {'id': 2, 'title': 'Artikel berikutnya'},
  'comments': [
    {
      'id': 1,
      'articleId': 1,
      'userId': 1,
      'username': 'loki',
      'userInitials': 'L',
      'avatarUrl': null,
      'body': 'Nice guide',
      'createdAt': '2026-07-12T00:00:00',
    },
  ],
};

Map<String, dynamic> _graphql(Object data) => {'data': data};

http.Response _json(Object body, {int statusCode = 200}) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: const {'content-type': 'application/json'},
);

Future<AuthService> _auth(http.Client client) async {
  SharedPreferences.setMockInitialValues({});
  final auth = AuthService(client: client);
  await auth.initialize();
  return auth;
}

class _NoCredentialAuthService extends AuthService {
  _NoCredentialAuthService({required http.Client client})
    : super(client: client);

  @override
  Future<User> signInWithGoogle() async {
    throw const GoogleSignInException(
      code: GoogleSignInExceptionCode.unknownError,
      description: 'No credential available: No credentials available',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Article parses GraphQL fields and optional guide/review data', () {
    final guide = Article.fromJson(_article());
    final review = Article.fromJson(_article(type: 'review'));

    expect(guide.gameTitle, 'Elden Ring');
    expect(guide.section, 'games');
    expect(guide.calloutTip, 'Beli Crafting Kit.');
    expect(guide.nextArticle?.title, 'Artikel berikutnya');
    expect(guide.comments.single.body, 'Nice guide');
    expect(review.reviewScore, 9.5);
    expect(review.verdict, 'EXCELLENT');
  });

  testWidgets('Article card uses a 16:9 cover frame', (tester) async {
    final article = Article.fromJson(_article());

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ArticleCard(article: article, onTap: () {}),
        ),
      ),
    );

    final imageFrame = tester.widget<AspectRatio>(
      find.descendant(
        of: find.byKey(const Key('openArticle-1')),
        matching: find.byType(AspectRatio),
      ),
    );
    expect(imageFrame.aspectRatio, 16 / 9);
  });

  testWidgets('Article detail displays the full original cover image', (
    tester,
  ) async {
    final client = MockClient((_) async {
      return _json(_graphql({'article': _article(type: 'review')}));
    });
    final auth = await _auth(client);
    final articleService = ArticleService(
      auth,
      graphqlService: GraphQLService(auth, client: client),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ArticleScreen(
          articleId: 1,
          articleService: articleService,
          authService: auth,
          onRequireLogin: () async {},
          onOpenArticle: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    final coverImage = tester.widget<Image>(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is NetworkImage,
      ),
    );
    expect(coverImage.fit, BoxFit.contain);
    expect(coverImage.height, isNull);
  });

  test(
    'AuthService exchanges a Google ID token and persists the session',
    () async {
      late String? authorization;
      late String? submittedIdToken;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/google')) {
          submittedIdToken =
              (jsonDecode(request.body) as Map<String, dynamic>)['id_token']
                  as String;
          return _json({'access_token': 'session-token', 'user': _user});
        }
        authorization = request.headers['authorization'];
        return _json(_graphql({'articles': <Object>[]}));
      });
      final auth = await _auth(client);

      await auth.loginWithGoogleIdToken('signed-google-id-token');
      expect(submittedIdToken, 'signed-google-id-token');
      expect(auth.accessToken, 'session-token');
      expect(auth.currentUser?.username, 'google-user');
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('access_token'), 'session-token');
      expect(preferences.getString('current_user'), contains('google-user'));

      await GraphQLService(auth, client: client).execute('{ articles { id } }');
      expect(authorization, 'Bearer session-token');
    },
  );

  test('AuthService loads Google configuration from backend when no build define is set', () async {
    var configRequests = 0;
    final client = MockClient((request) async {
      configRequests++;
      expect(request.method, 'GET');
      expect(request.url.path, '/api/v1/auth/google-config');
      return _json({'server_client_id': 'web-client-id'});
    });
    final auth = await _auth(client);

    try {
      await auth.signInWithGoogle();
    } catch (_) {
      // The native Google sign-in plugin is unavailable in widget tests.
    }

    expect(configRequests, 1);
  });

  test(
    'ArticleService sends GraphQL queries and bookmark/comment mutations',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/google')) {
          return _json({'access_token': 'session-token', 'user': _user});
        }
        final query =
            (jsonDecode(request.body) as Map<String, dynamic>)['query']
                as String;
        if (query.contains('toggleBookmark')) {
          return _json(_graphql({'toggleBookmark': true}));
        }
        if (query.contains('addComment')) {
          return _json(
            _graphql({
              'addComment': (_article()['comments'] as List<Object>).single,
            }),
          );
        }
        if (query.contains('deleteComment')) {
          return _json(_graphql({'deleteComment': true}));
        }
        if (query.contains('myBookmarks')) {
          return _json(
            _graphql({
              'myBookmarks': [_article()],
            }),
          );
        }
        if (query.contains('article(id:')) {
          return _json(_graphql({'article': _article()}));
        }
        return _json(
          _graphql({
            'articles': [_article()],
          }),
        );
      });
      final auth = await _auth(client);
      await auth.loginWithGoogleIdToken('signed-google-id-token');
      final service = ArticleService(
        auth,
        graphqlService: GraphQLService(auth, client: client),
      );

      expect(
        (await service.getArticles(
          type: 'latest',
          search: 'elden ring',
        )).single.title,
        'Limgrave Barat: Awal Perjalanan',
      );
      expect((await service.getArticleDetail(1)).nextArticleId, 2);
      expect((await service.getMyBookmarks()).single.id, 1);
      expect(await service.toggleBookmark(1), isTrue);
      expect((await service.getComments(1)).single.body, 'Nice guide');
      expect((await service.postComment(1, 'Helpful')).body, 'Nice guide');
      await service.deleteComment(1);

      final listRequest = requests.firstWhere(
        (request) =>
            request.url.path.endsWith('/graphql') &&
            (jsonDecode(request.body) as Map<String, dynamic>)['query']
                .toString()
                .contains('query Articles'),
      );
      final variables =
          (jsonDecode(listRequest.body) as Map<String, dynamic>)['variables']
              as Map<String, dynamic>;
      expect(variables, {'type': 'latest', 'search': 'elden ring'});
      expect(listRequest.headers['authorization'], 'Bearer session-token');
    },
  );

  test(
    'GraphQL clears an expired session and retries public queries as guest',
    () async {
      final requestAuthorizations = <String?>[];
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/auth/google')) {
          return _json({'access_token': 'session-token', 'user': _user});
        }
        requestAuthorizations.add(request.headers['authorization']);
        if (request.headers.containsKey('authorization')) {
          return _json({
            'detail': 'Token tidak valid atau sudah kedaluwarsa.',
          }, statusCode: 401);
        }
        return _json(_graphql({'articles': <Object>[]}));
      });
      final auth = await _auth(client);
      await auth.loginWithGoogleIdToken('signed-google-id-token');
      final service = GraphQLService(auth, client: client);
      var sessionChanges = 0;
      auth.addListener(() => sessionChanges++);

      final result = await service.execute('query { articles { id } }');

      expect(result['articles'], isEmpty);
      expect(requestAuthorizations, ['Bearer session-token', null]);
      expect(auth.isAuthenticated, isFalse);
      expect(sessionChanges, 1);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('access_token'), isNull);
      expect(preferences.getString('current_user'), isNull);
    },
  );

  testWidgets('Home feed exposes separate game and movie filters', (
    tester,
  ) async {
    final feedTypes = <String>[];
    final client = MockClient((request) async {
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      final variables = payload['variables'] as Map<String, dynamic>;
      feedTypes.add(variables['type'] as String);
      return _json(_graphql({'articles': <Object>[]}));
    });
    final auth = await _auth(client);
    final articleService = ArticleService(
      auth,
      graphqlService: GraphQLService(auth, client: client),
    );
    var selectedFeed = HomeFeed.games;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => HomeScreen(
            articleService: articleService,
            selectedFeed: selectedFeed,
            onFeedSelected: (feed) => setState(() => selectedFeed = feed),
            onOpenArticle: (_) {},
            onOpenSettings: () {},
            onSelectTab: (_) {},
            selectedTab: 0,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('GAMES'), findsOneWidget);
    expect(feedTypes, contains('games'));

    await tester.tap(find.text('GAME REVIEWS'));
    await tester.pumpAndSettle();
    expect(feedTypes, contains('game_reviews'));

    await tester.tap(find.text('MOVIES'));
    await tester.pumpAndSettle();
    expect(feedTypes, contains('movies'));
  });

  testWidgets('Search landing allows a user-entered article search', (
    tester,
  ) async {
    final searches = <String?>[];
    final client = MockClient((request) async {
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      final variables = payload['variables'] as Map<String, dynamic>;
      searches.add(variables['search'] as String?);
      return _json(_graphql({'articles': <Object>[]}));
    });
    final auth = await _auth(client);
    final articleService = ArticleService(
      auth,
      graphqlService: GraphQLService(auth, client: client),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SearchScreen(
          articleService: articleService,
          onOpenArticle: (_) {},
          onSelectTab: (_) {},
          selectedTab: 1,
        ),
      ),
    );

    expect(find.text('Find your next favorite read'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('searchField')), 'Sekiro');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(searches, contains('Sekiro'));
  });

  testWidgets('Article feed refresh does not return a Future from setState', (
    tester,
  ) async {
    var articleRequests = 0;
    final client = MockClient((request) async {
      articleRequests++;
      return _json(_graphql({'articles': <Object>[]}));
    });
    final auth = await _auth(client);
    final articleService = ArticleService(
      auth,
      graphqlService: GraphQLService(auth, client: client),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ArticleFeed(service: articleService, onOpenArticle: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(articleRequests, 1);

    await tester.drag(find.byType(ListView), const Offset(0, 350));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(articleRequests, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile refreshes bookmarks without an async setState error', (
    tester,
  ) async {
    var bookmarkRequests = 0;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/google')) {
        return _json({'access_token': 'session-token', 'user': _user});
      }
      final query =
          (jsonDecode(request.body) as Map<String, dynamic>)['query'] as String;
      if (query.contains('myBookmarks')) {
        bookmarkRequests++;
        return _json(
          _graphql({
            'myBookmarks': [_article()],
          }),
        );
      }
      return _json(_graphql({'articles': <Object>[]}));
    });
    final auth = await _auth(client);
    await auth.loginWithGoogleIdToken('signed-google-id-token');
    final articleService = ArticleService(
      auth,
      graphqlService: GraphQLService(auth, client: client),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProfileScreen(
          user: auth.currentUser,
          articleService: articleService,
          refreshVersion: 0,
          onSignIn: () {},
          onOpenArticle: (_) {},
          onOpenSettings: () {},
          onSelectTab: (_) {},
          selectedTab: 2,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(bookmarkRequests, 1);
    await tester.ensureVisible(find.text('Refresh saved articles'));
    await tester.pumpAndSettle();
    expect(find.text('Refresh saved articles'), findsOneWidget);

    await tester.tap(find.text('Refresh saved articles'));
    await tester.pumpAndSettle();

    expect(bookmarkRequests, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Comments show author and readable comment text', (tester) async {
    final client = MockClient((request) async {
      return _json(_graphql({'article': _article()}));
    });
    final auth = await _auth(client);
    final articleService = ArticleService(
      auth,
      graphqlService: GraphQLService(auth, client: client),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CommentsScreen(
          articleId: 1,
          articleService: articleService,
          authService: auth,
          onRequireLogin: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Nice guide'));
    await tester.pumpAndSettle();

    expect(find.text('loki'), findsOneWidget);
    expect(find.text('Nice guide'), findsOneWidget);
    expect(find.text('Percakapan'), findsOneWidget);
    expect(find.text('1 komentar'), findsOneWidget);
    expect(find.text('Balas'), findsOneWidget);
    expect(find.byKey(const Key('commentActions-1')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Replies expand under their parent and can be collapsed', (
    tester,
  ) async {
    final article = _article();
    final comments = article['comments'] as List;
    comments.add({
      ...comments.first as Map<String, dynamic>,
      'id': 2,
      'parentId': 1,
      'body': 'Setuju',
    });
    final client = MockClient(
      (request) async => _json(_graphql({'article': article})),
    );
    final auth = await _auth(client);
    await tester.pumpWidget(
      MaterialApp(
        home: CommentsScreen(
          articleId: 1,
          articleService: ArticleService(
            auth,
            graphqlService: GraphQLService(auth, client: client),
          ),
          authService: auth,
          onRequireLogin: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Setuju'), findsNothing);
    await tester.ensureVisible(find.text('Lihat 1 balasan'));
    await tester.tap(find.text('Lihat 1 balasan'));
    await tester.pumpAndSettle();
    expect(find.text('Setuju'), findsOneWidget);
    await tester.tap(find.text('Sembunyikan balasan'));
    await tester.pumpAndSettle();
    expect(find.text('Setuju'), findsNothing);
  });

  testWidgets('A user can delete their own comment from the conversation', (
    tester,
  ) async {
    var commentExists = true;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/google')) {
        return _json({'access_token': 'session-token', 'user': _user});
      }

      final query =
          (jsonDecode(request.body) as Map<String, dynamic>)['query'] as String;
      if (query.contains('deleteComment')) {
        commentExists = false;
        return _json(_graphql({'deleteComment': true}));
      }
      if (query.contains('article(id:')) {
        final article = _article();
        article['comments'] = commentExists
            ? _article()['comments']
            : <Object>[];
        return _json(_graphql({'article': article}));
      }
      return _json(_graphql({'articles': <Object>[]}));
    });
    final auth = await _auth(client);
    await auth.loginWithGoogleIdToken('signed-google-id-token');
    final articleService = ArticleService(
      auth,
      graphqlService: GraphQLService(auth, client: client),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CommentsScreen(
          articleId: 1,
          articleService: articleService,
          authService: auth,
          onRequireLogin: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('commentActions-1')));
    await tester.tap(find.byKey(const Key('commentActions-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus komentar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(commentExists, isFalse);
    expect(find.text('Belum ada komentar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Google credential errors show actionable guidance', (
    tester,
  ) async {
    final client = MockClient((request) async {
      return _json(_graphql({'articles': <Object>[]}));
    });
    final auth = _NoCredentialAuthService(client: client);
    final articleService = ArticleService(
      auth,
      graphqlService: GraphQLService(auth, client: client),
    );

    await tester.pumpWidget(
      WghApp(authService: auth, articleService: articleService),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('googleLoginButton')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Pastikan akun Google sudah ditambahkan'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
