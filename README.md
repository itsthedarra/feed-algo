# Instagram-Style Feed Demo

A small static demo of a ranked social feed with mock profiles and posts. It uses HTML, CSS, JavaScript, and JSON data; no build step or dependencies are required.

## Run locally

From the project directory, start a local web server:

```sh
python3 -m http.server 8000
```

Open [http://localhost:8000](http://localhost:8000) for the feed. Open [http://localhost:8000/profile.html](http://localhost:8000/profile.html) for the signed-in user's profile. View another mock profile with a URL such as `http://localhost:8000/profile.html?user=creator002`.

The app also includes embedded data for opening the HTML pages directly, but a local server is needed to load the latest JSON data from disk.

## Features

- Feed posts from the signed-in user's followings, sorted with unseen posts first, then ranking score and publication time.
- Shows up to 20 posts in the feed.
- Profile pages with posts, profile photos, follower and following lists, and post detail modals.
- An Unfollow action in the signed-in user's Following list. This is saved in browser local storage.
- 100 mock user profiles with mock posts and ranking data.

## Project layout

```text
.
├── index.html              # Feed page
├── profile.html            # Profile page
├── assets/
│   ├── css/                # Page styles
│   └── js/                 # Page behavior and embedded fallback data
├── data/
│   ├── me.json             # Signed-in user's profile and relationships
│   ├── followings.json     # Mock accounts followed by the signed-in user
│   ├── posts.json          # Mock post data
│   └── users/              # Individual user profile and post JSON files
├── docs/                   # Feed algorithm notes
└── sql/                    # SQL feed-ranking query
```

## Feed ranking

The mock ranking score combines relationship strength (35%), engagement (25%), freshness (25%), and user-interest relevance (15%). The SQL example and calculation notes are in [`sql/algorithm.sql`](sql/algorithm.sql) and [`docs/algo-doc.md`](docs/algo-doc.md). The weights and normalization values are illustrative and can be tuned.
