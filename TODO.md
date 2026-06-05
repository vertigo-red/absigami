# Cross-platform porting: Windows & Android

## Legend
- `[ ]` — not started
- `[x]` — done
- `[~]` — in progress

---

## Phase 00: OpenID Connect authentication

*Audiobookshelf supports OpenID Connect as an alternative to password login.
This phase adds OpenID auth alongside the existing password flow.*

### 00.1 Understand Audiobookshelf OpenID flow
- `[ ]` Verify the exact endpoints and response format for the target Audiobookshelf version:
  - `POST /api/auth/openid-url` — request body with optional `redirectUri`, response with `{ "url": "...", "state": "..." }`
  - `POST /api/auth/openid/callback` — exchange code for session (body: `{ "code": "...", "state": "...", "redirectUri": "..." }`)
  - Confirm whether the callback returns a full user object with `token`, or just sets a cookie
- `[ ]` Determine the expected `redirectUri` value for an app (desktop/mobile without a public URL)

### 00.2 Decide auth strategy (WebEngine vs system browser)

**Option A — Embedded WebEngineView (recommended):**
- Embedded browser within the app, user never leaves the application
- Fine-grained control: monitor URL changes, inject JS to extract tokens
- Works identically on Linux, Windows, Android
- Requires `Qt6::WebEngine` (already a candidate for ebook reader)
- `[ ]` Sketch the WebView-based OpenID dialog component
- `[ ]` Plan fallback when WebEngine is not compiled in (→ Option B)

**Option B — System browser + local HTTP server:**
- Open the system browser with the OpenID URL
- Start a local `QTcpServer` on a random port as the redirect target
- Register a redirect URI like `http://127.0.0.1:{port}/callback`
- Catch the callback, extract the code/state, exchange for token
- Works without WebEngine; more complex redirect handling
- `[ ]` Sketch `src/authserver.cpp/.h` — minimal HTTP server that catches the callback

**Decision:**
- `[ ]` Write a brief trade-off analysis and pick the primary approach
- `[ ]` Document the decision and fallback strategy

### 00.3 API layer additions

#### 00.3.1 New methods in `AudiobookshelfApi`
- `[ ]` `Q_INVOKABLE void startOpenIDAuth()`:
  - Calls `POST /api/auth/openid-url` with the app's redirect URI
  - Receives the authorization URL
  - Emits signal `openIDUrlReady(authUrl)` so the UI can open the webview/browser
  - Stores the returned `state` parameter for later verification
- `[ ]` `Q_INVOKABLE void completeOpenIDAuth(const QString &code, const QString &state)`:
  - Validates state matches the stored one (mitigates CSRF)
  - Calls `POST /api/auth/openid/callback` with `{ code, state, redirectUri }`
  - Receives user info + token from the response
  - Sets `m_token`, `m_username` (same as after normal login)
  - Emits `loginSuccess(token)` — reused from password flow
- `[ ]` Handle error cases:
  - OpenID provider unavailable / timeout
  - State mismatch
  - Callback returns error
  - Emit `loginError(message)` — same signal as password login

#### 00.3.2 Signals
- `[ ]` `signal openIDUrlReady(const QString &authUrl)` — tells UI to show the auth page
- `[ ]` Reuse existing `loginSuccess(token)` and `loginError(message)` signals

### 00.4 QML UI — OpenID login page

#### 00.4.1 WebEngine approach
- `[ ]` Modify `LoginPage.qml`:
  - Add "Login with OpenID" button below the existing login form (or alongside it)
  - If user is already on OpenID flow, show a loading state
- `[ ]` Create `qml/OpenIDAuthDialog.qml`:
  - Modal dialog containing a `WebEngineView` (from `QtWebEngine`)
  - Loads the OpenID authorization URL
  - User authenticates in the embedded browser
  - Strategies for token extraction (choose one):
    - **URL monitoring**: detect navigation to a success/callback URL, parse code from query params
    - **JS injection**: inject JS after page load to observe DOM changes or capture redirect
    - **Cookie inspection**: after successful auth, inspect cookies for session token
  - On success: extract the auth code and call `Api.completeOpenIDAuth(code, state)`
  - On cancel/error: close dialog, emit cancelled signal
  - Timeout handling (e.g. 5 minutes)

#### 00.4.2 System browser approach (fallback)
- `[ ]` Create `qml/WaitingForAuthDialog.qml`:
  - Simple dialog: "A browser window has been opened. Complete the login there."
  - Cancel button
  - Uses `QDesktopServices::openUrl(url)` to open the browser
  - Local `QTcpServer` catches the callback redirect
  - On callback received: `Api.completeOpenIDAuth(code, state)` and close dialog

#### 00.4.3 Login state management
- `[ ]` LoginPage state machine:
  ```
  IDLE → WAITING_FOR_OPENID_URL (show spinner)
       → AUTH_WEBVIEW (WebEngine dialog open)
       → AUTH_BROWSER (system browser open)
       → COMPLETING (exchanging code for token)
       → SUCCESS (same path as password login → HomePage)
       → ERROR (show error message, return to IDLE)
  ```

### 00.5 Session & credential storage

- `[ ]` OpenID auth produces the same `m_token` and `m_username` as password auth
- `[ ]` Existing `persistCredentials()` / `restoreCredentials()` / `clearPersistedCredentials()` work unchanged
- `[ ]` The `Wallet` class stores the same `Credentials` struct regardless of auth method
- `[ ]` No changes needed to Phase 0.1 (*but* the credential store abstraction from Phase 0.1 is beneficial here)

### 00.6 OpenID logout considerations

- `[ ]` On logout, optionally call the OpenID provider's end-session endpoint if Audiobookshelf supports it
- `[ ]` `POST /api/auth/logout` (if Audiobookshelf provides it for OpenID sessions)
- `[ ]` Regular `Api.logout()` (clear token) is sufficient for the app; server-side session invalidation is best-effort

### 00.7 Testing OpenID flow

- `[ ]` Unit tests:
  - `tests/test_openid.cpp` — mock the OpenID API endpoints
  - Test `startOpenIDAuth()` request/response
  - Test `completeOpenIDAuth()` with valid code
  - Test state mismatch error handling
  - Test network error handling
- `[ ]` Manual testing:
  - Set up an Audiobookshelf instance with OpenID (Keycloak, Authelia, Authentik, Google)
  - Walk through the full auth flow on each platform
  - Test token refresh / re-auth after expiry
  - Test logout + re-login cycle

### 00.8 Dependencies

- `[ ]` `Qt6::WebEngine` (optional, for embedded browser) — already tracked in ebook Phase 7.1
- `[ ]` No extra dependencies if using system browser + `QTcpServer` (part of `Qt6::Network`, already linked)

---

## Phase 0: Preparation — abstractions & code hygiene

*Before touching the build system, extract platform code behind interfaces.
All work in this phase is done on Linux and must not break the existing build.*

### 0.1 Credential storage: abstract interface
- `[ ]` Create `src/credentialstore.h` — pure virtual interface:
  ```cpp
  class CredentialStore {
  public:
      virtual ~CredentialStore() = default;
      virtual void save(const QString &serverUrl,
                        const QString &username,
                        const QString &token) = 0;
      virtual Credentials load() = 0;
      virtual void clear() = 0;
  };
  ```
- `[ ]` Move existing KWallet logic into `src/kwalletstore.h/.cpp` (implements `CredentialStore`, guarded by `#ifdef Q_OS_LINUX`)
- `[ ]` Refactor `Wallet` class to use `CredentialStore` internally (for now, always creates `KWalletStore`)

### 0.2 MPRIS: make it optional at compile time
- `[ ]` Create `src/mprisplayer_stub.h` — no-op stub for non-Linux platforms (all setters empty, signals present)
- `[ ]` Guard real `MprisPlayer` with `#ifdef Q_OS_LINUX` (keep main impl unchanged for now)
- `[ ]` In `main.cpp`: wrap `qmlRegisterSingletonInstance<MprisPlayer>` in `#ifdef Q_OS_LINUX` (or register the stub always — it has same signals)

### 0.3 CMakeLists.txt: prepare conditionals
- `[ ]` Add `option(ENABLE_MPRIS "MPRIS2 D-Bus integration" ON)`
- `[ ]` Add `option(ENABLE_KWALLET "KWallet credential backend" ON)`
- `[ ]` Guard `Qt6::DBus`: `if(ENABLE_MPRIS AND UNIX AND NOT ANDROID)`
- `[ ]` Guard `KF6::Wallet`: `if(ENABLE_KWALLET AND UNIX AND NOT ANDROID)`
- `[ ]` Guard `KF6::Kirigami` and `KF6::Config` — add `find_package` only if platform supports them
- `[ ]` Split `mprisplayer.cpp` / `mprisplayer_stub.cpp` by platform in `qt_add_executable`
- `[ ]` Add new source files (`credentialstore.h`, `kwalletstore.h/.cpp`) unconditionally (KWalletStore compiles to empty object on non-Linux)
- `[ ]` Verify Linux build still works after all changes

---

## Phase 1: Tests

*Written in QtTest, runnable on Linux first. They protect against regressions during porting.*

### 1.1 Test infrastructure
- `[ ]` Create `tests/` directory
- `[ ]` Add `tests/CMakeLists.txt`:
  ```cmake
  enable_testing()
  add_subdirectory(tests)
  ```
- `[ ]` Add to root `CMakeLists.txt`: `option(BUILD_TESTS "Build tests" OFF)`, `if(BUILD_TESTS) add_subdirectory(tests) endif()`
- `[ ]` Create `tests/test_main.cpp` with `QTest` runner

### 1.2 Unit tests for credential storage
- `[ ]` `tests/test_credentialstore.cpp`:
  - Mock `CredentialStore` (in-memory map) — verify `Wallet` logic
  - Test save/load/clear round-trip
  - Test empty/invalid data handling
  - Test JSON serialization edge cases

### 1.3 Unit tests for JsonCache
- `[ ]` `tests/test_jsoncache.cpp`:
  - Write cache entry, read it back
  - Test expiry / stale entries
  - Test concurrent access (if applicable)

### 1.4 Unit tests for MediaCache
- `[ ]` `tests/test_mediacache.cpp`:
  - Test cache directory creation
  - Test progress tracking
  - Test cache eviction / size tracking

### 1.5 Integration tests for AudiobookshelfApi
- `[ ]` `tests/test_audiobookshelfapi.cpp`:
  - Mock `QNetworkAccessManager` (or use `QTcpServer` as a fake HTTP server)
  - Test `login()` — verify request URL, headers, body
  - Test `fetchLibraries()` — verify JSON response parsing
  - Test `updateProgress()` — verify PATCH request body
  - Test error handling (network errors, non-JSON responses, API error codes)
- `[ ]` `tests/test_audiobookshelfapi_ebook.cpp`:
  - Test `updateReadingProgress()` — verify PATCH with `currentPage`/`totalPages`
  - Test fetching ebook file info from item response

### 1.6 QML tests (optional, lower priority)
- `[ ]` `tests/test_qml.cpp` — QtQuickTest runner
- `[ ]` `tests/tst_LoginPage.qml` — verify login flow (mock Api object)
- `[ ]` `tests/tst_PlayerBar.qml` — verify playback controls

### 1.7 CI: run tests on Linux
- `[ ]` Update `.gitlab-ci.yml`: add `BUILD_TESTS=ON`, run `ctest --output-on-failure`
- `[ ]` Separate `build` and `test` stages

---

## Phase 2: Build system — full cross-platform setup

### 2.1 Cross-platform dependencies
- `[ ]` Add `qtkeychain` as optional dependency: `find_package(qtkeychain QUIET)`
- `[ ]` Implement `QtKeychainStore` (`src/qtkeychainstore.h/.cpp`) — uses `qtkeychain` library
- `[ ]` Implement `SettingsStore` fallback (`src/settingsstore.h/.cpp`) — `QSettings` + base64
- `[ ]` Update `Wallet::` constructor: pick backend by priority
  - Linux: KWalletStore → QtKeychainStore → SettingsStore
  - Windows: QtKeychainStore → SettingsStore
  - Android: QtKeychainStore → SettingsStore
- `[ ]` Add `find_package(Qt6 AndroidExtras)` for Android (if needed)

### 2.2 CMake presets
- `[ ]` `CMakePresets.json` with:
  - `linux-desktop` (default, same as now)
  - `windows-msvc` (Visual Studio 2022, vcpkg toolchain)
  - `windows-mingw` (MinGW, static Qt)
  - `android-arm64` (NDK r26+, Qt6 Android)
  - `android-x86_64` (for emulator)
  - Each preset defines `CMAKE_TOOLCHAIN_FILE`, platform vars, and build options

### 2.3 Install / deploy rules
- `[ ]` Windows: `CPack` + NSIS installer config
- `[ ]` Windows: `.rc` version info file
- `[ ]` Android: `qt_add_apk` / `qt_add_deployment` with signing config
- `[ ]` Android: gradle wrapper & `AndroidManifest.xml`

---

## Phase 3: Windows port

### 3.1 First build
- `[ ]` Set up Windows dev environment (MSVC 2022 / MinGW + Qt6 + vcpkg)
- `[ ]` Build with `ENABLE_MPRIS=OFF ENABLE_KWALLET=OFF`
- `[ ]` Fix any compilation errors (platform-specific headers, API differences)
- `[ ]` Run tests (phase 1), fix failures

### 3.2 Multimedia
- `[ ]` Verify audio playback with Qt6 Multimedia (WMF backend)
- `[ ]` Handle codec availability (bundle or document requirements)

### 3.3 System integration
- `[ ]` Optionally implement `SystemMediaTransportControls` (WinRT) for Windows media keys
- `[ ]` Verify tray icon / window management works

### 3.4 Packaging
- `[ ]` Run `windeployqt` to bundle DLLs
- `[ ]` Test NSIS installer on clean Windows VM
- `[ ]` Verify portable (single .exe + DLLs) scenario

---

## Phase 4: Android port

### 4.1 Project setup
- `[ ]` Add `AndroidManifest.xml`:
  - Internet permission
  - Wake lock (`android:keepScreenOn`)
  - Foreground service type `mediaPlayback`
  - Notification channel for playback
  - `android:configChanges` for orientation changes
- `[ ]` Add `gradle.properties`, `build.gradle` (or leverage Qt6's built-in Android deploy)
- `[ ]` Configure `qt_android_application()` in CMake
- `[ ]` Set up app icons (adaptive icons: foreground/background drawables)

### 4.2 Multimedia
- `[ ]` Verify `Qt6::Multimedia` Android backend (MediaCodec + AAudio/OpenSL ES)
- `[ ]` Test playback of common formats (MP3, M4A, OGG, FLAC)
- `[ ]` Fix any audio routing issues (headphones → speaker switching)

### 4.3 Foreground service (background playback)
- `[ ]` Implement Android foreground service via JNI (`android.app.Service`)
- `[ ]` Create `src/android/service_helper.h/.cpp` with JNI calls
  - Start/stop foreground service
  - Build `MediaStyle` notification with prev/play-pause/next actions
  - Handle notification action intents → emit signals back to Qt
- `[ ]` Register service and receiver in `AndroidManifest.xml`
- `[ ]` Test: close app, verify playback continues in notification

### 4.4 UI adaptation
- `[ ]` Audit all QML pages for minimum touch targets (48dp × 48dp)
- `[ ]` Use `Kirigami.Settings.isMobile` to switch layouts:
  - `BookDetailPage`: larger buttons, swipe gestures
  - `PlayerBar`: bottom sheet style on mobile
  - `LibraryPage`: grid vs list toggle
- `[ ]` Handle Android back button (pop view or confirm exit)
- `[ ]` Handle configuration changes (rotation) without restarting activity
- `[ ]` Test with different screen sizes (phone, tablet) and orientations

### 4.5 File system & cache
- `[ ]` Ensure all cache paths use `QStandardPaths::AppDataLocation` (scoped storage)
- `[ ]` Verify offline playback works from app-private storage
- `[ ]` No direct arbitrary file access — SAF if user needs to pick files

---

## Phase 5: CI/CD

- `[ ]` Update `.gitlab-ci.yml`:
  - Rename existing `test_job` → `lint_job` (it's cpplint, not tests)
  - Add `lint_job` for all branches (not just master/main)
  - Add `linux_build` (with `BUILD_TESTS=ON`)
  - Add `linux_test` (runs `ctest`)
  - Add `windows_build` runner (MSVC, windeployqt, upload artifact)
  - Add `android_build` runner (NDK cross-compile, sign APK, upload artifact)
  - Gate master/main builds on all three platforms passing
- `[ ]` Set up runner tags (`windows`, `android`) or use Docker

---

## Phase 6: Documentation

- `[ ]` Update `README.md`:
  - Badges: Linux build, Windows build, Android build
  - Brief cross-platform description
- `[ ]` Create `BUILDING.md`:
  - Linux (openSUSE, Fedora, Ubuntu, Arch)
  - Windows (MSVC with vcpkg, MinGW)
  - Android (NDK + Qt6 Android)
  - Dependency tables per platform
  - Build commands and CMake presets
- `[ ]` Add platform-specific troubleshooting section

---

## Phase 7: Ebook reader support

*After the cross-platform foundations are laid; can overlap with phases 3-4.*

### 7.1 Strategy: rendering engine

The planned approach uses **two rendering tiers**:

| Format | Primary (Qt WebEngine) | Fallback (lightweight) |
|--------|------------------------|------------------------|
| EPUB   | Unzip + XHTML → WebEngineView | Custom parser → QML Text |
| PDF    | WebEngineView (native) | Poppler → QImage |
| FB2    | XML → HTML → WebEngineView | XML → QML Text |
| MOBI   | WebEngineView (if server-converted to HTML) | — |
| CBZ/CBR| QML image viewer (pages from archive) | same (already lightweight) |

- `[ ]` Add `option(ENABLE_WEBENGINE "Qt WebEngine for ebook rendering" ON)` in CMake
- `[ ]` Add `find_package(Qt6 WebEngine)` conditionally
- `[ ]` Add `find_package(Poppler)` conditionally (best-effort PDF fallback)
- `[ ]` Decide per-platform defaults:
  - Linux desktop: WebEngine = ON
  - Windows: WebEngine = ON (Chrome-based, bundled)
  - Android: WebEngine = ON (adds ~50MB; user can opt out)

### 7.2 Audiobookshelf API layer

#### 7.2.1 API endpoints
- `[ ]` `fetchEbookFile(itemId, ino)` → downloads ebook file to cache, returns local path
- `[ ]` `fetchEbookMetadata(itemId)` → parses EPUB/FB2 metadata (toc, chapters, page count)
- `[ ]` `updateReadingProgress(libraryItemId, currentPage, totalPages)` → new PATCH body:
  ```json
  {
    "currentPage": 42,
    "totalPages": 300,
    "isFinished": false
  }
  ```
- `[ ]` `readingProgressUrl(libraryItemId)` — same pattern as `updateProgress` but with page fields
- `[ ]` Detect `media.type` in library items; surface `isBook` / `isAudio` / `isPodcast` to QML

#### 7.2.2 Item model changes (`AudiobookshelfApi`)
- `[ ]` Add `Q_PROPERTY(bool hasEbook READ hasEbook NOTIFY itemChanged)`
- `[ ]` Add `Q_PROPERTY(QString ebookFormat READ ebookFormat)` — "epub", "pdf", "fb2", etc.
- `[ ]` Store `userMediaProgress` with page fields alongside time fields
- `[ ]` Extend `userProgress()` to include reading progress data
- `[ ]` Add signals:
  - `ebookFileReady(itemId, localPath)` — for opening the reader
  - `readingProgressUpdated()`

### 7.3 Ebook rendering — Qt WebEngine path

#### 7.3.1 EPUB reader
- `[ ]` Create `src/epubparser.cpp/.h`:
  - Open EPUB (ZIP archive) using QIODevice
  - Parse `META-INF/container.xml` → find OPF path
  - Parse OPF (XML) → manifest, spine, metadata
  - Resolve `spine` → ordered list of XHTML content files
  - Return table of contents, page list, chapter titles
- `[ ]` Create `src/ebookconverter.cpp/.h`:
  - Take parsed EPUB content
  - Generate self-contained HTML string with inline CSS (theming, font-size)
  - Inject reading UI chrome (chapter nav, settings overlay)
- `[ ]` Create `qml/EbookReaderPage.qml`:
  - `WebEngineView` as content area
  - Toolbar with: chapter picker, font-size ±, day/night toggle, seek bar
  - Tap left/right zones for prev/next page
  - Swipe gesture for chapter navigation
  - Progress indicator: "Chapter 3 — page 42 / 300"
  - TOC sidebar/drawer

#### 7.3.2 PDF reader
- `[ ]` `qml/PdfReaderPage.qml` — uses `WebEngineView` to display PDF (just load `file:///path/to/book.pdf`)
- `[ ]` Add PDF-specific controls: zoom, page number input, scroll mode (continuous / single page)

#### 7.3.3 FB2 reader
- `[ ]` Create `src/fb2parser.cpp/.h`:
  - Parse FictionBook XML
  - Extract body, sections, paragraphs, notes
  - Convert to HTML with same theming CSS as EPUB
- `[ ]` Reuse `EbookReaderPage.qml` for rendering

#### 7.3.4 MOBI reader
- `[ ]` MOBI is a binary format (PalmDOC + extra headers); recommend server-side conversion
- `[ ]` If the server provides a converted HTML view, open it in WebEngineView
- `[ ]` If not, show "format not supported on this client" with a link to Audiobookshelf web

### 7.4 Ebook rendering — lightweight fallback (no WebEngine)

*For platforms where WebEngine is opted out, or for users who want a lighter build.*

#### 7.4.1 EPUB lightweight
- `[ ]` Render each XHTML chapter as plain text + basic formatting in QML `Text` / `TextArea`
- `[ ]` Page-at-a-time rendering (measure text height, split into pages)
- `[ ]` Font family/size controls
- `[ ]` Day/night background colors
- `[ ]` Chapter navigation via list

#### 7.4.2 PDF lightweight
- `[ ]` Use `poppler-qt6` to render each page as `QImage`
- `[ ]` Display pages in a QML `Flickable` / `ScrollView`
- `[ ]` Pinch-to-zoom support (mobile)

#### 7.4.3 CBZ/CBR lightweight (same for both tiers)
- `[ ]` Create `src/comicparser.cpp/.h`:
  - CBZ: open ZIP, list image files sorted by name
  - CBR: open RAR (via `libunrar` or bundled min-unrar)
  - Return list of QImage or file paths
- `[ ]` Create `qml/ComicReaderPage.qml`:
  - Single page view with left/right tap
  - Scroll-to-zoom on mobile
  - Fit-to-width / fit-to-height toggle

### 7.5 Ebook cache

- `[ ]` Extend `MediaCache` (or create `EbookCache`) for ebook files:
  - Cache entire ebook file on download
  - For EPUB: extract and cache individual XHTML chapters (for faster open)
  - Track cache state per item (like MediaCache tracks tracks)
- `[ ]` New signals: `ebookCached(itemId)`, `ebookCacheProgress(itemId, progress)`
- `[ ]` Offline reading: if cached, open from local storage; otherwise stream/load on demand

### 7.6 QML UI — reader pages

- `[ ]` `qml/EbookReaderPage.qml` — shared reader with mode switching:
  ```qml
  Loader {
      source: ebookFormat === "pdf" ? "PdfReaderPage.qml"
            : ebookFormat === "cbz" || ebookFormat === "cbr" ? "ComicReaderPage.qml"
            : "TextReaderPage.qml"  // EPUB, FB2, MOBI
  }
  ```
- `[ ]` `qml/TextReaderPage.qml` — text-based reader (EPUB/FB2/MOBI)
- `[ ]` `qml/PdfReaderPage.qml` — PDF viewer
- `[ ]` `qml/ComicReaderPage.qml` — comic book reader
- `[ ]` All readers share common chrome:
  - Top bar: title, chapter name, close button
  - Bottom bar: page progress, font size (text readers) / zoom (comics/pdf)
  - Left/right tap zones
  - Settings sheet: fonts, theme, margins, line spacing

### 7.7 BookDetailPage — ebook awareness

- `[ ]` Modify `BookDetailPage.qml` to detect `media.type`:
  - If `media.ebookFile` exists → show "Read" button alongside/near "Play"
  - Show metadata: page count, format badge (EPUB/PDF/FB2)
  - Show reading progress: "page 42 of 300" instead of "0:42 / 5:30"
- `[ ]` If both audio and ebook exist for the same item → show both buttons
- `[ ]` "Read" button opens the appropriate reader page

### 7.8 Progress sync for reading

#### 7.8.1 Saving progress
- `[ ]` On page change / chapter change → auto-save after debounce (2s)
- `[ ]` `ReaderPage` sends to `Api.updateReadingProgress(id, currentPage, totalPages)`
- `[ ]` Also save locally (in case of network failure) via `QSettings`:
  ```json
  { "ebookProgress": { "itemId": { "page": 42, "total": 300, "timestamp": 123456 } } }
  ```

#### 7.8.2 Restoring progress
- `[ ]` On opening reader → fetch remote progress from `userMediaProgress`
- `[ ]` Fall back to local stored progress if offline
- `[ ]` Navigate to saved page/chapter on open
- `[ ]` Show "Resume from page X?" prompt if progress > 0 (similar to "Resume" for audio)

#### 7.8.3 Syncing across devices
- `[ ]` Use the existing `progressInterval` timer pattern
- `[ ]` On timer tick → also sync reading progress for open book
- `[ ]` On app foreground / network restore → sync any pending progress updates

### 7.9 Library page — ebook display

- `[ ]` Modify `HomePage.qml` / `LibraryPage.qml` book delegates:
  - Show different icon for ebook vs audiobook
  - Show format badge on the card
  - Show page progress for ebooks
  - Filter/sort by format
- `[ ]` Add "Ebooks" tab in library view (alongside "All", "Series", etc.)

### 7.10 Tests for ebook feature

- `[ ]]` `tests/test_epubparser.cpp`:
  - Parse a minimal EPUB (generate one inline with QZipWriter)
  - Verify OPF metadata extraction (title, author, manifest, spine)
  - Verify TOC extraction
  - Test malformed EPUB handling
- `[ ]` `tests/test_fb2parser.cpp`:
  - Parse a minimal FB2 XML
  - Verify body/section/paragraph extraction
  - Test notes and links
- `[ ]` `tests/test_readingprogress.cpp`:
  - Verify `updateReadingProgress()` serializes correct JSON
  - Verify restore from local + remote
  - Verify conflict resolution (remote newer than local)

### 7.11 Dependencies for ebook support (per platform)

| Library | Linux | Windows | Android | Notes |
|---------|-------|---------|---------|-------|
| `Qt6::WebEngine` | pkg | vcpkg | bundled | Optional; primary renderer |
| `Poppler` (poppler-qt6) | pkg | vcpkg | cross-compile | PDF fallback |
| `libzip` / `quazip` | pkg | vcpkg | cross-compile | EPUB/CBZ |
| `libunrar` | pkg | vcpkg | cross-compile | CBR |

- `[ ]` Document minimal build (no WebEngine, text-only EPUB/FB2) vs full build
- `[ ]` Ensure CMake gracefully skips missing optional deps

---

## Summary: dependency graph

```
Phase 0 (abstractions)
     │
     ▼
Phase 1 (tests) ─── protects all further changes
     │
     ├──────────────────────────────────────────┐
     ▼                                          ▼
Phase 2 (build system) ─── unblocks both ───┐   │
     │                                       │   │
     ├────────────────────┐                  │   │
     ▼                    ▼                  ▼   ▼
Phase 3 (Windows)   Phase 4 (Android)    (both need phase 0 + 1 + 2)
     │                    │
     └────────┬───────────┘
              ▼
        Phase 5 (CI/CD)
              │
              ▼
        Phase 6 (docs)
              │
              ▼
        Phase 7 (ebook reader)
       ┌──────┼──────┐
       ▼      ▼      ▼
    EPUB    PDF    CBZ/FB2
   (core)  (optional) (optional)
```
