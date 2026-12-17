-- PostgreSQL feed ranking query.
-- Expected tables:
--   follows(follower_id, followed_id)
--   posts(id, user_id, caption, image_url, published_at, deleted_at)
--   post_metrics(post_id, likes, comments, shares, saves)
--   post_views(viewer_id, post_id, viewed_at)
--   user_interactions(viewer_id, author_id, interaction_type, created_at)
--   post_tags(post_id, tag)
--   user_interests(user_id, tag)
-- Change viewer_id and feed_limit below for the requested account/page size.

WITH
params AS (
    SELECT 1::BIGINT AS viewer_id, 20::INTEGER AS feed_limit
),
followed_accounts AS (
    SELECT f.followed_id AS author_id
    FROM follows AS f
    JOIN params AS p ON p.viewer_id = f.follower_id
),
-- Get each followed author's typical engagement for per-author normalization.
author_averages AS (
    SELECT
        po.user_id AS author_id,
        GREATEST(AVG(COALESCE(pm.likes, 0)), 1) AS avg_likes,
        GREATEST(AVG(COALESCE(pm.comments, 0)), 1) AS avg_comments
    FROM posts AS po
    JOIN followed_accounts AS fa ON fa.author_id = po.user_id
    LEFT JOIN post_metrics AS pm ON pm.post_id = po.id
    WHERE po.deleted_at IS NULL
    GROUP BY po.user_id
),
relationship_counts AS (
    SELECT
        ui.author_id,
        COUNT(*) FILTER (WHERE ui.interaction_type = 'like') AS likes,
        COUNT(*) FILTER (WHERE ui.interaction_type = 'comment') AS comments,
        COUNT(*) FILTER (WHERE ui.interaction_type = 'share') AS shares,
        COUNT(*) FILTER (WHERE ui.interaction_type = 'profile_visit') AS profile_visits,
        COUNT(*) FILTER (WHERE ui.interaction_type = 'direct_message') AS direct_messages
    FROM user_interactions AS ui
    JOIN params AS p ON p.viewer_id = ui.viewer_id
    GROUP BY ui.author_id
),
relationship_scores AS (
    SELECT
        author_id,
        -- Normalize each relationship signal to [0, 1], saturating at 10 events.
        LEAST(likes / 10.0, 1.0) AS like_score,
        LEAST(comments / 10.0, 1.0) AS comment_score,
        LEAST(shares / 10.0, 1.0) AS share_score,
        LEAST(profile_visits / 10.0, 1.0) AS profile_visit_score,
        LEAST(direct_messages / 10.0, 1.0) AS direct_message_score
    FROM relationship_counts
),
candidate_posts AS (
    SELECT
        po.id AS post_id,
        po.user_id AS author_id,
        po.caption,
        po.image_url,
        po.published_at,
        COALESCE(pm.likes, 0) AS likes,
        COALESCE(pm.comments, 0) AS comments,
        COALESCE(pm.shares, 0) AS shares,
        COALESCE(pm.saves, 0) AS saves,
        CASE WHEN pv.post_id IS NULL THEN 0 ELSE 1 END AS is_seen,
        GREATEST(EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP - po.published_at)) / 3600.0, 0) AS age_hours,
        COALESCE(rs.like_score, 0) AS relationship_like,
        COALESCE(rs.comment_score, 0) AS relationship_comment,
        COALESCE(rs.share_score, 0) AS relationship_share,
        COALESCE(rs.profile_visit_score, 0) AS relationship_profile_visit,
        COALESCE(rs.direct_message_score, 0) AS relationship_direct_message,
        COALESCE(aa.avg_likes, 1) AS author_avg_likes,
        COALESCE(aa.avg_comments, 1) AS author_avg_comments,
        COALESCE(interest.relevance_score, 0) AS relevance_score
    FROM posts AS po
    JOIN followed_accounts AS fa ON fa.author_id = po.user_id
    LEFT JOIN post_metrics AS pm ON pm.post_id = po.id
    LEFT JOIN author_averages AS aa ON aa.author_id = po.user_id
    LEFT JOIN relationship_scores AS rs ON rs.author_id = po.user_id
    LEFT JOIN LATERAL (
        SELECT v.post_id
        FROM post_views AS v
        JOIN params AS p ON p.viewer_id = v.viewer_id
        WHERE v.post_id = po.id
        LIMIT 1
    ) AS pv ON TRUE
    LEFT JOIN LATERAL (
        SELECT
            COUNT(*) FILTER (WHERE pt.post_id IS NOT NULL)::DOUBLE PRECISION
            / NULLIF(COUNT(*), 0) AS relevance_score
        FROM user_interests AS ui
        JOIN params AS p ON p.viewer_id = ui.user_id
        LEFT JOIN post_tags AS pt
            ON pt.post_id = po.id
           AND LOWER(pt.tag) = LOWER(ui.tag)
    ) AS interest ON TRUE
    WHERE po.deleted_at IS NULL
),
normalized_signals AS (
    SELECT
        cp.*,
        LEAST(cp.likes / cp.author_avg_likes, 1.0) AS normalized_likes,
        LEAST(cp.comments / cp.author_avg_comments, 1.0) AS normalized_comments,
        LEAST(cp.shares / 100.0, 1.0) AS normalized_shares,
        LEAST(cp.saves / 150.0, 1.0) AS normalized_saves
    FROM candidate_posts AS cp
),
factor_scores AS (
    SELECT
        ns.*,
        0.30 * relationship_like
          + 0.25 * relationship_comment
          + 0.20 * relationship_share
          + 0.15 * relationship_profile_visit
          + 0.10 * relationship_direct_message AS relationship_score,
        0.20 * normalized_likes
          + 0.30 * normalized_comments
          + 0.30 * normalized_shares
          + 0.20 * normalized_saves AS engagement_score,
        POWER(2.0, -age_hours / 24.0) AS freshness_score
    FROM normalized_signals AS ns
),
ranked_posts AS (
    SELECT
        fs.*,
        0.35 * relationship_score
          + 0.25 * engagement_score
          + 0.25 * freshness_score
          + 0.15 * relevance_score AS score
    FROM factor_scores AS fs
)
SELECT
    rp.post_id,
    rp.author_id,
    rp.caption,
    rp.image_url,
    rp.published_at,
    rp.likes,
    rp.comments,
    rp.shares,
    rp.saves,
    rp.is_seen,
    ROUND(rp.relationship_score::NUMERIC, 4) AS relationship_score,
    ROUND(rp.engagement_score::NUMERIC, 4) AS engagement_score,
    ROUND(rp.freshness_score::NUMERIC, 4) AS freshness_score,
    ROUND(rp.relevance_score::NUMERIC, 4) AS relevance_score,
    ROUND(rp.score::NUMERIC, 4) AS score
FROM ranked_posts AS rp
ORDER BY
    rp.is_seen ASC,       -- unseen posts first
    rp.score DESC,        -- highest weighted ranking score next
    rp.published_at DESC  -- newest post breaks ties
LIMIT (SELECT feed_limit FROM params);
