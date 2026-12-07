import 'package:flutter/material.dart';

import '../core/api_config.dart';
import '../models/article.dart';
import '../theme/app_theme.dart';

class ArticleCard extends StatelessWidget {
  const ArticleCard({super.key, required this.article, required this.onTap});

  final Article article;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      key: Key('openArticle-${article.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppTheme.raisedFor(context),
          border: Border.all(color: AppTheme.borderFor(context)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 166,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    ApiConfig.resolveImageUrl(article.coverImage),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Image.asset(
                      article.type == 'review'
                          ? 'assets/images/sekiro_review.png'
                          : 'assets/images/elden_ring_guide.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                  if (article.reviewScore != null)
                    Positioned(
                      top: 11,
                      right: 11,
                      child: Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: dark ? AppTheme.darkBlue : AppTheme.blue,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Text(
                          '${article.reviewScore}',
                          style: TextStyle(
                            color: dark ? AppTheme.darkSurface : Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 15, 15, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${article.gameTitle} · ${article.categoryLabel}',
                    style: TextStyle(
                      color: dark ? AppTheme.darkBlue : AppTheme.blue,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    article.title,
                    style: TextStyle(
                      color: AppTheme.inkFor(context),
                      fontSize: 20,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  if (article.subtitle?.isNotEmpty ?? false) ...[
                    const SizedBox(height: 8),
                    Text(
                      article.subtitle!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.mutedFor(context),
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 9),
                  Text(
                    'Oleh ${article.authorName} · ${article.updatedAt.toLocal().toString().substring(0, 10)}',
                    style: TextStyle(
                      color: AppTheme.mutedFor(context),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
