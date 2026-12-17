# Feed Ranking in SQL

Use the following steps to calculate a feed score for each eligible post. The weights are example values and should be tuned with user behavior data.

- **Select candidate posts.** Join posts to the accounts the current user follows. Exclude deleted posts and, if the feed is unseen-first, put unseen posts before seen posts.
- **Load relationship signals for the viewer and author.** Normalize each signal to a value from `0` to `1`: like frequency (`L`), comment frequency (`C`), share frequency (`S`), profile visits (`P`), and direct-message interactions (`D`).
- **Calculate relationship strength (`R`).** Use the normalized signals and the documented coefficients:

  ```sql
  0.30 * like_score
  + 0.25 * comment_score
  + 0.20 * share_score
  + 0.15 * profile_visit_score
  + 0.10 * direct_message_score
  ```

- **Normalize post engagement signals.** Compare likes and comments with the author's typical post performance, capped at `1`. Normalize shares and saves against chosen benchmarks, also capped at `1`. Protect divisions against zero with `NULLIF` or `GREATEST`.
- **Calculate engagement (`E`).** Combine the normalized post signals:

  ```sql
  0.20 * normalized_likes
  + 0.30 * normalized_comments
  + 0.30 * normalized_shares
  + 0.20 * normalized_saves
  ```

- **Calculate freshness (`F`).** Compute post age in hours, then apply exponential decay with a 24-hour half-life:

  ```sql
  POWER(2.0, -age_hours / 24.0)
  ```

- **Calculate interest relevance (`N`).** Compare post tags or topics with the viewer's interests. Normalize the match to `0`–`1` (for example, matching interests divided by the number of post topics).
- **Calculate the final score.** Combine the four normalized factors; weights sum to `1`:

  ```sql
  0.35 * relationship_score
  + 0.25 * engagement_score
  + 0.25 * freshness_score
  + 0.15 * relevance_score
  ```

- **Sort and limit the feed.** Order by unseen status first if required, then by final score descending, with `published_at DESC` as a tie-breaker. Return the requested page size, such as 20 posts.
- **Keep the calculation maintainable.** Use CTEs (or equivalent subqueries) to separate candidate selection, normalized signals, factor scores, and final ordering. Store the coefficients in one place so they can be tuned without changing multiple expressions.

## Example query shape

This outline assumes tables for posts, follows, viewer-author relationship signals, and viewer interests. Adapt table and column names to the application's schema.

```sql
WITH candidates AS (
  SELECT p.*,
         COALESCE(rs.like_score, 0) AS like_score,
         COALESCE(rs.comment_score, 0) AS comment_score,
         COALESCE(rs.share_score, 0) AS share_score,
         COALESCE(rs.profile_visit_score, 0) AS profile_visit_score,
         COALESCE(rs.direct_message_score, 0) AS direct_message_score,
         COALESCE(rs.normalized_likes, 0) AS normalized_likes,
         COALESCE(rs.normalized_comments, 0) AS normalized_comments,
         COALESCE(rs.normalized_shares, 0) AS normalized_shares,
         COALESCE(rs.normalized_saves, 0) AS normalized_saves,
         COALESCE(ir.relevance_score, 0) AS relevance_score,
         EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP - p.published_at)) / 3600.0 AS age_hours,
         CASE WHEN seen.post_id IS NULL THEN 0 ELSE 1 END AS is_seen
  FROM posts AS p
  JOIN follows AS f
    ON f.followed_user_id = p.user_id
   AND f.follower_user_id = :viewer_id
  LEFT JOIN relationship_scores AS rs
    ON rs.viewer_id = :viewer_id AND rs.author_id = p.user_id
  LEFT JOIN post_interest_relevance AS ir
    ON ir.viewer_id = :viewer_id AND ir.post_id = p.id
  LEFT JOIN seen_posts AS seen
    ON seen.viewer_id = :viewer_id AND seen.post_id = p.id
  WHERE p.deleted_at IS NULL
), factor_scores AS (
  SELECT candidates.*,
         0.30 * like_score + 0.25 * comment_score
         + 0.20 * share_score + 0.15 * profile_visit_score
         + 0.10 * direct_message_score AS relationship_score,
         0.20 * normalized_likes + 0.30 * normalized_comments
         + 0.30 * normalized_shares + 0.20 * normalized_saves AS engagement_score,
         POWER(2.0, -GREATEST(age_hours, 0) / 24.0) AS freshness_score
  FROM candidates
)
SELECT factor_scores.*,
       0.35 * relationship_score + 0.25 * engagement_score
       + 0.25 * freshness_score + 0.15 * relevance_score AS score
FROM factor_scores
ORDER BY is_seen ASC, score DESC, published_at DESC
LIMIT 20;
```
