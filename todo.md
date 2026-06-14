# Поддержка текстовых книг — todo

## Приоритет: высокий

- [x] **Расширить `updateProgress()` для `currentPage`/`totalPages`**
  Файл: `src/audiobookshelfapi.cpp:550`
  Сейчас шлёт только `duration`, `currentTime`, `isFinished`. Нужно опционально принимать и отправлять `currentPage` и `totalPages` для текстовых книг.

- [x] **Включить синхронизацию прогресса для текстовых книг**
  Файл: `qml/BookDetailPage.qml:358`
  Сейчас `progressTimer` имеет `running: !isEbook` — прогресс текстовых книг никогда не шлётся на сервер.

- [x] **Добавить `currentPage`/`totalPages` в сигнатуру `updateProgress`**
  Файл: `src/audiobookshelfapi.h:56`
  Q_INVOKABLE метод должен принимать опциональные параметры для страниц.

## Приоритет: средний

- [x] **Создать текстовый ридер с Qt WebEngine**
  Файл: `qml/TextBookReader.qml`
  Добавлен встроенный ридер на WebEngineView. PDF/TXT/HTML открываются в WebEngine, остальные форматы — через внешний браузер.

- [x] **Интегрировать ридер в BookDetailPage**
  Файл: `qml/BookDetailPage.qml`
  Заменены кнопки "Open" на "Read", открывающий ридер. Отдельные файлы в списке тоже открываются в ридере.

- [x] **Добавить Qt6 WebEngine в сборку**
  Файл: `CMakeLists.txt`, `src/main.cpp`
  Добавлен `find_package(Qt6WebEngineQuick)`, линковка, `QtWebEngineQuick::initialize()` в main().

## Приоритет: низкий

- [x] **Кэширование текстовых файлов**
  Файл: `src/mediacache.cpp`, `qml/TextBookReader.qml`, `qml/BookDetailPage.qml`
  Кнопка "Cache offline" теперь доступна и для текстовых книг. Ридер предпочитает локальный кэш, если файл закэширован.
