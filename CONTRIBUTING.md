# Contributing

Thanks for taking an interest in QingSpace. This is a small personal project, so
the bar is simple: keep the codebase easy to read and don't break anyone's data.

## Getting set up

```bash
flutter pub get
flutter run
```

You will need a GitHub personal access token with `repo` scope and a content
repository of your own — see the README for the layout the app expects. Nothing
in this repo talks to a server the maintainers control; your data stays in your
own repository.

## Before you open a pull request

```bash
dart format lib test
flutter analyze      # must report zero issues
flutter test
```

CI runs exactly these three, plus a check that `assets/icon/` matches what
`tool/generate_icon.py` produces. `analysis_options.yaml` escalates unused
imports, unused locals, unused elements and dead code to **errors** — that is
deliberate, please don't downgrade them to get a branch green.

CI pins the Flutter version (see `.github/workflows/ci.yml`) and analyzes with
`--fatal-infos`. Use the same version locally if it flags something you cannot
reproduce.

## Things worth knowing

- **Everything that is written goes through `ContentRepository.commit`.** Work
  out the changes from the snapshot it hands you, never from what the app read
  earlier: that may have come from a mirror that lags behind, and the callback
  runs again if somebody else pushes first.
- **Assume somebody else is writing too.** Throw `StaleContent` rather than
  replace a version nobody here has seen, and look at the files in the snapshot
  before deleting an image that seems unused.
- **Leave alone what you do not understand.** People edit their content by hand.
  `Frontmatter` and `YamlStore` rewrite only what changed, so comments and
  unknown fields survive. A file that cannot be parsed is an error, not an empty
  list — treating it as one has erased people's data before.
- **Stores are the single source of truth.** Pages watch a store; they do not
  keep copies of its items or fetch anything themselves.
- **Never give a token to anyone but its own host.** Images can come from any
  website; `ContentRepository.imageFile` takes care of that.
- **Show images with `RepoImage`**, and pass a `decodeWidth` close to the size on
  screen. A phone photo decoded in full costs tens of megabytes.
- **Ask `AppClock` what day it is**, never `DateTime.now()`. Overriding the date
  in debug mode is how "on this day" and the countdowns are tried out.
- **No text in widgets.** Add it to both files in `lib/l10n/`, then run
  `flutter pub get` to generate the accessors.
- **No colours or font sizes in widgets either.** Refer to a role — `context.colors`,
  `context.texts` — and define the look in `core/theme/app_theme.dart`.
- **Prefer a test over a manual check.** `test/support/fake_hosts.dart` is a
  GitHub that lives in memory and enforces the rules that matter; `pumpApp` runs
  the whole app against it.

### Adding a feature

Make a directory under `lib/features/` with its model, its store and its pages.
A list kept in one YAML file only needs a `YamlStore` subclass that converts
entries to and from the model. Provide the store in `app.dart`, and add the page
to `_Section` in `home_page.dart`.

## Changing the icon

Edit the constants at the top of `tool/generate_icon.py`, then:

```bash
python tool/generate_icon.py     # needs Pillow
dart run flutter_launcher_icons  # fans the masters out to every platform
```

Commit both `assets/icon/` and the regenerated platform files. CI verifies the
committed masters against the generator (`tool/verify_icon.py`). Do not hand-edit
the PNGs or `icon.svg`; they are build products and CI will notice.

## Changing the bundled fonts

`assets/fonts/` holds *subset* Source Han Serif CN weights — GB2312 plus
punctuation, Latin and every character in the app's own texts.
The full upstream weights are ~10.7 MB each and are deliberately not in the
repo.

If you add UI text using a character outside that set it will still render, but
in the platform's fallback face rather than the serif. To fold new characters in
(or add a weight), download the upstream OTFs into `build/fonts_full/` and:

```bash
python -m pip install fonttools
python tool/subset_fonts.py
```

## Commit messages

Conventional-ish prefixes (`feat:`, `fix:`, `refactor:`, `docs:`, `chore:`) are
appreciated but not enforced. A sentence explaining *why* beats a perfect prefix.

## Releases

See [docs/RELEASING.md](docs/RELEASING.md). Maintainers only — it needs the
Android signing secrets.
