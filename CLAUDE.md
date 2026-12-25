# Vinyyl

An iPhone app that plays the albums in your Apple Music library and feels like a
room full of vinyl. SwiftUI, iOS 18 and later, iPhone, portrait.

## Working with the owner

- This is their first iOS app, and they are learning. Use plain words, and say
  exactly what to click in Xcode.
- They dislike long waits. Do short, focused checks, and say early when
  something is ready to try. Build and run in Xcode's simulator on this Mac.
- For a big new look, show a sketch or a few options before building it.
- For a tricky gesture or animation, say back what you understood first.
- They test on their own iPhone, which runs iOS 18. The simulator often runs
  iOS 26, which looks different, so check both.
- Only one chat should change the app at a time. Pull before you start.

## This repository is public

Never commit real album covers, the owner's photos or recordings, keys, or
personal details. The pictures of plastic in the assets are fine.

## Design rules

- `Theme.swift` holds the spacing, corner radii, text styles and shared colors.
  Use those, not loose numbers. The font is Plus Jakarta Sans.
- The design is in Figma. Ask the owner for the link when you need it.
- Use SF Symbols, and Apple's own defaults for anything the design doesn't show.
- Everything supports Dark Mode, large text (Dynamic Type) and VoiceOver.
- Pages are plain white (black in Dark Mode), without colored backgrounds. Only
  the album page takes its color from the cover: a dark shade of the main color,
  or white for mostly white covers. The best search result uses the same colors.
- Movement should feel natural and physical, like real records. Effects are subtle.

## Decisions already made

- **Home:** albums stand on a shelf in perspective, or in a grid. The perspective
  is the design; don't flatten it into plain spines. The opened album is bigger
  than the closed ones, with a little space beside it. The drawer with shelves
  pulls up over the home page.
- **Album page:** an album you never played is sealed in plastic. The tear follows
  your finger, and stays where you leave it. After peeling, the CD shows. Choosing
  a song sends the CD to the turntable, and it spins while music plays.
- **Vinyl color** comes from the cover.
- **Top buttons:** iOS 26 draws the glass circles. On iOS 18 the app draws them,
  without a line under the bar (`SystemLook`, `TopButtonIcon`).
- **Search:** Spotify was the reference. Suggestions while typing, then results
  under All, with filters for Albums, Artists and Songs. Picking a song opens its
  album, and the song starts by itself once the album is peeled.

## How it works

- `MusicLibrary` and `Player` use Apple's MediaPlayer framework, so no paid
  developer account is needed. The simulator has no music, so it shows made-up
  albums (`SampleData`).
- iOS often gives no cover for library albums, so `OnlineCovers` finds them in
  Apple's public catalogue.
- `Catalogue` searches that same catalogue (`itunes.apple.com`). It allows about 20
  requests a minute, so keep answers cached and wait for a pause in typing.
- Apple's public catalogue has no photos of artists. They are shown as a round
  picture disc with one of their covers.
- Songs that aren't in the library play through a store queue, which needs an
  Apple Music subscription.
- Album descriptions come from Wikipedia (`AlbumStories`).
- `OlderNavigationHelp` (in `AlbumScreen.swift`) brings back swiping back on iOS 18,
  which iOS turns off when a page has its own back button.
- Xcode picks up new files in `Vinyyl/` by itself. No need to edit the project file.

## Only for now

- `Demo.sealsEveryAlbum` is `true`: every album is sealed again at each launch, so
  the owner can try peeling. Set it to `false` when they ask for the real rule.
- Ratings are made up (`madeUpRating`). A real way to rate comes later.
- Collection and Profile in the bottom bar do nothing yet.

## Still to do

- Swiping back from an artist page failed in one test on iOS 18. Find out if the
  app or the test was wrong. The back button works.
- Look at search and the artist page in Dark Mode.
- Try playing a song from search that isn't in the library, on the iPhone.
