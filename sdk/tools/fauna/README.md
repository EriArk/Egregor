# Сборка моделей Эгрегора

Для подключения готовых [моделей SDK](../../godot/fauna/models) достаточно
Godot 4.7.2. Эти шаги нужны при изменении генератора. Версии и авторство
зафиксированы в [NOTICE](../../godot/fauna/NOTICE.txt). Для воспроизведения
использовались x86-64 Linux, Node 24.18.0 и three.js 0.186.1.

Из корня репозитория в Bash с установленными Node, npm и Godot выполните

```bash
set -eu
root="$PWD"
work=$(mktemp -d)
git clone --no-checkout https://github.com/majidmanzarpour/threejs-procedural-animals.git "$work/source"
git -C "$work/source" checkout --detach c95ae49346aa8e140a924376cec6cf0073d99512
cp sdk/tools/fauna/bake.mjs "$work/source/octofox-bake.mjs"
(cd "$work/source" && npm ci --ignore-scripts && node octofox-bake.mjs > "$work/baked.jsonl")
mkdir -p "$work/pack"
printf 'config_version=5\n' > "$work/pack/project.godot"
godot --headless --path "$work/pack" -s "$root/sdk/tools/fauna/pack.gd" -- "$work/baked.jsonl" "$root/sdk/godot/fauna/models"
godot --headless --path sdk/godot -s tests/fauna.gd
python3 experiences/ship-home/sync_sdk.py
```

Сборщик сначала рассчитывает поверхность, веса и скелет для каждого плана
тела с фиксированным seed 349 и детализацией crowd. По положению и скорости
костей выбирает близкие кадры для стыка цикла, вычитает перемещение по земле.
Дальше Godot преобразует данные в один меш со скиннингом и глазами,
Skeleton3D и AnimationPlayer. Кости хранят независимые трансформации в
пространстве модели. Локальная иерархия с неравномерным масштабом родителей
искажала повёрнутые дочерние кости. Шейдер и цвета в игре задаёт SDK.

Третий параметр `Animation.optimize` задаёт целочисленную точность.
В сборщике выставлено 5. После оптимизации каждая кость проверяется
в моменты исходных кадров. При отклонении положения более чем на 1 мм
или поворота более чем на 0,005 радиана сборка завершается с ошибкой.
Проверка `tests/fauna.gd` дополнительно сравнивает позы внутри каждого
готового клипа. При добавлении нового вида задайте в `CONTACTS` кости,
которые должны двигаться при перемещении.

Временный JSON содержит массивы little-endian и не нужен на устройстве.
При добавлении плана тела обновите список в bake.mjs, ожидаемое число
моделей в pack.gd, список тел и высоту сканирования в animal.gd, затем
проверьте клипы, веса, ориентацию, масштабы и точки опоры. Не кладите
node_modules или промежуточные буферы в игру.

## Процедурные формы островов

Общие поверхности головы, туловища и уха
уже входят в SDK. Для добавления нового окраса или изменения ареала
достаточно правки [справочника видов](../../../experiences/ship-home/scripts/field_species.gd).
Сохраните старые ключи, по ним читаются записи сканера. Форму и движение
задаёт [WildForm](../../godot/fauna/wild_form.gd). Заново собрать поверхности
после изменения геометрии можно из корня репозитория на Linux x86-64.

```bash
set -eu
root="$PWD"
work=$(mktemp -d)
printf 'config_version=5\n' > "$work/project.godot"
g++ -std=c++17 -O2 sdk/tools/fauna/sculpt.cpp -o "$work/sculpt"
(cd "$work" && ./sculpt)
godot --headless --path "$work" -s "$root/sdk/tools/fauna/shapes.gd" -- "$work" "$root/sdk/godot/fauna/shapes"
godot --headless --path sdk/godot -s tests/fauna.gd
```

Сборщик записывает промежуточные буферы вершин, нормалей и индексов
только во временный каталог. В игре общие сетки загружаются из трёх
ресурсов Godot. Хвосты, рога и тело змеи строятся один раз для каждой
формы и переиспользуются.
