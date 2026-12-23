# Egregor

Репозиторий игры **Egregore**. Здесь находятся корабль и мир, клиент для ПК и Armada, сервер и инструменты сборки. В бесплатной OctoFox OS остаётся вход в игру через Home. Название игры, идентификаторы профиля и пути к сохранениям сохранены.

[Дорожная карта](docs/EGREGORE_ROADMAP_RU.md) · [Задачи](docs/ISSUES_RU.md) · [Wayfarer](https://github.com/EriArk/Egregor/issues/36) · [Проверка поставки](docs/DELIVERY_RU.md)

## Играть на ПК

[Скачать лаунчер](https://abysstail.art/projects/egregore#install) · [Установка и восстановление](experiences/egregore-linux/bootstrap/README.md) · [Исходники поставляемой версии](https://abysstail.art/downloads/egregore/sources/index.html)

Выбери папку и дождись загрузки. При следующих запусках лаунчер проверит обновления и скачает только недостающие части. Для первого входа нужен аккаунт Fluxer. Поддерживаются Windows x64 и Linux x86-64.

## Где продолжать

| Область | Точка входа |
| --- | --- |
| Корабль, суша, полёт и события | [Проект Godot](experiences/ship-home/README.md) |
| Вход, аватар, клиент и сборки | [Linux](experiences/egregore-linux/README.md) · [Windows](experiences/egregore-linux/windows/README.md) |
| Сервис профилей и мира | [API и миграции](services/backend/README.md) · [Симуляция](services/egregore-sim/README.md) |
| Общие ресурсы | [SDK](sdk/README.md) · [Снимок Базара](vendor/market/SOURCE) |
| История | [Ветки и теги](docs/BRANCHES_RU.md) · [Переезд](docs/MIGRATION_RU.md) |

## Проверка из корня клона

```sh
(cd vendor/market && sha256sum --quiet -c ../market.sha256)
python3 -B tools/build-backend-contracts.py --check
python3 -B experiences/egregore-linux/tools/languages.py --check-fonts
python3 -B experiences/egregore-linux/tests/private_delivery.py -v
cmake -S experiences/egregore-linux -B "$PC_SCRATCH/client" -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build "$PC_SCRATCH/client" --parallel 2
ctest --test-dir "$PC_SCRATCH/client" -R '^offline_pilot$' --output-on-failure
```

Укажите путь к пустой рабочей папке в переменной `PC_SCRATCH`. Понадобятся CMake, C++20, Qt 6, QtKeychain, OpenSSL и Python 3 с FontTools. Для игрового проекта используется Godot 4.7.2. Соседний репозиторий Crates при обычной сборке не требуется.

## Доступ и права

С 23 декабря 2026 года репозиторий временно открыт по решению владельца. У поставляемой версии есть [отдельное уведомление](experiences/egregore-linux/bootstrap/DELIVERY.txt). У кода, моделей, шрифтов и музыки свои условия использования. Условия ранее включённых компонентов перечислены в [лицензии](LICENSE), [истории лицензирования](LICENSING.md), [уведомлениях](THIRD_PARTY_NOTICES.md) и [описании заимствованных механик](experiences/ship-home/licenses/Regional-simulation.md). Перед распространением новой версии потребуется отдельная проверка прав.
