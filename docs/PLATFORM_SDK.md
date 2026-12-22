# Platform SDK: внешняя программа → консоль → результат

**25 октября — group + Play:** подготовленные ветки объединены, Pocket Golf
использует один игровой SDK peer для network и account/play. Отдельный новый
менеджер Lobby или канал credentials игре не добавлен. [Игровая серверная
приёмка 2/4/5/8 и границы](evidence/backend-golf-20261025/README.md).

**25 октября — backend play preview:** общий [Play API](../sdk/PLAY.md) подключён
к существующим PlatformHost/BackendAccount. Grants остаются в host; смена owner/
disconnect прекращает старые callbacks и отзывает доступ best effort. Сессии,
результаты и общие таблицы доступны через одну bounded цепочку. Фактические
[проверки](evidence/backend-play-20261025/README.md) не означают установки на
портативки или интеграции экранов в существующие игры.

**25 октября — Backend identity preview.** `BackendAccount` владеет браузерным
входом и защищённой сессией отдельно для каждого local Trainer. PlatformBinding
публикует только `context.account` и `account.get` (`account.identity:1`), без
provider credentials. Смена Player UUID отзывает старые соединения; выдача
серверных grants/доставка revocation events ещё не подключены.
[Контракт и границы](../services/backend/accounts.md). Это исходники/серверная
проверка; установленный SDK на портативках этим проходом не обновляется.
**Подготовка 25 октября:** `network.group: 1` расширяет reliable records до
2–16 участников через отдельные связи хост–клиент. Манифесты и inventory
сохраняют максимальное число мест; снимок запуска содержит неизменный состав
и opaque grants. Windows TLS-проверка 16 участников и обратная совместимость
двухместных приложений пройдены. Это подготовленная ветка, не установленное
обновление. [Контракт](../sdk/NETWORK.md), [стык с параллельным Lobby](SDK_GROUP_LOBBY_HANDOFF.md).

**21 октября 2026.** Первый реализованный вход для #236 и ограниченная часть #237:
локальный versioned bridge, реальный контекст, подписки, один простой тип Start
widget и lifecycle cleanup. [Старт автора](../sdk/README.md) и
[wire contract](../sdk/PROTOCOL.md) — документация для использования; этот файл
фиксирует владение, реализацию и границы проверки. Это не завершение #231/#235–244.

**Уточнение 24 октября:** [native activity/records contract](../sdk/NETWORK.md)
начинается в Lobby: установленная игра видна через декларацию пакета, Ready
не запускает процесс, явный Start организатора запускает игру через обычный
защищённый launch. `activity.register` подключает клиент к выбранной сессии.
Прежний порядок «сначала открыть игру» отменён для всех SDK-игр.
Старым пакетам Artillery/Pong/Snake Arena/Light Cycles нужны новые декларации
и подключение клиента при старте; их прежние релизы этим изменением не мигрированы.
Теперь опубликованы экспериментальные Pocket Artillery, Pong, Snake Arena и
Light Cycles. Их парные SDK/TLS проверки используют локальную сигнализацию;
живой интернет этим не принят. [Доставка 21 октября](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/CRATES77_CATALOGUE.md) включает
SDK/records helper на Odin/Flip, запуск игр и настоящий Timer Start-виджет.
`SdkNetwork` — `LobbyRuntimeService`, а не новый владелец комнат или протокол шифрования.
Он использует неизменённый DS/Vita record helper, private runtime signaling и
существующие prepare/Ready/explicit Start/finish. `SocialController` объединяет
app contributions и runtime catalogue без взаимного перезаписывания.

## Используемые владельцы и точки подключения

24 октября: добавлен [минимальный общий персонаж](SHARED_AVATAR_MINIMUM.md).
`avatar.local:1` выдаёт внешний GLB активного Trainer и события сохранённой
внешности; модель не входит в пакет игры. Редактор/SQLite принадлежат профилю,
Godot-клиент использует этот же локальный bridge. Редактор, SDK и пакет revision 3
доставлены на Odin/Flip. Добавлены `avatar.recipe:1` и фоновый `avatar.resolve`:
Golf обменивается компактными рецептами через существующий канал и привязывает
их к допущенным участникам. Парная локальная TLS-проверка пройдена; живой Fluxer,
интернет и эмоции остаются за пределами этой проверки.

S14 / E22 / F11 предоставляет внешнему процессу необязательный интерфейс к
существующим владельцам. [PlatformBinding](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/src/app/PlatformBinding.h) в точке
композиции читает `TrainerController`, `ShellController`, `AdventureLaunchController`,
`AppsController` и `PowerControl`. Там же определяется новый opaque session ID
при реальном running; selection/preparation не выдаются за игру.

[PlatformHost](../src/platform/sdk/PlatformHost.cpp) обслуживает только local
discovery, протокол и connection-bound регистрации. Он не запускает игры,
не владеет профилем, не пишет saves и не создаёт второго Social/Lobby/Downloads.
Capabilities перечисляют **только подключённые** сервисы. Клиент не получает
provider tokens, paths к ROM/save, wallet rights или возможность вызвать shell.

UI остаётся S04: [ControlsDashboard](../src/features/device/ControlsDashboard.cpp)
принимает plain-data contributions; [ControlWidget](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/src/qml/ControlWidget.qml)
рисует их существующими средствами. Пользователь добавляет widget через нынешний
Edit/Add; одно нажатие приходит как событие приложению. Отдельный сигнал
`contributionActivated` не проходит через system actions и не закрывает
внутриигровой dashboard как неизвестная системная команда.

## Вход / работа / выход

1. Процесс читает приватный local endpoint, согласует protocol version и стабильный
   app ID. Для обычных widgets установка/публикация не обязательны. Мультиплеерная
   игра предварительно объявляется установленным пакетом и запускается из Lobby.
2. Получает snapshot и подписывается на нужные изменения; библиотечная selection
   и live game/session имеют разные поля. Приложение само выбирает capabilities.
3. Регистрирует ограниченный текстовый widget с актуальной context revision.
   Изменение widget с устаревшим контекстом отклоняется, не переадресуется молча.
4. Host владеет placement/input; callback содержит context на момент нажатия.
   Приложение обновляет только свой widget и свои данные.
5. Disconnect/crash/unregister снимают живой вклад. Незавершённый layout edit
   отменяется до удаления объектов; Back не воскрешает widget умершего процесса.
   Расположение отдельно от содержимого сохраняется на reconnect.
6. Смена Trainer отзывает подключение, а не подменяет владельца работающему коду.
   Shell stop и EOF обрабатываются отдельно; прежние callbacks не повторяются.

## Проверка

**Локальное продолжение 21 октября 2026:** `sdk_network` прошёл за 11,12 с:
два внешних Python-клиента через публичный SDK и два настоящих процесса
неизменённого helper обменялись records по pinned TLS/loopback. Проверены
prepare/Ready/explicit Start, consume/ack, отклонение чужого grant, задержка
финального Lobby snapshot, crash cleanup и новая сессия в той же комнате.
Только authenticated provider signaling заменён локальной тестовой связкой;
это не проверка настоящих Fluxer accounts, разных сетей/NAT или игры.
`platform_sdk` (2,63 с), `lobby` (1,87 с) и три целевых Social-проверки прошли:
совместный каталог runtime/apps, ограниченная автоподготовка, Ready только после
подготовки. Отдельный shared-helper installer выполнен в чистый build-каталог;
зависимости/imports прошли, системный Python и эмуляторы не менялись.
`platform_qml_smoke` повторно прошёл за 9,05 с после изменения композиции;
просмотрен реальный кадр виджета с `Activations: 1` и видимым focus.
Повторно собран `traineros` с `BUILD_TESTING=OFF`; startup probe с установленным
shared bundle прошёл: немедленный handshake после discovery, реальные
`lobby.activity`/`network.records` capabilities, no-profile gate для activity и
отсутствие тестового smoke-флага. Это Windows Debug host proof, не ARM-поставка.

**Фактический локальный результат 21 октября 2026:** Windows/UCRT64 Debug,
`platform_sdk` и `controls_dashboard` прошли (2,75 с / 0,25 с);
`platform_qml_smoke` прошёл (12,26 с). Оба кадра просмотрены: текст и focus читаемы,
счётчик меняется с 0 на 1; после аварийного завершения процесса вклад удаляется.
Отдельно собран `traineros` с `BUILD_TESTING=OFF`; startup probe прошёл на обычном
запуске: немедленный handshake после discovery, context/capabilities, no-profile
gate и отсутствие `--platform-smoke-test`. Это всё ещё Debug host build, не release
пакет и не установка на ARM. Публикация endpoint перенесена на рабочий event loop,
чтобы синхронная загрузка QML не вызывала ранний timeout у авторского клиента.

- `platform_sdk`: реальные TCP соединения, version/auth/discovery, конфликт двух
  hosts, неподключённые методы, malformed/oversized input, namespaces, устаревший
  context, subscribe/unsubscribe, отзыв профиля, crash/mid-edit cleanup и layout
  reconnect. Отдельный Python-процесс проходит host widget → callback → изменение
  selection → отзыв профиля через [публичный клиент](../sdk/python/traineros.py).
- `controls_dashboard`: сохранённые проверки built-in управления/редактирования,
  focus, page navigation, cancel и owner isolation.
- `--platform-smoke-test`: изолированная настоящая оболочка с `PlatformBinding`
  запускает публичный Python hello-example отдельным процессом; проверяет
  registration → Add → QML → semantic Confirm → обновление текста через callback
  → завершение процесса/очистку. Снимки показывают реальный widget. Физический
  gamepad/touch этим не проверяется.
- [PlatformSdkStartupProbe](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/tests/PlatformSdkStartupProbe.py): обычная оболочка
  без smoke flags публикует endpoint только после синхронной загрузки QML;
  подключение сразу после discovery должно ответить за обычный client timeout.
  Проверяет capabilities/context и no-profile gate; `--production` дополнительно
  проверяет отсутствие тестового флага в сборке с `BUILD_TESTING=OFF`.

Команды локального воспроизведения:

```sh
cmake -S . -B build/native -DBUILD_TESTING=ON
cmake --build build/native --target trainer_platform_tests trainer_controls_tests traineros --parallel 4
ctest --test-dir build/native -R '^(platform_sdk|controls_dashboard|platform_qml_smoke)$' --output-on-failure
python3 tests/PlatformSdkStartupProbe.py build/native/traineros
```

Первую конфигурацию/toolchain выполнять по [инструкции разработки](DEVELOPMENT.md).
Для Windows добавить `.exe` к исполняемому файлу и использовать `py`.
Для отдельной проверки обычной сборки: configure `-DBUILD_TESTING=OFF`, собрать
`traineros` и запустить тот же startup probe с `--production`.
Для сетевой проверки сначала установить helper по [инструкции](../sdk/NETWORK.md),
передать его Python через `TRAINEROS_TEST_RECORD_PYTHON`, собрать
`trainer_sdk_network_tests` и выполнить `ctest -R '^sdk_network$' --output-on-failure`
в build-каталоге. Без этой зависимости тест явно пропускается, а не подтверждает
транспорт. Startup probe принимает `--network-python` и `--network-helper` для
проверки реальной композиции и дополнительных capabilities обычной оболочки.
QML-тест сохраняет `platform-widget.png` и `platform-activated.png` в
`build/native/screenshots/platform/`; показаны реальный счётчик до/после callback.

Данные для проверок изолированы; endpoint/token/screenshots не входят в Git.
Windows host proof не равен ARM, Gamescope, физическому gamepad/touch или sleep
при работающем эмуляторе. Портативки остаются у владельца; к ним не подключались.

## Оставшиеся входы по Crates

Первый внешний потребитель — [Session Timer](https://github.com/EriArk/crates/tree/main/widgets/session-timer).
При managed запуске путь к endpoint теперь берётся из host XDG до изоляции данных
пакета. `CratesLaunchTests.py` проверяет это настоящим дочерним Linux-процессом,
включая override endpoint; интеграционный тест самого приложения живёт в Crates.
Это не установка SDK на ARM и не приёмка физического ввода.

Новый [разбор потребителей](../sdk/README.md) связывает Crates concepts с host
services. Уже готовый bridge можно расширять по конкретной потребности, сохраняя
один вход и реального владельца каждой операции. Не нужно выдумывать готовые
endpoints для отсутствующего backend.

| Функция | Что ещё нужно подключить / проверить |
| --- | --- |
| Lobby + Network Fabric | Реализованы installed-game discovery, запуск из Lobby, attach и возврат. Прежние 2-peer Windows/ARM проверки сохранены. В отдельной ветке подготовлены reliable records на 2–16 игроков и Windows TLS-проверка 16 участников; это ещё не установленное обновление. Offline admission, direct ICE/unreliable fast path, ARM/интернет для группы и полный real-account цикл открыты |
| GameHub tools / live overlays | Registry/placement/context/input lease для этих slots; Start widget не заменяет их |
| Media / Files / Downloads | Service facade к действующим owners, provider registration, реальные операции/error/cancel; не второй worker или музыкальный сервер |
| System module packages | Проверенная installed identity, lifecycle/autostart/uninstall/update, scopes к чувствительным операциям; app ID пока только namespacing |
| Saves / device/input/capture | Уже существующие protected-service границы и реальные capabilities устройства; никакого произвольного path/command endpoint |
| Results / economy / challenges | Согласованные форматы/validation/authoritative implementation; self-reported данные не становятся наградой |
| Полная авторская приёмка #244 | Четыре независимых network/media/file/tool demos, внешний автор, ARM и supported hosts; один hello-widget их не закрывает |

Конкретные состояния — R098–R101/R106 в [карте готовности](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/FEATURE_READINESS.md).
Это зависимости отдельных функций, без возвращения глобальной очереди.
