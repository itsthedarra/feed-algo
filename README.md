<div align="center">

# 📸 Instagram-Style Feed

### A ranked feed, a hundred mock creators, and a little peek behind the algorithm.

A small browser demo for exploring how unseen posts, relationships, engagement, freshness, and interests can shape a social feed.

![HTML5](https://img.shields.io/badge/HTML5-e34f26?style=flat-square&logo=html5&logoColor=white)
![CSS3](https://img.shields.io/badge/CSS3-1572b6?style=flat-square&logo=css3&logoColor=white)
![JavaScript](https://img.shields.io/badge/JavaScript-f7df1e?style=flat-square&logo=javascript&logoColor=222222)
![Dependencies](https://img.shields.io/badge/dependencies-zero-4a9968?style=flat-square)

[Get started](#get-started) · [Explore the feed](#explore-the-feed) · [Profiles](#profiles) · [Under the hood](#under-the-hood)

**Stories &nbsp; · &nbsp; Ranked posts &nbsp; · &nbsp; Creator profiles**

</div>

---

## The experiment

Browse a mock social feed assembled from posts by followed creators. Unseen posts appear first; the rest are ordered by a weighted score, with publication time breaking ties. Open profiles to explore posts and follower relationships, or inspect the notes and SQL query behind the ranking model.

- **Ranked feed:** unseen posts first, then ranking score and publication time; up to 20 posts are shown.
- **Seen tracking:** a post is marked seen after it stays mostly visible for one second. Seen state is saved in browser storage.
- **Creator stories:** quick links to profiles for accounts in the feed.
- **Profile pages:** browse posts, follower and following lists, and post details.
- **Following controls:** unfollow accounts from the signed-in user's Following list; the selection persists in browser storage.
- **Mock dataset:** 100 creator profiles with posts, engagement metrics, tags, and example ranking data.
- **Static app:** plain HTML, CSS, JavaScript, and JSON, with no build step or runtime dependencies.

## Get started

From the project directory, start a local HTTP server:

```sh
python3 -m http.server 8000
```

Open [localhost:8000](http://localhost:8000) for the feed. Visit [localhost:8000/profile.html](http://localhost:8000/profile.html) for the signed-in profile, or view a mock creator with a URL such as [localhost:8000/profile.html?user=creator002](http://localhost:8000/profile.html?user=creator002).

The HTML pages include embedded fallback data and can also be opened directly. Use a local server to load the latest JSON data from disk.

## Explore the feed

| Area | What it shows | Interaction |
| :--- | :--- | :--- |
| **Stories** | A row of followed creators | Open a creator profile |
| **Feed** | Up to 20 ranked posts | Open the author's profile |
| **Post status** | Whether a post has been seen | Posts become seen after at least 60% is visible for one second |
| **Profile summary** | Signed-in user's photo and account counts | Open the profile dashboard |

The mock ranking combines relationship strength (**35%**), engagement (**25%**), freshness (**25%**), and interest relevance (**15%**). Unseen posts are sorted ahead of seen posts. Within each group, higher scores come first, with newer publication times used to break ties.

## Profiles

| Page | What you can do |
| :--- | :--- |
| Your profile | View your profile details, posts, followers, and following |
| Creator profile | Use `?user=creator002` (or another creator username) to browse a mock account |
| Following list | Browse followed accounts and unfollow from your own profile |
| Post details | Open a post to inspect its details |

Unfollow choices and feed seen state are stored in the browser's `localStorage` for this demo.

## Under the hood

```text
feed-algo/
├── index.html              # Feed page
├── profile.html            # Profile page
├── assets/
│   ├── css/                # Page styles
│   └── js/                 # Page behavior and embedded fallback data
├── data/
│   ├── me.json             # Signed-in profile and relationships
│   ├── followings.json     # Followed mock accounts
│   ├── posts.json          # Mock post data
│   └── users/              # Individual creator profile and post data
├── docs/algo-doc.md        # Ranking model notes
├── sql/algorithm.sql       # PostgreSQL ranking query example
└── README.md               # Project guide
```

The browser version reads profile and post data from JSON when served over HTTP. Its feed ranking uses the score values included with the mock posts, then applies seen status and publication time as ordering rules. The SQL file shows one way to calculate normalized signals and weighted factor scores in PostgreSQL; it is an example query, not a database connection used by the static app.

The model's illustrative weights are:

| Factor | Weight |
| :--- | ---: |
| Relationship strength | 35% |
| Engagement | 25% |
| Freshness | 25% |
| Interest relevance | 15% |

Freshness in the SQL example decays with a 24-hour half-life. The calculation notes explain the signals, normalization, and query shape in more detail.

### Make it your own

- **Feed size:** change the `.slice(0, 20)` limit in [`assets/js/index.js`](assets/js/index.js).
- **Ranking weights and signals:** review the mock values in `data/users/` and the illustrative calculation in [`sql/algorithm.sql`](sql/algorithm.sql).
- **Appearance:** edit the stylesheets in [`assets/css/`](assets/css/).
- **Feed logic:** update [`assets/js/index.js`](assets/js/index.js); profile behavior lives in [`assets/js/profile.js`](assets/js/profile.js).

---

<div align="center">

**Built with HTML, CSS, JavaScript, JSON, and a little feed-ranking theory.**

</div>
