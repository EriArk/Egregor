# Разбор задач OctoFox OS и Crates · 20 декабря 2026

[Общий план](ROADMAP.md) · [Порядок разработки Эгрегора](EGREGORE_ROADMAP_RU.md) · [Сверка веток и PR №285](BRANCHES_RU.md)

**OctoFox OS.** 313 issue, включая 273 открытые, 15 закрытых выполненными и 25 снятых с плана. Среди открытых 2 с меткой now, 5 next, 58 verify, 173 later и 35 без приоритета. Восемь номеров PR исключены. Для Crates ниже отдельный разбор шести issue.

Сверка 20 декабря охватывает все страницы GitHub. По сравнению со срезом 19 декабря изменены №279 и №280, добавлены №303–321. В этих 21 задаче на момент сверки комментариев нет. Для остальных сохранён предыдущий разбор. [Противоречия Эгрегора, решения и различия с кодом](EGREGORE_DECISIONS_RU.md) определяют, где требуется уточнение и что уже можно делать.

21 декабря проверена правка [№313](https://github.com/EriArk/OctoFox-OS/issues/313). Геометрия палуб, обзор, места для механизмов и заводская отделка проверяются для каждой модели. В первую очередь владелец выбрал Wayfarer.

## Где исходное описание может повести не туда

| Номера | Вывод для разработки |
| --- | --- |
| 300, 301, 302, 280, 308 и 312 | №300 отвечает за представление и поиск, №301 за выполнение маршрута, №302 за сведения и права, №308 за физический доступ, №312 за занятый причал и стыковку. Облёт региона не открывает скрытые точки или пассажирскую линию. Сохранить дефект отображения расписаний Linden в очереди №300 до воспроизведения. |
| 299, 280, 297, 298 | 500 предложений ждут проверки источников и применения. Дальний пролёт пока не даёт высадиться. При подборе рецептов и заказов проверять доступность добычи, рабочую снасть и выход без карго. Сохранить старые ключи Нери, экземпляры улова и права на платы. |
| 298, 274, 276 | Немедленное извлечение у правого края полки из Daily 55 [устранено в Daily 56](evidence/2026-12-19-cargo-controls/README.md). Короткое действие открывает работающий трюм, удержание у считывателя снимает плату. Дальше диагностика и совместимые платы. №298 остаётся открытой. |
| 295, 297, 298 | В №295 уже учтена стартовая матрица. Не продавать её повторно новичку. По [решению владельца](EGREGORE_DECISIONS_RU.md#пять-решений-владельца) сохранить [базовую комплектацию](EGREGORE_FLEET_RU.md) и постепенно открывать расширения. Нет отдельного слота кухни и аквариума. Обесточенная окраска не закрывает гардероб. |
| 297, 279, 262, 263 | 19 декабря владелец разделил выдачу и пересмотр цен. [Один раз на аккаунт](evidence/2026-12-19-starter/README.md) начислены 1 000 кредитов и 500 Искр. Повторно при создании кампании не выдавать. [Bison за 460](evidence/2026-12-19-supply/README.md) доступен сразу. Перед изменением цен проверить доходы и покупательную способность. В обменнике исключать подарок и местный доход. |
| 297, 298 | Аварийное топливо описано дважды. Один узел на корабль, один расчёт выхода. [Daily 56](evidence/2026-12-19-daily56/README.md) заменил прямую трату льда камерой с подтверждением. Без трюма доступны личные местные запасы, [тяга и смена в порту](EGREGORE_ROADMAP_RU.md#временные-решения). Остаются полевой сбор в глуши и обучение. |
| 276, 277, 294–296 | Формула Ship / Cargo / Upgrades / Market из старого текста №276 устарела. [Сейчас](../experiences/ship-home/scripts/ship_computer.gd) Systems, Cargo, Market, Clan, Business, Reports. Приёмник существует отдельно. Библиотека внутри энциклопедии, КПК для связи. Старые пути Field Atlas и Field work не восстанавливать. Соблюдать [границы поручения](EGREGORE_PERSISTENT_RU.md#где-проходит-граница-согласия), включая Start. |
| 291, 295, 276 | На практике связать вводный рейс, 15 глав и 14 карьерных путей через факты мира. Сейчас учёт ведётся по 10 направлениям. Не выдавать вторую награду за уже выполненный этап. История, временная заявка симуляции и личный повтор имеют разные последствия. |
| 275, 271, 262–264 | Кухня и магазины уже работают. Заказ другого игрока в кафе, владение проданной окрашенной вещью и один расчёт при обрыве проверяются по отдельности. Сохранить покупку в автономной игре. |
| 278–280, 291, 294 | Четыре места экипажа, приглашение в мир и пассажиры — разные механики. Платёж, присвоение открытия и голосование требуют подтверждения. Не пересылать поток симуляции через домашний API. Не раскрывать в ТВ координаты закрытых мест. |
| 273, 282, 283, 280 | Проверять подсказки, кабину и свет на одном рейсе. Глобальный каталог из 2 062 записей и четыре связанных обычных региона описывают разные возможности. Дальний регион доступен для [одиночного облёта с возвратом](evidence/2026-12-19-playability/README.md). Высадка, первооткрыватель и сетевое присутствие остаются в №280. |
| 281, 284, 286 против 156–159, 188, 224–227 | 45 референсов Desktop в main, изменения в [ветке](BRANCHES_RU.md). Сохранить согласованные корпус и Quick Apps. TV наследует портативную компоновку с масштабом. Рабочие пространства Desktop не включать из-за одного только разрешения экрана. |
| 26, 31, 43, 47, 49, 83–86, 98, 111–112, 127–135, 197, 201, 206–208 | В старых комментариях есть ссылки на более поздние, затем тоже заменённые макеты. Сохранять смысл данных и контекст действий. Не возвращать пять обязательных корневых вкладок, старую пару Worlds или отдельный постоянный GameHub. |
| 132, 172, 179, 209–216, 251 | Наиболее длинное совпадение текста найдено у 132, 172, 179. Общие правила комнаты повторяются, но состав, точка входа и жизненный цикл различаются. Один Online → Lobby. Подготовка после выбора игры автоматическая. Проверять вместе по №135. |
| 135, 186, 187, 255, 259 | На Odin и Flip уже проверяли P2 в Metal Slug X и четыре клиента NES на двух устройствах. Остаются разные сети, независимые аккаунты и восстановление. Обычный netplay, удалённый видеопоток, наблюдение и сетевой режим конкретной игры имеют разные критерии. Не закрывать всё по одному запуску. |
| 51, 57, 61, 92, 95–97, 161, 207, 287 | В обсуждении сохранены отдельные художественные наборы. Не заменять их локальным извлечением. Специфичные данные доступны только при подходящем адаптере. №287 сужает следующий набор до согласованных семейств и точных версий. |
| 11, 39, 69, 120, 281, 288, 290 | Закрытые предложения удалить Steam не возвращать. Сосуществование, добровольный выбор основного рабочего стола и библиотека аккаунта Steam проверяются отдельно. Работающий ярлык возврата не проверяет выбор сессии при загрузке. |
| 70, 71, 118–125, 153–155, 289 | Подписанный каталог Software не собирает системный образ bootc. Указанный в №289 процесс Actions в срезе main отсутствует. Нужны отдельные доказательства загрузки, отката, сохранения данных и восстановления. |
| 252, 253, 254 | Исправление сброса фокуса закрыто. Закрепление выбранной игры и компактный вид остаются отдельными задачами. Добавить проверку сохранения позиции при их изменении. |

## Независимый список Crates

| Задачи | Решение |
| --- | --- |
| [№1](https://github.com/EriArk/crates/issues/1) и [№6](https://github.com/EriArk/crates/issues/6) | Разделять городской Базар, личные клановые территории и точку входа из OS. Ветка исправления интерьеров в main. Для закрытия №6 нужны данные по конкретным помещениям и рендереру, включая вход и выход. |
| [№2](https://github.com/EriArk/crates/issues/2) и [№3](https://github.com/EriArk/crates/issues/3) | Проверить отсечение всей поверхности Companion по углам и отсутствие работы после ухода с Home. Это отдельный виджет оболочки, к спутнице №296 не относится. |
| [№5](https://github.com/EriArk/crates/issues/5) | Проверить соответствие источника, версии и устанавливаемого пакета, фокус Timer и обратную совместимость. Отдельную ветку с мини-играми не считать опубликованным каталогом. |
| [№4](https://github.com/EriArk/crates/issues/4) | Закрыто, исследование вынесено в другой проект. Не возвращать в очередь оболочки. |

## Указатель всех задач OctoFox OS

Сгруппировано по следующей работе. В строках сохранены названия GitHub. Метка отражает решение в трекере, ближайший приоритет в разработке указан в [плане](ROADMAP.md). Проверять устаревание командой `python3 tools/check-roadmap.py` с доступом к GitHub CLI. При изменении перечитать описание, обсуждение и код, затем обновить выводы, строку и дату в её скрытой метке. Команда ничего не публикует и не меняет в трекере.

### Эгрегор · оснащение, расчёты, история, спутница и находки

После Daily 56 сверить на втором корпусе диагностику и штатную заправку. Для каталога сверить источники, полезные действия, цены и перенос старых вещей. [Очередь игры](EGREGORE_ROADMAP_RU.md).

<details><summary>Задач в группе — 7</summary>

- [№291](https://github.com/EriArk/OctoFox-OS/issues/291) · now · Egregore — путь свободного капитана, профессии и организации, своё дело и история освоения Конфедерации <!-- 2026-12-17T19:36:12Z -->
- [№294](https://github.com/EriArk/OctoFox-OS/issues/294) · без метки · Egregore — бортовое телевидение в полёте и салоне, региональные новости и прямой эфир <!-- 2026-12-18T23:59:16Z -->
- [№295](https://github.com/EriArk/OctoFox-OS/issues/295) · без метки · Egregore — основная кампания «Обратный рейс», знакомство со всеми занятиями и видимые последствия действий игрока <!-- 2026-12-19T11:50:45Z -->
- [№296](https://github.com/EriArk/OctoFox-OS/issues/296) · без метки · Egregore — механическая лисичка с восемью щупальцами и парой светящихся рогов, голосом, характером и памятью <!-- 2026-12-19T10:35:05Z -->
- [№297](https://github.com/EriArk/OctoFox-OS/issues/297) · без метки · Egregore — 1 000 кредитов на старте, оплата за время и риск, цены на оснащение и корабли, ссуды капитану <!-- 2026-12-19T11:50:47Z -->
- [№298](https://github.com/EriArk/OctoFox-OS/issues/298) · без метки · Egregore — нижняя палуба как мастерская капитана, безопасная смена плат, диагностика и сменная техника в резервном ангаре <!-- 2026-12-19T11:50:11Z -->
- [№299](https://github.com/EriArk/OctoFox-OS/issues/299) · без метки · Egregore — наполнение мира и единый каталог добычи, рыбалки, материалов, ремёсел и коллекций · 500 идей <!-- 2026-12-19T12:52:21Z -->

</details>

### Эгрегор · корабль, персонаж, профессии

При повторной проверке различать задержку загрузки, смену внешности и владение вещью. Проверить печать, хранение, приготовление и реальный заказ другого игрока. Использовать актуальную раскладку.

<details><summary>Задач в группе — 10</summary>

- [№268](https://github.com/EriArk/OctoFox-OS/issues/268) · verify · \[Bug\] Interactive ship loading screen freezes and stops responding to the gamepad <!-- 2026-12-17T19:36:18Z -->
- [№269](https://github.com/EriArk/OctoFox-OS/issues/269) · verify · \[Bug\] Ship Home fitting station stutters and intermittently replaces the character with a placeholder <!-- 2026-12-17T19:36:20Z -->
- [№270](https://github.com/EriArk/OctoFox-OS/issues/270) · verify · \[Bug\] Ship Home outfit collections are missing from the shared profile wardrobe/catalogue <!-- 2026-12-17T19:36:22Z -->
- [№271](https://github.com/EriArk/OctoFox-OS/issues/271) · next · Market &amp; Wardrobe: blueprint-only ship terminal, finished goods in Bazaar, and one shared character wardrobe <!-- 2026-12-17T19:36:24Z -->
- [№272](https://github.com/EriArk/OctoFox-OS/issues/272) · verify · Ship Home: shared activity-to-ship foundation — living collections, facilities and adventure progression <!-- 2026-12-17T19:36:27Z -->
- [№273](https://github.com/EriArk/OctoFox-OS/issues/273) · verify · Ship Home / Egregore UX: diegetic cockpit and live contextual action guidance (Doom 3-inspired terminals) <!-- 2026-12-17T19:36:30Z -->
- [№274](https://github.com/EriArk/OctoFox-OS/issues/274) · verify · Ship Home UX: SELECT quick access to workstations and interactive furniture / character poses <!-- 2026-12-17T19:36:32Z -->
- [№275](https://github.com/EriArk/OctoFox-OS/issues/275) · later · Cooking &amp; player-owned Bazaar cafés: port Mise, ship kitchen, specialized restaurants and food consumables/buffs <!-- 2026-12-17T19:36:35Z -->
- [№276](https://github.com/EriArk/OctoFox-OS/issues/276) · now · Ship Home / Egregore — game-first UX overhaul: unified OctoFox style, fewer clicks and contextual controller actions <!-- 2026-12-19T11:06:21Z -->
- [№277](https://github.com/EriArk/OctoFox-OS/issues/277) · verify · Ship Home / Egregore — START pause menu, game settings, interactive controller guide and Photo Mode <!-- 2026-12-17T19:36:40Z -->

</details>

### Эгрегор · полёт, мир и сеть

Проверить передачу роли, производство, достижимость и обратный путь. Сверить показания приборов в обоих режимах полёта. [Разбор исходных систем](EGREGORE_DONOR_AUDIT_RU.md).

<details><summary>Задач в группе — 8</summary>

- [№278](https://github.com/EriArk/OctoFox-OS/issues/278) · next · Egregore multiplayer &amp; Multi-Crew — automatic player-hosted worlds, Fluxer invites/voice, crew stations, ship damage/repair and support fighters <!-- 2026-12-17T19:36:43Z -->
- [№279](https://github.com/EriArk/OctoFox-OS/issues/279) · next · Living Egregore — World Director from open-source simulation donors: autonomous NPCs, traffic, ecology, dynamic events and contracts <!-- 2026-12-19T15:13:19Z -->
- [№280](https://github.com/EriArk/OctoFox-OS/issues/280) · next · Egregore — shared world atlas, procedural formations, discovery &amp; colonization, local laws/arenas and Gravity Rush mobility <!-- 2026-12-19T15:08:55Z -->
- [№282](https://github.com/EriArk/OctoFox-OS/issues/282) · verify · Ship Home — functional cockpit redesign: modular diegetic avionics, contextual HUD, pilot lighting and luminous flight/combat VFX <!-- 2026-12-17T19:36:51Z -->
- [№283](https://github.com/EriArk/OctoFox-OS/issues/283) · verify · Egregore — dark space art overhaul: seamless Source currents, layered spatial depth, sky/lighting calibration and handheld rendering <!-- 2026-12-17T19:36:55Z -->
- [№300](https://github.com/EriArk/OctoFox-OS/issues/300) · без метки · Egregore — интерактивный 3D-атлас от кольца до причала, поиск, слои, личные метки и расписания <!-- 2026-12-19T13:42:26Z -->
- [№301](https://github.com/EriArk/OctoFox-OS/issues/301) · без метки · Egregore — навигатор и автопилот, маршрут с остановками, дозаправки, посадка и пассажирские пересадки <!-- 2026-12-19T13:42:28Z -->
- [№302](https://github.com/EriArk/OctoFox-OS/issues/302) · без метки · Egregore — исследование и картография, обмен координатами и превращение открытого прохода в транспортный маршрут <!-- 2026-12-19T13:42:20Z -->

</details>

### Эгрегор · Пилотирование, экспедиции, 3D и высадка

<details><summary>Задач в группе — 7</summary>

- [№303](https://github.com/EriArk/OctoFox-OS/issues/303) · без метки · Egregore — пилотирование и оснащение корабля, охота и перехваты в круизе, космический бой, промышленная добыча и спасательные операции <!-- 2026-12-19T16:54:46Z -->
- [№304](https://github.com/EriArk/OctoFox-OS/issues/304) · без метки · Egregore — пешие экспедиции, магия стихий, оружие и ближний бой, инструменты, обвес костюма, грави-боты и оружейная <!-- 2026-12-19T18:39:02Z -->
- [№305](https://github.com/EriArk/OctoFox-OS/issues/305) · без метки · Egregore — свет, материалы и постобработка, мощные эффекты магии и космического боя, звук, музыка и тактильная отдача <!-- 2026-12-19T19:59:50Z -->
- [№306](https://github.com/EriArk/OctoFox-OS/issues/306) · без метки · Egregore — анимации взаимодействий без телепортаций, пилотское кресло, кормовой ангар и полный цикл выпуска и возврата техники <!-- 2026-12-19T22:13:34Z -->
- [№307](https://github.com/EriArk/OctoFox-OS/issues/307) · без метки · Egregore — переработать 3D-модели мира и техники, собрать библиотеку модулей для генераторов от силуэта до деталей в руках <!-- 2026-12-19T23:14:09Z -->
- [№308](https://github.com/EriArk/OctoFox-OS/issues/308) · без метки · Egregore — открыть дальние регионы для высадки, посадки на произвольную поверхность, стыковки, пешего исследования и возвращения <!-- 2026-12-19T22:47:30Z -->
- [№309](https://github.com/EriArk/OctoFox-OS/issues/309) · без метки · Egregore — оживить острова, порты и руины, связать местные занятия, жителей и истории с последствиями экспедиций <!-- 2026-12-19T22:47:31Z -->

</details>

### Эгрегор · Истории, голоса, порты, флот и приборы

<details><summary>Задач в группе — 5</summary>

- [№310](https://github.com/EriArk/OctoFox-OS/issues/310) · без метки · Egregore — живые квесты вместо перелётов за письмами, разговоры и совместные занятия с чубриками, непрерывная навигация к цели <!-- 2026-12-19T23:14:10Z -->
- [№311](https://github.com/EriArk/OctoFox-OS/issues/311) · без метки · Egregore — локальная голосовая система для бортового компьютера, диспетчеров, лисички, пилотов и ТВ <!-- 2026-12-19T23:14:11Z -->
- [№312](https://github.com/EriArk/OctoFox-OS/issues/312) · без метки · Egregore — полноценная ручная, ассистированная и автоматическая стыковка, диспетчеры и живое портовое движение <!-- 2026-12-19T23:14:10Z -->
- [№313](https://github.com/EriArk/OctoFox-OS/issues/313) · без метки · Egregore — 30 уникальных кораблей игрока: фиксированные корпуса, собственные интерьеры, свободная модульность, окраска и полноценная верфь <!-- 2026-12-20T20:37:23Z -->
- [№314](https://github.com/EriArk/OctoFox-OS/issues/314) · без метки · Egregore — индивидуальные интерфейсы устройств корабля, функциональный минимализм и единый визуальный язык <!-- 2026-12-19T23:38:53Z -->

</details>

### Эгрегор · Спутники, развитие, мирная жизнь и риск

<details><summary>Задач в группе — 7</summary>

- [№315](https://github.com/EriArk/OctoFox-OS/issues/315) · без метки · Egregore — 1–2 универсальных чубрика-спутника: живые помощники капитана, дом, экспедиции и кооператив <!-- 2026-12-19T23:52:57Z -->
- [№316](https://github.com/EriArk/OctoFox-OS/issues/316) · без метки · Egregore — развитие персонажа через мастерство, знания, наставников и новые игровые возможности вместо гринда уровней <!-- 2026-12-19T23:52:58Z -->
- [№317](https://github.com/EriArk/OctoFox-OS/issues/317) · без метки · Egregore — живой канон, культуры обитаемых регионов, история освоения и метафизические загадки без текстовых полотен <!-- 2026-12-19T23:52:58Z -->
- [№318](https://github.com/EriArk/OctoFox-OS/issues/318) · без метки · Egregore — поражение как игровое событие: аварии, эвакуация, спасение, осознанный риск и страхование <!-- 2026-12-19T23:52:59Z -->
- [№319](https://github.com/EriArk/OctoFox-OS/issues/319) · без метки · Egregore — мирная жизнь и досуг: фестивали, хобби, совместные развлечения, коллекции и гости <!-- 2026-12-19T23:55:06Z -->
- [№320](https://github.com/EriArk/OctoFox-OS/issues/320) · без метки · Egregore — крупные исследуемые комплексы: подземелья, заброшенные станции, колоссы и полноценные экспедиции с корабля <!-- 2026-12-19T23:55:06Z -->
- [№321](https://github.com/EriArk/OctoFox-OS/issues/321) · без метки · Egregore — собственная недвижимость, домашние порты, мастерские, участки, аванпосты и частные станции <!-- 2026-12-19T23:55:07Z -->

</details>

### Базар, цены и поддержка

Отделить игровые кредиты, Искры, мастерство и поддержку. Проверить возврат после ссылки без сети, повтор выплаты и одну сделку с обрывом.

<details><summary>Задач в группе — 6</summary>

- [№262](https://github.com/EriArk/OctoFox-OS/issues/262) · later · Economy: Mastery, Sparks, Crates spending and retroactive Patreon bonuses <!-- 2026-11-28T17:14:51Z -->
- [№263](https://github.com/EriArk/OctoFox-OS/issues/263) · later · Bazaar economy: system shops, player trading and shared Crates entitlements <!-- 2026-11-28T17:14:50Z -->
- [№264](https://github.com/EriArk/OctoFox-OS/issues/264) · later · Online Bazaar: official/player worlds and room-linked Crates game launch <!-- 2026-11-28T17:14:50Z -->
- [№265](https://github.com/EriArk/OctoFox-OS/issues/265) · later · Patreon support: OAuth linking, verified tiers and retroactive Sparks bonuses <!-- 2026-11-28T17:14:49Z -->
- [№266](https://github.com/EriArk/OctoFox-OS/issues/266) · verify · Credits links: verify physical input and offline browser return <!-- 2026-11-28T18:43:02Z -->
- [№267](https://github.com/EriArk/OctoFox-OS/issues/267) · verify · Art direction: refine collection artwork and explore low-poly Crates without losing the playful UI <!-- 2026-11-28T18:43:04Z -->

</details>

### Desktop, ТВ и режим установки

Сохранить консольную раскладку. Отдельная сессия, масштаб, установка и управление библиотекой не заменяют друг друга. [Разделение веток](BRANCHES_RU.md).

<details><summary>Задач в группе — 12</summary>

- [№156](https://github.com/EriArk/OctoFox-OS/issues/156) · later · TV UI foundation: introduce a real ten-foot responsive layout system, not 960x540 stretching <!-- 2026-11-28T17:17:47Z -->
- [№157](https://github.com/EriArk/OctoFox-OS/issues/157) · later · TV UX: redesign Home, libraries, Crates, Social and game overlays for couch viewing <!-- 2026-11-28T17:17:47Z -->
- [№158](https://github.com/EriArk/OctoFox-OS/issues/158) · later · TV input UX: reliable D-pad/remote focus, text entry and accessibility at ten feet <!-- 2026-11-28T17:17:46Z -->
- [№159](https://github.com/EriArk/OctoFox-OS/issues/159) · later · TV display profiles: external screen, docked mode and safe transition without host takeover <!-- 2026-11-28T17:17:46Z -->
- [№160](https://github.com/EriArk/OctoFox-OS/issues/160) · later · Acceptance: independent image/software updates and true handheld/TV parity across install modes <!-- 2026-11-28T17:17:46Z -->
- [№193](https://github.com/EriArk/OctoFox-OS/issues/193) · later · Display foundation: render TrainerOS at native output resolution with responsive density <!-- 2026-11-28T18:40:42Z -->
- [№281](https://github.com/EriArk/OctoFox-OS/issues/281) · без метки · OctoFox Desktop — standalone gaming session, adaptive shell, contextual mouse panels, Workspace/Overlay and unified system settings <!-- 2026-11-30T06:46:45Z -->
- [№284](https://github.com/EriArk/OctoFox-OS/issues/284) · без метки · OctoFox Desktop — chassis refinement, customizable Home Dashboard and adaptive PC layouts (strict Handheld/TV isolation) <!-- 2026-12-03T11:36:04Z -->
- [№286](https://github.com/EriArk/OctoFox-OS/issues/286) · без метки · Desktop UX redesign — living owner-approved screen-by-screen specification <!-- 2026-12-05T02:12:55Z -->
- [№288](https://github.com/EriArk/OctoFox-OS/issues/288) · без метки · Installer: optional exclusive OctoFox Desktop + Steam Gaming Mode, safe removal of other DEs <!-- 2026-12-05T13:18:40Z -->
- [№289](https://github.com/EriArk/OctoFox-OS/issues/289) · без метки · CI / OTA: automatically build signed OctoFox ARM64 bootc images when Armada updates <!-- 2026-12-05T13:43:55Z -->
- [№290](https://github.com/EriArk/OctoFox-OS/issues/290) · без метки · Steam integration v2 — full account library, install/update, achievements, playtime and Desktop support <!-- 2026-12-05T14:13:14Z -->

</details>

### Выпуск, загрузка и восстановление

Проследить чистую установку, существующую установку, восстановление, обновление без потери данных, удаление и сохранность соседних систем. Уточнять, к какому каналу относится проверка.

<details><summary>Задач в группе — 19</summary>

- [№2](https://github.com/EriArk/OctoFox-OS/issues/2) · later · Domain: remove duplicate progress/integration ownership before persistence becomes real <!-- 2026-11-28T17:20:40Z -->
- [№40](https://github.com/EriArk/OctoFox-OS/issues/40) · later · Help: add a complete offline TrainerOS guide with BIOS, ROM, media and recovery instructions <!-- 2026-11-28T17:20:01Z -->
- [№41](https://github.com/EriArk/OctoFox-OS/issues/41) · later · Boot experience: replace Armada branding with a seamless TrainerOS device-style startup sequence <!-- 2026-11-28T17:20:00Z -->
- [№70](https://github.com/EriArk/OctoFox-OS/issues/70) · later · Distribution: build a reproducible TrainerOS system image on top of ArmadaOS <!-- 2026-11-28T17:19:23Z -->
- [№71](https://github.com/EriArk/OctoFox-OS/issues/71) · later · Prepared-image OS updates: base Linux OTA independent of TrainerOS Software <!-- 2026-11-28T17:19:22Z -->
- [№115](https://github.com/EriArk/OctoFox-OS/issues/115) · verify · Public release: choose the TrainerOS code license and complete redistribution notices <!-- 2026-11-28T18:41:25Z -->
- [№116](https://github.com/EriArk/OctoFox-OS/issues/116) · verify · Public assets: review redistribution rights and prepare an original showcase set <!-- 2026-11-28T17:14:30Z -->
- [№117](https://github.com/EriArk/OctoFox-OS/issues/117) · verify · Developer onboarding: reproduce a clean source checkout without private machine state <!-- 2026-11-28T17:14:30Z -->
- [№118](https://github.com/EriArk/OctoFox-OS/issues/118) · later · Distribution: add a convergent TrainerOS installer for SteamOS and Bazzite <!-- 2026-11-28T18:39:35Z -->
- [№119](https://github.com/EriArk/OctoFox-OS/issues/119) · later · Distribution: independent image and TrainerOS software release manifests and ownership <!-- 2026-11-28T17:18:24Z -->
- [№120](https://github.com/EriArk/OctoFox-OS/issues/120) · later · Platform: install TrainerOS as an isolated gaming session on SteamOS/Bazzite <!-- 2026-11-28T17:18:23Z -->
- [№121](https://github.com/EriArk/OctoFox-OS/issues/121) · later · Runtimes: deploy a TrainerOS-owned emulator stack on SteamOS and Bazzite <!-- 2026-11-28T17:18:22Z -->
- [№122](https://github.com/EriArk/OctoFox-OS/issues/122) · later · Installer: add idempotent preflight and convergence for SteamOS/Bazzite hosts <!-- 2026-11-28T17:18:22Z -->
- [№123](https://github.com/EriArk/OctoFox-OS/issues/123) · later · Maintenance: audit and repair TrainerOS after host OS updates <!-- 2026-11-28T17:18:21Z -->
- [№124](https://github.com/EriArk/OctoFox-OS/issues/124) · later · Distribution: add clean TrainerOS uninstall without touching user games or the host OS <!-- 2026-11-28T17:18:20Z -->
- [№125](https://github.com/EriArk/OctoFox-OS/issues/125) · later · Acceptance: prove image and installer converge to the same TrainerOS experience <!-- 2026-11-28T18:39:37Z -->
- [№153](https://github.com/EriArk/OctoFox-OS/issues/153) · later · Release architecture: separate Linux image, TrainerOS Software and Crates project updates <!-- 2026-11-28T18:39:55Z -->
- [№154](https://github.com/EriArk/OctoFox-OS/issues/154) · verify · TrainerOS Software: signed cross-distro updater independent of system image <!-- 2026-11-28T18:39:58Z -->
- [№155](https://github.com/EriArk/OctoFox-OS/issues/155) · later · Settings UX: show separate System Image, TrainerOS Software and game updates <!-- 2026-11-28T18:40:00Z -->

</details>

### Контроллер, питание и диагностика

Проверить профиль из коробки, сон и возврат после смены контроллера. В диагностике сохранять модель и версию без секретов.

<details><summary>Задач в группе — 6</summary>

- [№77](https://github.com/EriArk/OctoFox-OS/issues/77) · verify · Controller: add device profiles, remapping, dead-zone and calibration controls <!-- 2026-11-28T17:14:33Z -->
- [№78](https://github.com/EriArk/OctoFox-OS/issues/78) · later · Platform: reusable device, external-display and TV presentation profiles <!-- 2026-11-28T17:19:19Z -->
- [№79](https://github.com/EriArk/OctoFox-OS/issues/79) · later · Power lifecycle: support reliable lid close, sleep and wake on handheld devices <!-- 2026-11-28T17:19:18Z -->
- [№80](https://github.com/EriArk/OctoFox-OS/issues/80) · verify · System UX: add a runtime and BIOS readiness center <!-- 2026-11-28T17:14:32Z -->
- [№81](https://github.com/EriArk/OctoFox-OS/issues/81) · later · Diagnostics: add a privacy-safe system health and support bundle <!-- 2026-11-28T17:19:06Z -->
- [№192](https://github.com/EriArk/OctoFox-OS/issues/192) · later · Controller UX foundation: spatial focus on every screen and right-stick scrolling <!-- 2026-11-28T17:16:55Z -->

</details>

### Знакомство и профили

Сверить новый и существующий аккаунт, смену пользователя, перенос и разделение личности игрока и прогресса. Программы должны открываться без входа.

<details><summary>Задач в группе — 7</summary>

- [№12](https://github.com/EriArk/OctoFox-OS/issues/12) · later · Accounts: promote RetroAchievements login to a global TrainerOS account service <!-- 2026-11-28T17:20:38Z -->
- [№19](https://github.com/EriArk/OctoFox-OS/issues/19) · verify · Onboarding: add a controller-first first-run Trainer registration wizard <!-- 2026-11-28T18:37:57Z -->
- [№20](https://github.com/EriArk/OctoFox-OS/issues/20) · later · Accounts: support multiple switchable Trainer profiles with local PIN protection <!-- 2026-11-28T18:41:13Z -->
- [№26](https://github.com/EriArk/OctoFox-OS/issues/26) · verify · Power and player switching: verify confirmed actions and return focus <!-- 2026-11-28T18:41:15Z -->
- [№72](https://github.com/EriArk/OctoFox-OS/issues/72) · verify · Onboarding: add first-boot device setup around the existing Trainer registration flow <!-- 2026-11-28T18:38:54Z -->
- [№73](https://github.com/EriArk/OctoFox-OS/issues/73) · later · Trainer accounts: export and restore a portable local Trainer backup <!-- 2026-11-28T17:19:21Z -->
- [№178](https://github.com/EriArk/OctoFox-OS/issues/178) · later · Player identity vs game progression: decouple universal Trainer profile from adapter-specific history <!-- 2026-11-28T18:40:28Z -->

</details>

### Оболочка и контекст действий

Проверить одно действие от вызова до возврата фокуса. Различать Home, Start, Select оболочки и меню отдельной игры. Сохранить утверждённые переходы.

<details><summary>Задач в группе — 22</summary>

- [№15](https://github.com/EriArk/OctoFox-OS/issues/15) · later · Home game card: verify exit capture, fallback and selected-game identity <!-- 2026-11-28T18:41:09Z -->
- [№27](https://github.com/EriArk/OctoFox-OS/issues/27) · later · Visual polish: make shell frames, system panels and Start menu feel like physical device controls <!-- 2026-11-28T17:20:19Z -->
- [№34](https://github.com/EriArk/OctoFox-OS/issues/34) · later · Visual QA: audit every feature screen for polish, balance and elegant composition <!-- 2026-11-28T17:20:18Z -->
- [№35](https://github.com/EriArk/OctoFox-OS/issues/35) · later · Start menu: add quick volume and screen-brightness sliders <!-- 2026-11-28T17:20:04Z -->
- [№36](https://github.com/EriArk/OctoFox-OS/issues/36) · later · Settings: add selectable ambient music and UI sound themes <!-- 2026-11-28T17:20:04Z -->
- [№37](https://github.com/EriArk/OctoFox-OS/issues/37) · later · Settings: add charger-connect haptics with safe power-state debouncing <!-- 2026-11-28T17:20:03Z -->
- [№38](https://github.com/EriArk/OctoFox-OS/issues/38) · later · Settings: expose RGB lighting through Armada capability integration <!-- 2026-11-28T17:20:02Z -->
- [№88](https://github.com/EriArk/OctoFox-OS/issues/88) · later · UX: simplify Back semantics and declutter controller hints <!-- 2026-11-28T17:19:04Z -->
- [№112](https://github.com/EriArk/OctoFox-OS/issues/112) · later · Home button: add an adaptive activity overlay with game appearance presets, without duplicating Start <!-- 2026-11-28T17:18:26Z -->
- [№167](https://github.com/EriArk/OctoFox-OS/issues/167) · verify · UX foundation: universal Options, contextual Select and active-game multitasking <!-- 2026-11-28T18:40:10Z -->
- [№168](https://github.com/EriArk/OctoFox-OS/issues/168) · verify · Shell Options: replace the compact Home menu with a large universal activity surface <!-- 2026-11-28T18:40:13Z -->
- [№169](https://github.com/EriArk/OctoFox-OS/issues/169) · later · Select UX: context actions for the focused object and current TrainerOS screen <!-- 2026-11-28T17:17:16Z -->
- [№170](https://github.com/EriArk/OctoFox-OS/issues/170) · verify · Game Options: large artwork-led overlay for the actual running game session <!-- 2026-11-28T17:14:11Z -->
- [№171](https://github.com/EriArk/OctoFox-OS/issues/171) · verify · Game multitasking: minimize a live game, safely pause when supported, and return <!-- 2026-11-28T17:14:10Z -->
- [№185](https://github.com/EriArk/OctoFox-OS/issues/185) · later · System keyboard: preserve TrainerOS styling while replacing A-Z grid with QWERTY and language picker <!-- 2026-11-28T18:40:32Z -->
- [№188](https://github.com/EriArk/OctoFox-OS/issues/188) · verify · Home v2: three-zone console dashboard with an adapter-owned game showcase <!-- 2026-11-28T18:40:37Z -->
- [№189](https://github.com/EriArk/OctoFox-OS/issues/189) · verify · Home chat shortcuts and footer inbox: unread state, focus and privacy <!-- 2026-11-28T18:41:40Z -->
- [№190](https://github.com/EriArk/OctoFox-OS/issues/190) · later · Home v2: verified recent-achievements icon strip and details <!-- 2026-11-28T17:16:55Z -->
- [№191](https://github.com/EriArk/OctoFox-OS/issues/191) · later · Launch/Home context: follow the actually started game and keep global Y recents honest <!-- 2026-11-28T17:16:55Z -->
- [№194](https://github.com/EriArk/OctoFox-OS/issues/194) · later · Docs: reconcile current shell routes and retire conflicting navigation instructions <!-- 2026-11-28T18:40:45Z -->
- [№233](https://github.com/EriArk/OctoFox-OS/issues/233) · verify · Start v2: full-screen widget dashboard for QuickActions and Extensions <!-- 2026-11-28T18:42:37Z -->
- [№234](https://github.com/EriArk/OctoFox-OS/issues/234) · later · Settings v2: six-section controller-first UI, Light/Dark, software management and update ownership <!-- 2026-11-28T18:42:39Z -->

</details>

### Программы и быстрый доступ

Проверить запуск, закрепление, сворачивание, восстановление и закрытие с физического контроллера. Quick Apps не перестраивать по промежуточным макетам.

<details><summary>Задач в группе — 8</summary>

- [№224](https://github.com/EriArk/OctoFox-OS/issues/224) · later · Apps workspace: four Apps sections and integration with the current shell <!-- 2026-11-28T18:42:26Z -->
- [№225](https://github.com/EriArk/OctoFox-OS/issues/225) · verify · Apps v2: desktop-app grid, iOS-style folders, search, Steam-game exclusion and hidden items <!-- 2026-11-28T18:42:28Z -->
- [№226](https://github.com/EriArk/OctoFox-OS/issues/226) · verify · Quick Apps v2: physical bottom-right dock with macOS behavior, pinned/running split and drag <!-- 2026-11-28T17:14:06Z -->
- [№227](https://github.com/EriArk/OctoFox-OS/issues/227) · verify · TrainerOS global controls: X Quick Apps, Y game drawer and safe focus-loss popup behavior <!-- 2026-11-28T17:13:54Z -->
- [№228](https://github.com/EriArk/OctoFox-OS/issues/228) · verify · Apps AP01 completion: real external app lifecycle and visible Home/touch controls over Gamescope <!-- 2026-11-28T18:42:30Z -->
- [№229](https://github.com/EriArk/OctoFox-OS/issues/229) · verify · Apps / Files: embedded lightweight file manager with Browser-style controls and unified tasks <!-- 2026-11-28T18:42:31Z -->
- [№230](https://github.com/EriArk/OctoFox-OS/issues/230) · verify · Apps / Browser: compact auto-hiding chrome, controller web input and shared segmented Downloads <!-- 2026-11-28T18:42:33Z -->
- [№232](https://github.com/EriArk/OctoFox-OS/issues/232) · later · Apps acceptance: real-device lifecycle, current shell routes and regressions <!-- 2026-11-28T18:42:35Z -->

</details>

### Библиотека, виды и достижения

Сверить один идентификатор в каталоге, недавних играх, профиле и истории. Не выдавать локальные достижения за подтверждённые.

<details><summary>Задач в группе — 16</summary>

- [№16](https://github.com/EriArk/OctoFox-OS/issues/16) · later · Worlds: replace the Adventure Record emblem with wheel / marquee game artwork <!-- 2026-11-28T18:37:54Z -->
- [№17](https://github.com/EriArk/OctoFox-OS/issues/17) · later · Media: add a shared Adventure artwork provider for wheel, marquee, boxart and screenshots <!-- 2026-11-28T17:20:23Z -->
- [№24](https://github.com/EriArk/OctoFox-OS/issues/24) · later · RetroAchievements: clearly distinguish earned achievements from locked/unknown records <!-- 2026-11-28T17:20:21Z -->
- [№25](https://github.com/EriArk/OctoFox-OS/issues/25) · later · RetroAchievements: show an in-universe unlock banner and play a short TrainerOS jingle <!-- 2026-11-28T17:20:20Z -->
- [№29](https://github.com/EriArk/OctoFox-OS/issues/29) · later · Media: add delayed ScreenScraper video previews inside selected-game panels <!-- 2026-11-28T17:20:19Z -->
- [№48](https://github.com/EriArk/OctoFox-OS/issues/48) · later · Profile achievements: match awards to the selected game and verified account <!-- 2026-11-28T18:41:19Z -->
- [№65](https://github.com/EriArk/OctoFox-OS/issues/65) · verify · Add native ScreenScraper integration for all supported platforms <!-- 2026-11-28T17:14:34Z -->
- [№87](https://github.com/EriArk/OctoFox-OS/issues/87) · later · UX: make A launch the selected game immediately in both Pokémon Worlds and Multiverse <!-- 2026-11-28T17:19:05Z -->
- [№197](https://github.com/EriArk/OctoFox-OS/issues/197) · verify · Games v2: one root with collection ribbon and horizontally scrolling platform grid <!-- 2026-11-28T18:40:48Z -->
- [№198](https://github.com/EriArk/OctoFox-OS/issues/198) · verify · Games browser: Wheel, List, Shelves and Grid views with shared game identity <!-- 2026-11-28T18:40:50Z -->
- [№199](https://github.com/EriArk/OctoFox-OS/issues/199) · verify · Games collections: expressive rule builder, preview and manual overrides <!-- 2026-11-28T18:40:53Z -->
- [№200](https://github.com/EriArk/OctoFox-OS/issues/200) · verify · Y / Recent games drawer: add Favorites as a second source, keep the existing chassis panel <!-- 2026-11-28T18:41:42Z -->
- [№202](https://github.com/EriArk/OctoFox-OS/issues/202) · later · Profile: per-game timeline and screenshots with correct account and game identity <!-- 2026-11-28T18:41:44Z -->
- [№203](https://github.com/EriArk/OctoFox-OS/issues/203) · verify · Profile Screens: gallery, fullscreen return and verified event deep links <!-- 2026-11-28T18:41:46Z -->
- [№204](https://github.com/EriArk/OctoFox-OS/issues/204) · later · RetroAchievements: automatic clean gameplay screenshot on verified live unlock <!-- 2026-11-28T17:15:51Z -->
- [№205](https://github.com/EriArk/OctoFox-OS/issues/205) · later · Profile achievements: collectible trophy cards and verified details <!-- 2026-11-28T18:41:47Z -->

</details>

### Игры на ПК и интеграции

Проверять установленную игру, импорт, префикс, Steam и возврат в оболочку по отдельности. Наличие интеграции не подтверждает перенос полного внешнего продукта.

<details><summary>Задач в группе — 7</summary>

- [№69](https://github.com/EriArk/OctoFox-OS/issues/69) · verify · Multiverse: integrate the local Steam library without replacing Steam itself <!-- 2026-11-28T18:38:51Z -->
- [№246](https://github.com/EriArk/OctoFox-OS/issues/246) · later · Epic: PC games in Games — installer, portable imports, compatibility and default LAN Lobby <!-- 2026-11-28T18:42:43Z -->
- [№247](https://github.com/EriArk/OctoFox-OS/issues/247) · later · PC Games: first-class Games → PC library source, registration and launch lifecycle <!-- 2026-11-28T18:42:45Z -->
- [№248](https://github.com/EriArk/OctoFox-OS/issues/248) · verify · PC Games: installer wizard for EXE/MSI and supported Linux installers (Faugus-style) <!-- 2026-11-28T18:42:46Z -->
- [№249](https://github.com/EriArk/OctoFox-OS/issues/249) · later · PC Games: import ZIP/7Z/RAR or an existing portable game folder <!-- 2026-11-28T18:42:48Z -->
- [№250](https://github.com/EriArk/OctoFox-OS/issues/250) · verify · PC Games: per-game Wine/Proton/FEX compatibility and dependency manager <!-- 2026-11-28T18:42:50Z -->
- [№258](https://github.com/EriArk/OctoFox-OS/issues/258) · later · Roadmap: port AbyssME to Linux and integrate it as a TrainerOS emulator <!-- 2026-11-28T17:14:52Z -->

</details>

### Адаптеры и сохранения

От общей границы SDK перейти к одному проверенному изданию из №287. Проверять несовпадение версии, загрузку без адаптера и сохранность пользовательского прогресса.

<details><summary>Задач в группе — 16</summary>

- [№4](https://github.com/EriArk/OctoFox-OS/issues/4) · verify · Domain: keep Worlds extensible and data-driven beyond the initial nine main regions <!-- 2026-11-28T18:41:07Z -->
- [№42](https://github.com/EriArk/OctoFox-OS/issues/42) · later · Save integration: build a per-title capability framework and validate games ROM-by-ROM <!-- 2026-11-28T17:20:00Z -->
- [№49](https://github.com/EriArk/OctoFox-OS/issues/49) · verify · Launch lifecycle: keep ordinary saves and confirm saving only after explicit Exit game <!-- 2026-11-28T17:14:35Z -->
- [№50](https://github.com/EriArk/OctoFox-OS/issues/50) · later · Save research: collect verified public 100% Pokémon saves for ROM-by-ROM reverse engineering <!-- 2026-11-28T17:19:44Z -->
- [№75](https://github.com/EriArk/OctoFox-OS/issues/75) · later · Save safety: add a global read-only game-integration mode <!-- 2026-11-28T17:19:20Z -->
- [№76](https://github.com/EriArk/OctoFox-OS/issues/76) · later · Trainer saves: isolate ordinary saves across officially supported runtimes <!-- 2026-11-28T17:19:20Z -->
- [№90](https://github.com/EriArk/OctoFox-OS/issues/90) · later · UX/Architecture: evolve Multiverse into franchise packs with adaptive game experiences <!-- 2026-11-28T17:19:03Z -->
- [№92](https://github.com/EriArk/OctoFox-OS/issues/92) · later · Adapters: define a versioned installable game-adapter package format <!-- 2026-11-28T17:19:02Z -->
- [№93](https://github.com/EriArk/OctoFox-OS/issues/93) · later · Trust: bind managed saves to Trainer identity with signed provenance and lineage <!-- 2026-11-28T18:39:14Z -->
- [№94](https://github.com/EriArk/OctoFox-OS/issues/94) · later · Trust: define a verified Adventure session policy for anti-cheat-sensitive interactions <!-- 2026-11-28T18:39:16Z -->
- [№174](https://github.com/EriArk/OctoFox-OS/issues/174) · verify · Experience architecture: adapter-owned GameHub screens, Home composition and verified capabilities <!-- 2026-11-28T18:40:18Z -->
- [№175](https://github.com/EriArk/OctoFox-OS/issues/175) · later · Adapter workspace: navigation, capabilities and contextual actions <!-- 2026-11-28T18:41:29Z -->
- [№176](https://github.com/EriArk/OctoFox-OS/issues/176) · later · Pokémon experience extraction: encapsulate Companions, Center and game progress outside the core shell <!-- 2026-11-28T18:40:23Z -->
- [№177](https://github.com/EriArk/OctoFox-OS/issues/177) · later · Generic games: Home and Profile fallback without an adapter tab <!-- 2026-11-28T18:41:31Z -->
- [№207](https://github.com/EriArk/OctoFox-OS/issues/207) · later · Experience Adapter v3: redesign adapter contract, integration points and Pokémon implementation <!-- 2026-11-28T18:41:52Z -->
- [№287](https://github.com/EriArk/OctoFox-OS/issues/287) · без метки · Game adapters — RPG, loot and deck-building experiences (approved concepts and exact-build research) <!-- 2026-12-05T02:12:43Z -->

</details>

### Коллекции и графика адаптеров

Учитывать комментарии к №47, 51, 57 и 61. Сверять фактическое происхождение изображения, права показа, распознавание коллекции и состояние без ресурса.

<details><summary>Задач в группе — 24</summary>

- [№10](https://github.com/EriArk/OctoFox-OS/issues/10) · later · Pokémon Center: add verified paid party healing through save providers <!-- 2026-11-28T18:37:50Z -->
- [№13](https://github.com/EriArk/OctoFox-OS/issues/13) · later · Pokédex: add a user-installed classic official-art pack with safe caching and provenance <!-- 2026-11-28T17:20:37Z -->
- [№14](https://github.com/EriArk/OctoFox-OS/issues/14) · later · Pokédex: add a dedicated Caught collection with per-Pokémon provenance <!-- 2026-11-28T17:20:25Z -->
- [№44](https://github.com/EriArk/OctoFox-OS/issues/44) · later · Pokémon Center: make Party, Storage and save services a first-class companion screen <!-- 2026-11-28T18:38:13Z -->
- [№45](https://github.com/EriArk/OctoFox-OS/issues/45) · later · Pokémon Center: add Bluetooth Link Counter trading and in-game-currency sales between TrainerOS devices <!-- 2026-11-28T17:19:58Z -->
- [№46](https://github.com/EriArk/OctoFox-OS/issues/46) · later · Pokédex: make the selected Adventure save the primary Seen/Caught source <!-- 2026-11-28T18:38:16Z -->
- [№47](https://github.com/EriArk/OctoFox-OS/issues/47) · later · Hall of Fame: turn it into a save-backed Journey Record with badges, milestones and Champion snapshots <!-- 2026-11-28T18:38:18Z -->
- [№51](https://github.com/EriArk/OctoFox-OS/issues/51) · later · Pokédex/Party: add PMDCollab animated sprites and portraits with per-artist attribution <!-- 2026-11-28T17:19:43Z -->
- [№52](https://github.com/EriArk/OctoFox-OS/issues/52) · later · Visual system: add a lightweight living-party behavior layer for Home and Party Playroom <!-- 2026-11-28T18:38:22Z -->
- [№53](https://github.com/EriArk/OctoFox-OS/issues/53) · later · Pokémon Center: keep Party as a practical management screen and add a Party Playroom entry <!-- 2026-11-28T18:38:25Z -->
- [№54](https://github.com/EriArk/OctoFox-OS/issues/54) · later · Pokémon Center: add a Party Playroom with petting, social interactions and portrait reactions <!-- 2026-11-28T18:38:27Z -->
- [№55](https://github.com/EriArk/OctoFox-OS/issues/55) · later · Party Playroom: add a generation-aware read-only Practice Battle sandbox <!-- 2026-11-28T18:38:29Z -->
- [№56](https://github.com/EriArk/OctoFox-OS/issues/56) · later · Worlds: give large region cards schematic environmental backgrounds and split variants <!-- 2026-11-28T17:19:40Z -->
- [№57](https://github.com/EriArk/OctoFox-OS/issues/57) · later · Artwork packs: define a stable installable Pokémon artwork-pack format and Settings manager <!-- 2026-11-28T18:38:31Z -->
- [№59](https://github.com/EriArk/OctoFox-OS/issues/59) · later · Artwork Pack Studio: create a Windows/Linux visual pack editor for artists <!-- 2026-11-28T18:38:36Z -->
- [№61](https://github.com/EriArk/OctoFox-OS/issues/61) · later · Finish the artwork-pack pipeline after the completed PC and Flip bootstraps <!-- 2026-11-28T18:41:21Z -->
- [№64](https://github.com/EriArk/OctoFox-OS/issues/64) · later · Badges: replace crystal placeholders with game-accurate licensed League badge SVG sets <!-- 2026-11-28T17:19:25Z -->
- [№68](https://github.com/EriArk/OctoFox-OS/issues/68) · later · Pokémon Center: add progression-aware Shops &amp; Traders (Emerald first) <!-- 2026-11-28T18:38:49Z -->
- [№74](https://github.com/EriArk/OctoFox-OS/issues/74) · later · Adventure UX: show the verified TrainerOS capability level for each game <!-- 2026-11-28T17:19:21Z -->
- [№82](https://github.com/EriArk/OctoFox-OS/issues/82) · later · Pokémon integration: deliver a second full semantic game vertical after Emerald <!-- 2026-11-28T17:19:06Z -->
- [№95](https://github.com/EriArk/OctoFox-OS/issues/95) · later · Adapters: add optional exact-build ROM asset extraction modules at the final integration stage <!-- 2026-11-28T17:19:00Z -->
- [№96](https://github.com/EriArk/OctoFox-OS/issues/96) · later · Assets: add a local ROM-derived asset cache and semantic provider with safe fallbacks <!-- 2026-11-28T17:18:59Z -->
- [№97](https://github.com/EriArk/OctoFox-OS/issues/97) · later · Assets: perform the final ROM-native visual migration only after current artwork and adapter work is complete <!-- 2026-11-28T17:18:47Z -->
- [№161](https://github.com/EriArk/OctoFox-OS/issues/161) · verify · Artwork: ship a cuboid creature fallback pack for the first alpha <!-- 2026-11-28T18:40:03Z -->

</details>

### Лобби и запуск

Вести общую матрицу по №135. Пройти выбор, приглашение, подготовку, готовность, слоты, управление и возврат. Исключить повтор исправленного №252.

<details><summary>Задач в группе — 17</summary>

- [№131](https://github.com/EriArk/OctoFox-OS/issues/131) · later · Multiplayer UX: replace transport-first invites with one people-first Play Together flow <!-- 2026-11-28T18:39:48Z -->
- [№132](https://github.com/EriArk/OctoFox-OS/issues/132) · verify · Lobby players: roster, owner-approved seat requests, automatic readiness and rejoin <!-- 2026-11-28T17:14:29Z -->
- [№135](https://github.com/EriArk/OctoFox-OS/issues/135) · next · Lobby end-to-end acceptance: online/local room, vote, Ready, gameplay and return <!-- 2026-11-28T18:39:51Z -->
- [№172](https://github.com/EriArk/OctoFox-OS/issues/172) · later · Play Together context entries: invite from Home game card, library, chat or live game <!-- 2026-11-28T18:40:16Z -->
- [№179](https://github.com/EriArk/OctoFox-OS/issues/179) · later · Online Lobby: rooms, picker, preparation, spectators and in-game HUD <!-- 2026-11-28T18:41:32Z -->
- [№209](https://github.com/EriArk/OctoFox-OS/issues/209) · later · Online Lobby: player slots, voice controls and room chat <!-- 2026-11-28T18:41:57Z -->
- [№210](https://github.com/EriArk/OctoFox-OS/issues/210) · later · Lobby Game Picker: browse games, choose play mode, and vote on up to four proposals <!-- 2026-11-28T18:41:59Z -->
- [№211](https://github.com/EriArk/OctoFox-OS/issues/211) · verify · Online Lobby: automatic preparation, explicit Ready and host Start <!-- 2026-11-28T18:42:01Z -->
- [№212](https://github.com/EriArk/OctoFox-OS/issues/212) · verify · Lobby missing-game recovery: import locally owned ROM via existing file picker and revalidate <!-- 2026-11-28T18:42:02Z -->
- [№213](https://github.com/EriArk/OctoFox-OS/issues/213) · later · Lobby chat media: GIFs, general file attachments and Downloads integration via existing Fluxer conversation <!-- 2026-11-28T18:42:04Z -->
- [№214](https://github.com/EriArk/OctoFox-OS/issues/214) · later · Lobby Local mode: offline rooms without Fluxer login, discover nearby peers and lock creation type <!-- 2026-11-28T18:42:06Z -->
- [№215](https://github.com/EriArk/OctoFox-OS/issues/215) · later · In-game spectator comments: short opt-out overlay for all players in same Online Lobby <!-- 2026-11-28T18:42:07Z -->
- [№216](https://github.com/EriArk/OctoFox-OS/issues/216) · later · Online Lobby: route ordinary network play through one room and preserve adapter Link <!-- 2026-11-28T18:42:10Z -->
- [№251](https://github.com/EriArk/OctoFox-OS/issues/251) · later · PC multiplayer: default Lobby LAN for every PC game, players connect inside the game <!-- 2026-11-28T17:14:54Z -->
- [№253](https://github.com/EriArk/OctoFox-OS/issues/253) · verify · Lobby Game Picker: keep selected/proposed games pinned at the top <!-- 2026-11-28T18:42:54Z -->
- [№254](https://github.com/EriArk/OctoFox-OS/issues/254) · later · Lobby Game Picker: compact multiplayer-mode popup after game selection <!-- 2026-11-28T18:42:56Z -->
- [№257](https://github.com/EriArk/OctoFox-OS/issues/257) · verify · Lobby directory: support AbyssME alongside TrainerOS with the existing Fluxer bot <!-- 2026-11-28T18:43:00Z -->

</details>

### Сеть, адаптеры и совместимость

Различать возможности сетевого слоя и подтверждённую работу конкретной игры. Отдельно проверять ядро, BIOS, задержки и восстановление. [Матрица платформ](MULTIPLAYER_PLATFORM_MATRIX.md).

<details><summary>Задач в группе — 13</summary>

- [№104](https://github.com/EriArk/OctoFox-OS/issues/104) · later · Social sessions: negotiate independent TrainerOS Link activities and in-game multiplayer <!-- 2026-11-28T17:18:43Z -->
- [№105](https://github.com/EriArk/OctoFox-OS/issues/105) · later · Transport spike: evaluate Fluxer delivery separately for TrainerOS Link events and gameplay data <!-- 2026-11-28T18:41:23Z -->
- [№106](https://github.com/EriArk/OctoFox-OS/issues/106) · later · Shared transport: add authenticated native P2P and relay for system Link or runtime multiplayer <!-- 2026-11-28T17:18:41Z -->
- [№107](https://github.com/EriArk/OctoFox-OS/issues/107) · later · In-game multiplayer: prove one exact online game/runtime adapter, separate from TrainerOS Link <!-- 2026-11-28T18:39:27Z -->
- [№108](https://github.com/EriArk/OctoFox-OS/issues/108) · later · Social release gates: verify privacy, recovery, handheld performance and real network compatibility <!-- 2026-11-28T17:18:40Z -->
- [№109](https://github.com/EriArk/OctoFox-OS/issues/109) · later · TrainerOS Link: define adapter-driven system activities independently of in-game multiplayer <!-- 2026-11-28T17:18:39Z -->
- [№110](https://github.com/EriArk/OctoFox-OS/issues/110) · later · TrainerOS Link online: bring existing Emerald exchanges to remote friends without launching the game <!-- 2026-11-28T17:18:38Z -->
- [№162](https://github.com/EriArk/OctoFox-OS/issues/162) · later · DS Netplay: deterministic Local Wireless over internet in TrainerOS-owned Linux melonDS <!-- 2026-11-28T18:40:05Z -->
- [№163](https://github.com/EriArk/OctoFox-OS/issues/163) · later · DS Netplay core: port GPL DetMP and deterministic mirrored melonDS to native Linux <!-- 2026-11-28T17:17:45Z -->
- [№164](https://github.com/EriArk/OctoFox-OS/issues/164) · later · DS Netplay security: lawful local BIOS, private saves and bounded mirror synchronization <!-- 2026-11-28T17:17:45Z -->
- [№165](https://github.com/EriArk/OctoFox-OS/issues/165) · later · DS Netplay adapter: connect native Linux melonDS to GameParty and secure peer transport <!-- 2026-11-28T17:17:17Z -->
- [№166](https://github.com/EriArk/OctoFox-OS/issues/166) · later · DS Netplay QA: prove two-handheld wireless gameplay, desync recovery and 3–4-player budgets <!-- 2026-11-28T18:40:07Z -->
- [№259](https://github.com/EriArk/OctoFox-OS/issues/259) · later · PS2 LAN-over-Internet: lightweight on-device ARMSX2 DEV9 bridge over shared P2P with relay fallback <!-- 2026-11-28T17:14:52Z -->

</details>

### Гостевой доступ

Разделять проверку условий, разрешение и временное окружение. Сначала проверить отказ и очистку после обрыва без изменений личной библиотеки.

<details><summary>Задач в группе — 8</summary>

- [№136](https://github.com/EriArk/OctoFox-OS/issues/136) · later · Multiplayer: provide temporary guest game content across supported platforms <!-- 2026-11-28T17:18:05Z -->
- [№137](https://github.com/EriArk/OctoFox-OS/issues/137) · later · GameParty: negotiate guest-content readiness instead of requiring a locally indexed ROM <!-- 2026-11-28T17:18:04Z -->
- [№138](https://github.com/EriArk/OctoFox-OS/issues/138) · later · Multiplayer: transfer eligible guest ROMs with progress, cancellation and integrity checks <!-- 2026-11-28T17:18:03Z -->
- [№139](https://github.com/EriArk/OctoFox-OS/issues/139) · later · Guest session runtime: isolate temporary ROMs and revoke them on environment exit <!-- 2026-11-28T17:18:03Z -->
- [№140](https://github.com/EriArk/OctoFox-OS/issues/140) · later · Guest ROM policy: signed official-release prohibitions and user content responsibility <!-- 2026-11-28T17:18:02Z -->
- [№141](https://github.com/EriArk/OctoFox-OS/issues/141) · later · UX acceptance: prove guest content appears only during Play Together and leaves no library copy <!-- 2026-11-28T17:18:02Z -->
- [№142](https://github.com/EriArk/OctoFox-OS/issues/142) · later · Private tooling: ROM Policy Studio authoring and signing workflow (never commit editor to GitHub) <!-- 2026-11-28T17:18:01Z -->
- [№143](https://github.com/EriArk/OctoFox-OS/issues/143) · later · Distribution: ship signed ROM policies via TrainerOS SOFTWARE updates, including policy-only releases <!-- 2026-11-28T17:18:00Z -->

</details>

### Удалённая игра и зрители

Уточнить границы №186 и №255 на одном испытании. Проверить независимость зрителя и игрока, передачу управления, запрет ввода после выхода и единственный источник звука.

<details><summary>Задач в группе — 11</summary>

- [№126](https://github.com/EriArk/OctoFox-OS/issues/126) · later · Multiplayer: add live Hotseat Relay for turn-based shared-controller games <!-- 2026-11-28T18:41:27Z -->
- [№180](https://github.com/EriArk/OctoFox-OS/issues/180) · later · Game Lounge: public browser, solo room publishing and access controls <!-- 2026-11-28T17:17:10Z -->
- [№181](https://github.com/EriArk/OctoFox-OS/issues/181) · later · Lobby spectators: viewer-demand multi-stream video, player requests and stream permissions <!-- 2026-11-28T18:41:34Z -->
- [№182](https://github.com/EriArk/OctoFox-OS/issues/182) · later · Game Lounge: one audible conversation for stream viewers and players <!-- 2026-11-28T17:16:57Z -->
- [№183](https://github.com/EriArk/OctoFox-OS/issues/183) · later · In-game HUD: one translucent draggable panel with player avatars, voice mute and Quick Chat <!-- 2026-11-28T17:16:57Z -->
- [№184](https://github.com/EriArk/OctoFox-OS/issues/184) · later · Game Lounge: optional live seat joining into an already running emulator <!-- 2026-11-28T18:41:36Z -->
- [№186](https://github.com/EriArk/OctoFox-OS/issues/186) · later · Multiplayer: universal host-stream Remote Play for any runnable game <!-- 2026-11-28T18:41:38Z -->
- [№187](https://github.com/EriArk/OctoFox-OS/issues/187) · verify · Multiplayer phase 1: finish NES, SNES, Mega Drive, PS1, PS2, GameCube, Wii and ready NetPlay cores <!-- 2026-11-28T18:40:34Z -->
- [№195](https://github.com/EriArk/OctoFox-OS/issues/195) · later · In-game Quick Chat: tiny speech-bubble replies from any Social conversation <!-- 2026-11-28T17:16:54Z -->
- [№196](https://github.com/EriArk/OctoFox-OS/issues/196) · later · In-game multiplayer HUD: short message speech bubbles tied to player avatars <!-- 2026-11-28T17:16:54Z -->
- [№255](https://github.com/EriArk/OctoFox-OS/issues/255) · later · Remote Play: support any runnable game/process, not only RetroArch profiles <!-- 2026-11-28T18:42:59Z -->

</details>

### Связь, вызовы и уведомления

Различать контакты Fluxer, комнату и текущий вызов. Проверить единственный активный звонок, звук на входе и выходе, уведомления и восстановление после потери связи.

<details><summary>Задач в группе — 15</summary>

- [№98](https://github.com/EriArk/OctoFox-OS/issues/98) · later · Epic: add a lightweight Fluxer messenger, TrainerOS Link activities and in-game multiplayer <!-- 2026-11-28T18:39:19Z -->
- [№100](https://github.com/EriArk/OctoFox-OS/issues/100) · later · Social foundation: add owner-scoped Fluxer sessions, realtime sync and bounded local storage <!-- 2026-11-28T17:18:45Z -->
- [№102](https://github.com/EriArk/OctoFox-OS/issues/102) · later · Social media: support safe image attachments and native recorded voice messages <!-- 2026-11-28T17:18:45Z -->
- [№103](https://github.com/EriArk/OctoFox-OS/issues/103) · later · Social voice: add simple private voice rooms with native audio and safe lifecycle handling <!-- 2026-11-28T17:18:44Z -->
- [№127](https://github.com/EriArk/OctoFox-OS/issues/127) · later · UX: reconcile Social, multiplayer, calls and Link into one coherent user journey <!-- 2026-11-28T18:39:40Z -->
- [№133](https://github.com/EriArk/OctoFox-OS/issues/133) · later · Social v3 group details: lean member controls, group calls and no GameParty <!-- 2026-11-28T17:18:06Z -->
- [№134](https://github.com/EriArk/OctoFox-OS/issues/134) · later · Notifications UX: unify calls, game invitations and TrainerOS activities under one incoming-activity model <!-- 2026-11-28T17:18:05Z -->
- [№173](https://github.com/EriArk/OctoFox-OS/issues/173) · later · Notifications UI: shared passive toasts during gameplay and in shell, with Options inbox <!-- 2026-11-28T17:17:14Z -->
- [№217](https://github.com/EriArk/OctoFox-OS/issues/217) · later · Chats: canonical direct conversations, Friends and account-scoped state <!-- 2026-11-28T18:42:12Z -->
- [№218](https://github.com/EriArk/OctoFox-OS/issues/218) · later · Chats: separate groups and communities, channels, creation and pins <!-- 2026-11-28T18:42:14Z -->
- [№219](https://github.com/EriArk/OctoFox-OS/issues/219) · later · Chats Search: discover people, recent co-players and communities <!-- 2026-11-28T18:42:16Z -->
- [№220](https://github.com/EriArk/OctoFox-OS/issues/220) · later · Social v3 / Profiles: compact cards, presence dots and PRIVATE friend-only game activity (research + integration) <!-- 2026-11-28T18:42:17Z -->
- [№221](https://github.com/EriArk/OctoFox-OS/issues/221) · later · Social v3 / Calls: persistent one-call voice across messages, groups, communities and gameplay <!-- 2026-11-28T18:42:19Z -->
- [№222](https://github.com/EriArk/OctoFox-OS/issues/222) · later · Social v3 / Notifications: quiet defaults, private text previews, no game-overlay duplicates <!-- 2026-11-28T18:42:21Z -->
- [№223](https://github.com/EriArk/OctoFox-OS/issues/223) · later · Chats: verify current sections, legacy route migration and handheld UX <!-- 2026-11-28T18:42:23Z -->

</details>

### Каталог Crates

Сверить исходник с поставляемым артефактом. Пройти установку, повтор, отмену, обновление, возврат и оценку. Сопоставить с Crates №5.

<details><summary>Задач в группе — 10</summary>

- [№113](https://github.com/EriArk/OctoFox-OS/issues/113) · later · Adventure Reviews: shared Fluxer stars/comments and Crates install-based eligibility <!-- 2026-11-28T17:18:25Z -->
- [№144](https://github.com/EriArk/OctoFox-OS/issues/144) · verify · Crates: handpicked physical crates for games, apps and TrainerOS modules <!-- 2026-11-28T17:14:28Z -->
- [№145](https://github.com/EriArk/OctoFox-OS/issues/145) · verify · Crates UX: physical crate showcase, Workshop/What's New and project popups <!-- 2026-11-28T18:39:53Z -->
- [№146](https://github.com/EriArk/OctoFox-OS/issues/146) · verify · Crates catalogue: owner-server delta sync and verified GitHub Releases <!-- 2026-11-28T17:14:15Z -->
- [№147](https://github.com/EriArk/OctoFox-OS/issues/147) · verify · Crates release pipeline: adapted ARM64/x86-64 builds via GitHub Releases <!-- 2026-11-28T17:14:14Z -->
- [№148](https://github.com/EriArk/OctoFox-OS/issues/148) · verify · Crates installer: manual Download/Update/Update All, versions and shared Downloads queue <!-- 2026-11-28T17:14:13Z -->
- [№149](https://github.com/EriArk/OctoFox-OS/issues/149) · later · Crates curation: owner/Codex manual crate layout, source rights and release inclusion <!-- 2026-11-28T17:18:00Z -->
- [№150](https://github.com/EriArk/OctoFox-OS/issues/150) · later · Crates donations: verified creator link via QR or embedded Browser <!-- 2026-11-28T17:17:59Z -->
- [№151](https://github.com/EriArk/OctoFox-OS/issues/151) · later · Crates Top Rated: one simple list with shared Fluxer ratings for all project types <!-- 2026-11-28T17:17:47Z -->
- [№152](https://github.com/EriArk/OctoFox-OS/issues/152) · verify · Crates acceptance: physical crate discovery, GitHub installs, Downloads, public ratings <!-- 2026-11-28T17:14:13Z -->

</details>

### Платформа и SDK

Сначала проверить одного потребителя API и поведение при отсутствии возможности. Затем повторить на втором приложении. Проверять переносимость без оболочки там, где это требуется.

<details><summary>Задач в группе — 12</summary>

- [№231](https://github.com/EriArk/OctoFox-OS/issues/231) · later · TrainerOS system modules: versioned capability-limited extensions without new primaries <!-- 2026-11-28T17:15:29Z -->
- [№235](https://github.com/EriArk/OctoFox-OS/issues/235) · later · Epic: TrainerOS Platform SDK &amp; Network Fabric — open, composable OS capabilities <!-- 2026-11-28T17:15:15Z -->
- [№236](https://github.com/EriArk/OctoFox-OS/issues/236) · later · Platform SDK core: low-friction service access, application roles and lifecycle <!-- 2026-11-28T17:15:15Z -->
- [№237](https://github.com/EriArk/OctoFox-OS/issues/237) · later · Platform UI contributions: contextual subviews, actions, widgets and bounded overlays <!-- 2026-11-28T17:15:14Z -->
- [№238](https://github.com/EriArk/OctoFox-OS/issues/238) · later · Network Fabric: reusable peer sessions and transport-neutral application data channels <!-- 2026-11-28T17:15:13Z -->
- [№239](https://github.com/EriArk/OctoFox-OS/issues/239) · later · Social Activities: open Crates games/apps directly from Fluxer conversations via one Lobby <!-- 2026-11-28T17:15:12Z -->
- [№240](https://github.com/EriArk/OctoFox-OS/issues/240) · later · Local-first shared data: owner-scoped activities, peer objects and bounded remote services <!-- 2026-11-28T17:15:12Z -->
- [№241](https://github.com/EriArk/OctoFox-OS/issues/241) · later · File Provider SDK: cloud/peer sources inside TrainerOS Files and shared Downloads <!-- 2026-11-28T17:15:11Z -->
- [№242](https://github.com/EriArk/OctoFox-OS/issues/242) · later · Media Session SDK: background audio, shared player controls and voice coexistence <!-- 2026-11-28T17:15:10Z -->
- [№243](https://github.com/EriArk/OctoFox-OS/issues/243) · later · Game Tools SDK: lightweight per-game actions and safe session-bound overlays <!-- 2026-11-28T17:15:10Z -->
- [№244](https://github.com/EriArk/OctoFox-OS/issues/244) · later · Platform SDK author experience: tiny working demos, local installation and end-to-end acceptance <!-- 2026-11-28T17:15:09Z -->
- [№245](https://github.com/EriArk/OctoFox-OS/issues/245) · later · System audio mixer: independent volume for games, music, voice and apps <!-- 2026-11-28T18:42:41Z -->

</details>

### Закрыты как выполненные

<details><summary>Задач в группе — 15</summary>

- [№3](https://github.com/EriArk/OctoFox-OS/issues/3) · выполнено · Platform: run an early Retroid Flip 2 / ArmadaOS hardware smoke before deep mock work <!-- 2026-11-28T18:37:39Z -->
- [№5](https://github.com/EriArk/OctoFox-OS/issues/5) · выполнено · Architecture: define Adventure launch/return lifecycle semantics before the first real adapter <!-- 2026-11-28T18:37:42Z -->
- [№18](https://github.com/EriArk/OctoFox-OS/issues/18) · выполнено · Collection: audit personal library for exact duplicates and non-English releases <!-- 2026-11-28T18:41:12Z -->
- [№21](https://github.com/EriArk/OctoFox-OS/issues/21) · выполнено · Shell chrome: raise the main panel to the tab baseline and let the active tab overlap it <!-- 2026-09-13T16:59:25Z -->
- [№22](https://github.com/EriArk/OctoFox-OS/issues/22) · выполнено · Shell status: remove low-value technical labels and use compact device indicators <!-- 2026-09-13T17:55:39Z -->
- [№23](https://github.com/EriArk/OctoFox-OS/issues/23) · выполнено · Visual system: add a subtle shared background pattern across all TrainerOS screens <!-- 2026-09-13T17:55:40Z -->
- [№30](https://github.com/EriArk/OctoFox-OS/issues/30) · выполнено · Worlds: prune non-playable, non-game and low-value Pokémon catalogue groups <!-- 2026-11-28T18:41:18Z -->
- [№33](https://github.com/EriArk/OctoFox-OS/issues/33) · выполнено · Visual system: standardize page headings with a shared TrainerOS header pattern where appropriate <!-- 2026-09-13T17:55:40Z -->
- [№58](https://github.com/EriArk/OctoFox-OS/issues/58) · выполнено · Artwork bootstrap A: download the Gen 1–9 seed and fetch only missing artwork on PC <!-- 2026-11-28T18:38:34Z -->
- [№60](https://github.com/EriArk/OctoFox-OS/issues/60) · выполнено · Artwork bootstrap B: assemble the completed corpus on Flip and derive canonical mapping/sizes <!-- 2026-11-28T18:38:39Z -->
- [№63](https://github.com/EriArk/OctoFox-OS/issues/63) · выполнено · Worlds: sort Adventures by platform chronology from oldest systems to newest <!-- 2026-11-28T18:38:47Z -->
- [№89](https://github.com/EriArk/OctoFox-OS/issues/89) · выполнено · Architecture: audit and strengthen game adapter encapsulation <!-- 2026-11-28T18:39:08Z -->
- [№91](https://github.com/EriArk/OctoFox-OS/issues/91) · выполнено · Research workflow: make game-adapter knowledge persistent, indexed and mandatory during save/adaptation work <!-- 2026-11-28T18:39:11Z -->
- [№99](https://github.com/EriArk/OctoFox-OS/issues/99) · выполнено · Social spike: verify Fluxer user-client authentication, API coverage and native integration <!-- 2026-11-28T18:39:22Z -->
- [№252](https://github.com/EriArk/OctoFox-OS/issues/252) · выполнено · Lobby Game Picker: fix intermittent scroll/focus reset while browsing games <!-- 2026-11-28T18:42:52Z -->

</details>

### Сняты с плана

<details><summary>Задач в группе — 25</summary>

- [№1](https://github.com/EriArk/OctoFox-OS/issues/1) · снято · v0.1: bootstrap native Qt/QML TrainerOS mock <!-- 2026-11-28T18:37:36Z -->
- [№6](https://github.com/EriArk/OctoFox-OS/issues/6) · снято · Domain: define ResumePoint provenance, freshness and stale-state behavior before real Continue integration <!-- 2026-09-17T13:33:06Z -->
- [№7](https://github.com/EriArk/OctoFox-OS/issues/7) · снято · Engineering: add a small native Linux build/test CI once the Qt skeleton lands <!-- 2026-10-06T09:46:03Z -->
- [№8](https://github.com/EriArk/OctoFox-OS/issues/8) · снято · Tracking: preserve the TrainerOS product model while moving from mock to real ArmadaOS slices <!-- 2026-11-28T18:37:45Z -->
- [№9](https://github.com/EriArk/OctoFox-OS/issues/9) · снято · UX: make Y a shared Choose Adventure selector across Pokémon-aware TrainerOS screens <!-- 2026-11-28T18:37:48Z -->
- [№11](https://github.com/EriArk/OctoFox-OS/issues/11) · снято · Platform: remove Steam Gaming Mode from normal install with reversible Plasma restore <!-- 2026-09-24T21:57:32Z -->
- [№28](https://github.com/EriArk/OctoFox-OS/issues/28) · снято · Worlds: replace Other Worlds with a dedicated Multiverse system browser <!-- 2026-11-28T18:38:02Z -->
- [№31](https://github.com/EriArk/OctoFox-OS/issues/31) · снято · Home: add X-toggle between Pokémon and Multiverse contexts with scoped recent/continue history <!-- 2026-11-28T18:38:05Z -->
- [№32](https://github.com/EriArk/OctoFox-OS/issues/32) · снято · Home: design a dedicated Multiverse dashboard with game-media identity and general play stats <!-- 2026-11-28T18:38:08Z -->
- [№39](https://github.com/EriArk/OctoFox-OS/issues/39) · снято · Settings: add optional Steam Gaming Mode install/restore entry backed by the reversible platform helper <!-- 2026-10-15T21:23:19Z -->
- [№43](https://github.com/EriArk/OctoFox-OS/issues/43) · снято · Navigation: use L2/R2 for paired Worlds/Multiverse, Pokédex/Center and Hall/RA screens <!-- 2026-11-28T18:38:11Z -->
- [№62](https://github.com/EriArk/OctoFox-OS/issues/62) · снято · Docs: reconcile active TrainerOS specifications with the #42–61 target product <!-- 2026-11-28T18:38:44Z -->
- [№83](https://github.com/EriArk/OctoFox-OS/issues/83) · снято · UX: turn Pokémon into an L2/R2 section with first-class Dex, Party, Boxes, Center, Playroom and Shops views <!-- 2026-11-28T18:38:57Z -->
- [№84](https://github.com/EriArk/OctoFox-OS/issues/84) · снято · UX: make L2/R2 the consistent secondary-navigation rule on Home and Worlds <!-- 2026-11-28T18:39:00Z -->
- [№85](https://github.com/EriArk/OctoFox-OS/issues/85) · снято · UX: preserve Journey, Hall and RetroAchievements as peer faces inside the combined Trainer tab <!-- 2026-11-28T18:39:02Z -->
- [№86](https://github.com/EriArk/OctoFox-OS/issues/86) · снято · UX: simplify Start into a system-only quick menu and remove Pokémon Center from it <!-- 2026-11-28T18:39:05Z -->
- [№101](https://github.com/EriArk/OctoFox-OS/issues/101) · снято · Social UI v3: compact Messages, Communities and Discover with simple profiles <!-- 2026-11-28T18:39:24Z -->
- [№111](https://github.com/EriArk/OctoFox-OS/issues/111) · снято · Navigation: five primaries Home / Games / GameHub / Social / Apps, with legacy migration <!-- 2026-11-28T18:39:30Z -->
- [№114](https://github.com/EriArk/OctoFox-OS/issues/114) · снято · UX: make Worlds the entry point for game-series collections <!-- 2026-11-28T18:39:33Z -->
- [№128](https://github.com/EriArk/OctoFox-OS/issues/128) · снято · Epic: Social v3 — Messages, Communities, Discover; simplify Fluxer UX <!-- 2026-11-28T18:39:43Z -->
- [№129](https://github.com/EriArk/OctoFox-OS/issues/129) · снято · Superseded: standalone Social Together menu and conversation party gateway <!-- 2026-10-15T13:49:16Z -->
- [№130](https://github.com/EriArk/OctoFox-OS/issues/130) · снято · Social v3 navigation: three L2/R2 faces, deep route restoration, global Y everywhere <!-- 2026-11-28T18:39:46Z -->
- [№201](https://github.com/EriArk/OctoFox-OS/issues/201) · снято · Experience UX: hide the first game-specific primary tab when no matching game adapter provides it <!-- 2026-10-15T08:47:49Z -->
- [№206](https://github.com/EriArk/OctoFox-OS/issues/206) · снято · GameHub v3: replace two game primaries with one hub and conditional L2/R2 faces <!-- 2026-11-28T18:41:50Z -->
- [№208](https://github.com/EriArk/OctoFox-OS/issues/208) · снято · GameHub Lobby: move universal Lounge browser from Social to a permanent L2/R2 hub face <!-- 2026-11-28T18:41:55Z -->

</details>
