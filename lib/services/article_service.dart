import '../models/article.dart';
import '../models/comment.dart';
import 'auth_service.dart';
import 'graphql_service.dart';

class ArticleService {
  ArticleService(AuthService auth, {GraphQLService? graphqlService})
    : _graphql = graphqlService ?? GraphQLService(auth);

  final GraphQLService _graphql;

  static const _articleFields = '''
    id title slug type section gameTitle summary content coverImageUrl calloutTip
    reviewScore verdict nextArticleId createdAt isBookmarked
    nextArticle { id title }
    comments { id parentId articleId userId username userInitials avatarUrl body createdAt }
  ''';

  Future<List<Article>> getArticles({String? type, String? search}) async {
    const query = r'''
      query Articles($type: String, $search: String) {
        articles(type: $type, search: $search) {
          id title slug type section gameTitle summary content coverImageUrl calloutTip
          reviewScore verdict nextArticleId createdAt isBookmarked
        }
      }
    ''';
    final data = await _graphql.execute(
      query,
      variables: {
        'type': type ?? 'latest',
        'search': search?.trim().isEmpty ?? true ? null : search!.trim(),
      },
    );
    return (data['articles'] as List<dynamic>)
        .map((item) => Article.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Article> getArticleDetail(int id) async {
    final data = await _graphql.execute(
      '''
      query Article(\$id: Int!) {
        article(id: \$id) { $_articleFields }
      }
    ''',
      variables: {'id': id},
    );
    final article = data['article'];
    if (article == null) throw ApiException('Artikel tidak ditemukan.');
    return Article.fromJson(article as Map<String, dynamic>);
  }

  Future<bool> toggleBookmark(int articleId) async {
    final data = await _graphql.execute(
      r'''
        mutation ToggleBookmark($articleId: Int!) {
          toggleBookmark(articleId: $articleId)
        }
      ''',
      variables: {'articleId': articleId},
    );
    return data['toggleBookmark'] as bool;
  }

  Future<List<Article>> getMyBookmarks() async {
    final data = await _graphql.execute('''
      query MyBookmarks {
        myBookmarks { $_articleFields }
      }
    ''');
    return (data['myBookmarks'] as List<dynamic>)
        .map((item) => Article.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<Comment>> getComments(int articleId) async =>
      (await getArticleDetail(articleId)).comments;

  Future<Comment> postComment(
    int articleId,
    String body, {
    int? parentId,
  }) async {
    final data = await _graphql.execute(
      r'''
        mutation AddComment($articleId: Int!, $body: String!, $parentId: Int) {
          addComment(articleId: $articleId, body: $body, parentId: $parentId) {
            id parentId articleId userId username userInitials avatarUrl body createdAt
          }
        }
      ''',
      variables: {'articleId': articleId, 'body': body, 'parentId': parentId},
    );
    return Comment.fromJson(data['addComment'] as Map<String, dynamic>);
  }

  Future<void> deleteComment(int commentId) async {
    await _graphql.execute(
      r'''
        mutation DeleteComment($commentId: Int!) {
          deleteComment(commentId: $commentId)
        }
      ''',
      variables: {'commentId': commentId},
    );
  }
}
