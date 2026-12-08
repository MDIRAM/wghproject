import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:perc/models/article.dart';
import 'package:perc/services/article_service.dart';
import 'package:perc/services/auth_service.dart';
import 'package:perc/services/graphql_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _user = {
  'id': 1,
  'username': 'loki',
  'email': 'loki@example.com',
  'avatar_url': null,
  'created_at': '2026-07-12T00:00:00',
};

Map<String, dynamic> _article({
  int id = 1,
  String type = 'guide',
  String title = 'Limgrave Barat: Awal Perjalanan',
}) => {
  'id': id,
  'title': title,
  'slug': 'limgrave-barat',
  'type': type,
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Article parses GraphQL fields and optional guide/review data', () {
    final guide = Article.fromJson(_article());
    final review = Article.fromJson(_article(type: 'review'));

    expect(guide.gameTitle, 'Elden Ring');
    expect(guide.calloutTip, 'Beli Crafting Kit.');
    expect(guide.nextArticle?.title, 'Artikel berikutnya');
    expect(guide.comments.single.body, 'Nice guide');
    expect(review.reviewScore, 9.5);
    expect(review.verdict, 'EXCELLENT');
  });

  test('AuthService persists demo login response and bearer token', () async {
    late String? authorization;
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/auth/demo-login')) {
        return _json({'access_token': 'demo-token', 'user': _user});
      }
      authorization = request.headers['authorization'];
      return _json(_graphql({'articles': <Object>[]}));
    });
    final auth = await _auth(client);

    await auth.loginDemo();
    expect(auth.accessToken, 'demo-token');
    expect(auth.currentUser?.username, 'loki');
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('access_token'), 'demo-token');
    expect(preferences.getString('current_user'), contains('loki'));

    await GraphQLService(auth, client: client).execute('{ articles { id } }');
    expect(authorization, 'Bearer demo-token');
  });

  test(
    'ArticleService sends GraphQL queries and bookmark/comment mutations',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path.endsWith('/auth/demo-login')) {
          return _json({'access_token': 'demo-token', 'user': _user});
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
      await auth.loginDemo();
      final service = ArticleService(
        auth,
        graphqlService: GraphQLService(auth, client: client),
      );

      expect(
        (await service.getArticles(
          type: 'guide',
          search: 'elden ring',
        )).single.title,
        'Limgrave Barat: Awal Perjalanan',
      );
      expect((await service.getArticleDetail(1)).nextArticleId, 2);
      expect((await service.getMyBookmarks()).single.id, 1);
      expect(await service.toggleBookmark(1), isTrue);
      expect((await service.getComments(1)).single.body, 'Nice guide');
      expect((await service.postComment(1, 'Helpful')).body, 'Nice guide');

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
      expect(variables, {'type': 'guide', 'search': 'elden ring'});
      expect(listRequest.headers['authorization'], 'Bearer demo-token');
    },
  );
}
