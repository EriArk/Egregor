# SPDX-License-Identifier: GPL-3.0-or-later
"""Ship fabrication and permanent colour unlocks, backed by profile loot instances."""
from collections import Counter
from uuid import UUID, uuid4, uuid5

from psycopg.types.json import Jsonb
from ..accounts.provider import AuthError
from . import earnings

PARTS = ('top', 'bottom', 'boots', 'hat')
RECIPES = {
    'traveller': [('Trail cloak', {'Cotton': 6, 'Aluminium': 1}), ('Trail trousers', {'Cotton': 4}),
                  ('Ranger boots', {'Plastic': 3, 'Steel': 1}), ('Feather cap', {'Cotton': 2, 'Aluminium': 1})],
    'mage': [('Starweave coat', {'Cotton': 7, 'Aluminium': 2}), ('Indigo leggings', {'Cotton': 4}),
             ('Rune boots', {'Plastic': 3, 'Aluminium': 1}), ('Astral hat', {'Cotton': 3, 'Plastic': 1})],
    'merchant': [('Apron & vest', {'Cotton': 5, 'Steel': 1}), ('Market breeches', {'Cotton': 4}),
                 ('Guild shoes', {'Reedhare hide': 1, 'Steel': 1}), ('Market beret', {'Cotton': 2})],
    'captain': [('Bridge coat', {'Cotton': 6, 'Steel': 2}), ('Dress trousers', {'Cotton': 4}),
                ('Deck boots', {'Plastic': 3, 'Steel': 1}), ('Captain cap', {'Cotton': 2, 'Aluminium': 1})],
    'botanist': [('Field cape', {'Cotton': 5, 'Plastic': 1}), ('Field trousers', {'Cotton': 3}),
                 ('Garden boots', {'Plastic': 3}), ('Bloom hat', {'Cotton': 3})],
    'polar': [('Polar parka', {'Cotton': 8, 'Plastic': 2}), ('Snow trousers', {'Cotton': 5}),
              ('Snow boots', {'Plastic': 4, 'Aluminium': 1}), ('Pom beanie', {'Cotton': 3})],
}
# Hours per part in PARTS order, frozen into the job at start.
PRINT_HOURS = {
    'traveller': (6, 2, 4, 2), 'mage': (24, 4, 8, 6), 'merchant': (8, 2, 4, 1),
    'captain': (10, 3, 5, 2), 'botanist': (6, 2, 3, 2), 'polar': (12, 4, 6, 2),
}
COLORS = {
    'sea-glass': ('Sea glass', '#479b91', 'satin'),
    'rose-gold': ('Rose gold', '#c78d75', 'metallic'),
    'aurora': ('Aurora violet', '#7966c2', 'iridescent'),
    'oxide': ('Oxidised copper', '#50867c', 'metallic'),
    'saffron': ('Saffron', '#dfae43', 'matte'),
    'moonstone': ('Moonstone', '#accbda', 'pearlescent'),
}
# Raw field samples identify their island and UTC bloom, even when gathered offline.
BOTANICALS = {'sunbell': 'saffron', 'tideflower': 'sea-glass', 'starbloom': 'aurora'}
EXTRACTION_HOURS = 1
ORES = {'bauxite': 'Aluminium', 'magnetite': 'Steel'}
REFINING_HOURS = 2
CHANNELS = ('primary', 'secondary', 'trim', 'accent')


# Prices are in Sparks. Offers always issue inventory items, including upgrade kits.
SUPPLIES = {
    'case-plan': ('blueprint', 'empty', 30), 'traveller-plan': ('blueprint', 'traveller', 100),
    'captain-plan': ('blueprint', 'captain', 100),
    'botanist-plan': ('blueprint', 'botanist', 100),
    'polar-plan': ('blueprint', 'polar', 100),
    'merchant-plan': ('blueprint', 'merchant', 100),
}
BAZAAR_GOODS = {
    'case': ('material', 'Empty', 12),
    'cruise-kit': ('upgrade', 'economiser', 250), 'boost-kit': ('upgrade', 'capacitor', 300),
}
UPGRADES = {'economiser': 'Cruise economiser', 'capacitor': 'Boost capacitor'}


# Initial Ship Home balance. Each dish is one transferable inventory instance.
MEALS = {
    'tamagoyaki': ('Rolled omelette', {'egg': 3, 'salt': 1}, {'energy': 30}),
    'fried_rice': ('Garlic fried rice', dict(rice=1, garlic=1, scallion=1, soy=1), {'energy': 35}),
    'salad': ('Garden salad', dict(cucumber=1, tomato=1, lettuce=1, pepper=1), {'health': 25}),
    'ramen': ('Shoyu ramen', dict(noodles=1, egg=1, broth=1, scallion=1), {'health': 15, 'energy': 20}),
    'pancakes': ('Buttermilk pancakes', dict(egg=1, milk=1, flour=1), {'energy': 30, 'mana': 5}),
    'steak': ('Seared steak', dict(steak=1, salt=1), {'health': 35}),
    'tomato_soup': ('Tomato soup', dict(onion=1, tomato=2, stock=1), {'health': 15, 'mana': 10}),
    'miso': ('Miso soup', dict(tofu=1, scallion=1, dashi=1, miso=1), {'mana': 20}),
}


# The original tailor prices and offer IDs stay valid for earlier hosts.
# A set is one quote which delivers four normal, independently tradable pieces.
SET_PRICE = 50
PIECE_PRICES = dict(top=45, bottom=45, boots=35, hat=35)
for style in RECIPES:
    BAZAAR_GOODS['costume.' + style] = ('set', style, SET_PRICE)
    for part in PARTS:
        sku = f'{style}.{part}'
        key = {'traveller.bottom': 'trousers', 'merchant.hat': 'cap'}.get(sku, sku)
        BAZAAR_GOODS[key] = ('garment', sku, PIECE_PRICES[part])
for recipe, (_, ingredients, _) in MEALS.items():
    BAZAAR_GOODS['meal.' + recipe] = ('food', recipe, 5 * sum(ingredients.values()))


def item_title(kind, sku):
    if kind == 'set':
        return sku.title() + ' outfit (4 pieces)'
    if kind == 'ingredient':
        return {'egg': 'Eggs', 'salt': 'Sea salt', 'miso': 'Miso paste'}.get(sku, sku.capitalize())
    if kind == 'food':
        return MEALS[sku][0]
    if kind == 'upgrade':
        return UPGRADES[sku]
    if kind == 'blueprint' and sku == 'empty':
        return 'Empty cartridge blueprint'
    if kind == 'ore':
        return sku.capitalize() + ' ore'
    if kind == 'botanical':
        return sku.capitalize() + ' sample'
    if kind == 'material':
        return sku if sku == 'Reedhare hide' else sku + ' cartridge'
    if kind == 'pigment':
        return COLORS[sku][0] + ' pigment cartridge'
    if kind == 'blueprint':
        return sku.title() + ' set blueprint'
    style, part = sku.split('.')
    return RECIPES[style][PARTS.index(part)][0]


def write(conn, player, kind, payload, item=None):
    sku = payload['sku']
    facts = [{'label': 'Trade', 'value': 'Market blueprint' if kind == 'blueprint' else 'Bazaar item'}]
    if payload.get('source'):
        facts.append({'label': 'Earned from', 'value': payload['source']})
    if kind == 'blueprint':
        facts.append({'label': 'Use', 'value': 'Reusable · cartridge shell' if sku == 'empty' else 'Reusable · 4 printable parts'})
    if kind in ('material', 'ingredient'):
        facts.append({'label': 'Units', 'value': str(payload['units'])})
    if kind == 'food':
        effects = payload.get('effects', MEALS[sku][2])
        labels = {'health': 'HP', 'energy': 'energy', 'mana': 'mana'}
        facts.append({'label': 'Ship suit', 'value': ' · '.join(f'+{n} {labels[pool]}' for pool, n in effects.items())})
    if kind == 'pigment':
        facts.append({'label': 'Finish', 'value': COLORS[sku][2].title()})
        facts.append({'label': 'Use', 'value': 'Load in the fitting station · one colour channel per cartridge'})
    for channel, color in payload.get('colors', {}).items():
        facts.append({'label': channel.title(), 'value': COLORS[color][0] + ' · ' + COLORS[color][2].title()})
    card = {'title': item_title(kind, sku), 'game': 'OctoFox Ship', 'subtitle': kind.title(),
            'facts': facts, 'icon': 'map' if kind == 'blueprint' else 'inventory'}
    if kind == 'pigment':
        card.update(swatch=COLORS[sku][1], subtitle=COLORS[sku][2].title())
    elif kind == 'material':
        card['subtitle'] = '×' + str(payload['units'])
    identity = item or uuid4()
    conn.execute('SELECT trainer_backend.write_workshop_item(%s,%s,%s,%s,%s,%s,%s)',
                 (identity, player, kind, Jsonb(payload), Jsonb(card), payload.get('units', 1) > 0, item is None))
    return identity


def lock_account(conn, player):
    conn.execute('INSERT INTO trainer_backend.progression_accounts(player_id) VALUES(%s) ON CONFLICT DO NOTHING', (player,))
    conn.execute('SELECT player_id FROM trainer_backend.progression_accounts WHERE player_id=%s FOR UPDATE', (player,))


def reward(conn, player, event):
    lock_account(conn, player)
    row = conn.execute('''INSERT INTO trainer_backend.workshop_rewards(player_id,event,ordinal)
        SELECT %s,%s,coalesce(max(ordinal),0)+1 FROM trainer_backend.workshop_rewards WHERE player_id=%s
        ON CONFLICT(player_id,event) DO NOTHING RETURNING ordinal''', (player, event, player)).fetchone()
    if not row:
        return False
    source = {'play': 'Daily play', 'level': 'Player level', 'ra.achievement': 'Achievement',
              'ra.completion': 'Game completion', 'game': 'Game award'}.get(event.partition(':')[0], 'Game reward')
    n = row['ordinal'] - 1
    if n % 3 == 0:
        write(conn, player, 'blueprint', {'sku': tuple(RECIPES)[(n // 3) % len(RECIPES)], 'source': source})
    for material, units in [('Cotton', 6), (('Aluminium', 'Steel', 'Plastic')[n % 3], (1, 2, 4)[n % 3])]:
        write(conn, player, 'material', {'sku': material, 'units': units, 'source': source})
    write(conn, player, 'pigment', {'sku': tuple(COLORS)[n % len(COLORS)], 'source': source})
    return True


STOCK = """FROM trainer_backend.loot_items WHERE player_id=%s AND adapter_id='octofox.workshop' AND state='stored'"""


def snapshot(conn, player, specimen=None):
    # Group in SQL: a large inventory still yields one small row per catalogue entry.
    counts = conn.execute("SELECT kind,payload->>'sku' sku,sum(coalesce((payload->>'units')::int,1)) units "
                          + STOCK + ' GROUP BY 1,2 ORDER BY 1,2', (player,)).fetchall()
    palette = conn.execute('SELECT color,loaded FROM trainer_backend.workshop_palette WHERE player_id=%s ORDER BY color', (player,)).fetchall()
    orders = conn.execute("""WITH jobs AS (
            SELECT sku,id,ready_at, ready_at<=statement_timestamp() AS ready,
                   CASE WHEN sku LIKE 'pigment.%%' OR (sku LIKE 'material.%%' AND sku<>'material.Empty')
                        THEN 'refinery' ELSE 'fabricator' END AS station
            FROM trainer_backend.workshop_prints WHERE player_id=%s AND item_id IS NULL)
        SELECT DISTINCT ON (sku,ready) sku,ready,id,station,
            greatest(0,ceil(extract(epoch FROM ready_at - statement_timestamp())))::int remaining_seconds,
            count(*) OVER (PARTITION BY sku,ready) quantity,
            first_value(id) OVER (PARTITION BY station,ready ORDER BY ready_at DESC,id DESC) through
        FROM jobs ORDER BY sku,ready DESC,ready_at,id""", (player,)).fetchall()
    queue = {'ready': {}, 'running': {}, 'through': {}}
    prints = {}
    for order in orders:
        sku = order['sku']
        entry = {k: order[k] for k in ('id', 'remaining_seconds', 'quantity')}
        queue['ready' if order['ready'] else 'running'][sku] = entry
        if order['ready']:
            queue['through'][order['station']] = order['through']
        if sku in prints:
            prints[sku]['quantity'] += entry['quantity']
        else:
            prints[sku] = entry.copy()
    wallet = conn.execute('SELECT balance FROM trainer_backend.progression_accounts WHERE player_id=%s', (player,)).fetchone()
    fitted = conn.execute("""SELECT payload->>'sku' sku FROM trainer_backend.loot_items WHERE player_id=%s
        AND adapter_id='octofox.workshop' AND kind='upgrade' AND state='consumed' AND payload->>'installed'='true'""", (player,)).fetchall()
    portions = conn.execute("SELECT DISTINCT ON (payload->>'sku') payload->>'sku' sku,id,payload "
                            + STOCK + " AND kind='food' ORDER BY payload->>'sku',sequence", (player,)).fetchall()
    cooked = conn.execute("""SELECT i.payload->>'sku' sku,count(*) portions FROM trainer_backend.operation_receipts r
        JOIN trainer_backend.loot_items i ON i.id=r.resource_id
        WHERE r.actor_id=%s AND r.operation_kind='inventory.serve' AND r.state='completed' GROUP BY 1""", (player,))
    galley = {'cooked': {r['sku']: r['portions'] for r in cooked}, 'can_claim': not ration_claimed(conn, player), 'recipe': 'tamagoyaki',
              'recipes': {sku: ingredients for sku, (_, ingredients, _) in MEALS.items()},
              'effects': {sku: effects for sku, (_, _, effects) in MEALS.items()},
              'portions': {p['sku']: {'id': p['id'], 'effects': p['payload'].get('effects', MEALS[p['sku']][2])}
                           for p in portions}}
    # Return one owned exhibit per species, giving the selected exact item priority.
    samples = conn.execute("SELECT DISTINCT ON (payload->>'sku') payload->>'sku' sku,id " + STOCK
                           + " AND kind IN ('botanical','ore') ORDER BY payload->>'sku',"
                             " (id=%s::uuid) DESC NULLS LAST,sequence", (player, specimen))
    return {'specimens': {row['sku']: row['id'] for row in samples}, 'checked_specimen': specimen,
            'galley': galley, 'hunting': True,
            'supplies': {key: {'kind': kind, 'sku': sku, 'price': price, 'title': item_title(kind, sku)}
                         for key, (kind, sku, price) in SUPPLIES.items()},
            'sparks': wallet['balance'] if wallet else 0, 'installed': sorted(row['sku'] for row in fitted),
            'case_hours': 1, 'refining_hours': REFINING_HOURS, 'extraction_hours': EXTRACTION_HOURS, 'print_hours': {style: dict(zip(PARTS, hours)) for style, hours in PRINT_HOURS.items()},
            'prints': prints, 'queue': queue,
            'sets': {style: {'costs': set_costs(style), 'hours': max(PRINT_HOURS[style])} for style in RECIPES},
            'player_id': player, 'stock': [{**r, 'units': int(r['units'])} for r in counts],
            'palette': [r['color'] for r in palette], 'dye_block': [r['color'] for r in palette if r['loaded']],
            'colors': {key: {'name': name, 'hex': rgb, 'finish': finish} for key, (name, rgb, finish) in COLORS.items()},
            'recipes': {style: {part: costs for part, (_, costs) in zip(PARTS, pieces)} for style, pieces in RECIPES.items()}}


def stored(conn, player, kind, sku):
    return conn.execute('SELECT id,payload ' + STOCK +
                        " AND kind=%s AND payload->>'sku'=%s ORDER BY sequence LIMIT 1 FOR UPDATE",
                        (player, kind, sku)).fetchone()


def ration_key(conn, player):
    day = conn.execute("SELECT (transaction_timestamp() AT TIME ZONE 'UTC')::date AS day").fetchone()['day']
    return uuid5(UUID(str(player)), f'ship.galley.provisions.{day}')


def ration_claimed(conn, player):
    return conn.execute("SELECT 1 FROM trainer_backend.operation_receipts WHERE operation_id=%s AND actor_id=%s AND operation_kind='inventory.daily_ration'",
                        (str(ration_key(conn, player)), player)).fetchone() is not None


def provision_galley(conn, player, recipe):
    items = [write(conn, player, 'ingredient', {'sku': sku, 'units': units, 'source': 'Ship provisions'})
             for sku, units in MEALS[recipe][1].items()]
    return items[0]


def prepare_meal(conn, player, recipe):
    for sku, required in MEALS[recipe][1].items():
        while required:
            lot = stored(conn, player, 'ingredient', sku)
            if not lot:
                raise AuthError('ingredients_required', 409)
            data = lot['payload']
            used = min(data['units'], required)
            write(conn, player, 'ingredient', {**data, 'units': data['units'] - used}, lot['id'])
            required -= used
    # The ship grades technique locally. Only the recipe and owned ingredients
    # determine the transferable item, irrespective of a client's score.
    dish = write(conn, player, 'food', {'sku': recipe, 'source': 'Ship galley', 'effects': MEALS[recipe][2]})
    return earnings.produced(conn, player, 'cooking', dish)


def eat(conn, player, sku, item):
    portion = conn.execute('SELECT payload ' + STOCK + " AND id=%s AND kind='food' AND payload->>'sku'=%s FOR UPDATE",
                           (player, item, sku)).fetchone()
    if not portion:
        raise AuthError('portion_unavailable', 409)
    return write(conn, player, 'food', {**portion['payload'], 'units': 0}, item)


def shop_stock(conn, player):
    stock = conn.execute("SELECT payload->>'sku' AS sku " + STOCK + " AND kind='garment'", (player,))
    owned = {row['sku'] for row in stock}
    items = []
    for key, (kind, sku, price) in BAZAAR_GOODS.items():
        row = dict(id=key, title=item_title(kind, sku), price=price, kind=kind, sku=sku)
        if kind == 'set':
            contents = [sku + '.' + part for part in PARTS]
            row.update(kind='garment', sku=sku + '.set', contents=contents,
                       owned=owned.issuperset(contents), pieces_owned=len(owned.intersection(contents)))
        elif kind == 'garment':
            row['owned'] = sku in owned
        elif kind == 'food':
            row['effects'] = MEALS[sku][2]
        items.append(row)
    return items


def purchase(conn, player, offer, price, *, bazaar=False):
    catalogue = BAZAAR_GOODS if bazaar else SUPPLIES
    if offer not in catalogue or catalogue[offer][2] != price:
        raise AuthError('offer_changed', 409)
    kind, sku, _ = catalogue[offer]
    if kind == 'garment' and stored(conn, player, kind, sku):
        raise AuthError('already_owned', 409)
    if kind == 'set' and all(stored(conn, player, 'garment', sku + '.' + part) for part in PARTS):
        raise AuthError('already_owned', 409)
    if kind == 'blueprint' and stored(conn, player, kind, sku):
        raise AuthError('blueprint_already_owned', 409)
    paid = conn.execute("""UPDATE trainer_backend.progression_accounts SET balance=balance-%s,revision=revision+1
        WHERE player_id=%s AND balance>=%s RETURNING balance""", (price, player, price)).fetchone()
    if not paid:
        raise AuthError('insufficient_sparks', 409)
    data = {'sku': sku, 'source': 'Official Bazaar' if bazaar else 'Ship Market'}
    if kind == 'material':
        data['units'] = 1
    if kind == 'garment':
        data['colors'] = {}
    if kind == 'food':
        data['effects'] = MEALS[sku][2]
    if kind == 'set':
        # The first garment anchors the existing receipt and ledger FK. All
        # four inserts, debit and receipt commit in the same transaction.
        items = [write(conn, player, 'garment', {**data, 'sku': sku + '.' + part, 'colors': {}})
                 for part in PARTS]
        item = items[0]
    else:
        item = write(conn, player, kind, data)
    conn.execute("""INSERT INTO trainer_backend.reward_ledger
        (id,player_id,source,event_id,title,xp,sparks,base_sparks,policy,earned_at,supply_item)
        VALUES(%s,%s,'shop.purchase',%s,%s,0,%s,0,'ship-supplies-v1',statement_timestamp(),%s)""",
                 (uuid4(), player, str(item), item_title(kind, sku), -price, item))
    return item


def install_module(conn, player, sku):
    if conn.execute("""SELECT 1 FROM trainer_backend.loot_items WHERE player_id=%s AND adapter_id='octofox.workshop'
            AND kind='upgrade' AND state='consumed' AND payload->>'sku'=%s AND payload->>'installed'='true'""",
                    (player, sku)).fetchone():
        raise AuthError('already_installed', 409)
    kit = stored(conn, player, 'upgrade', sku)
    if not kit:
        raise AuthError('upgrade_required', 409)
    return write(conn, player, 'upgrade', {**kit['payload'], 'units': 0, 'installed': True}, kit['id'])


def consume_material(conn, player, material, needed):
    while needed:
        lot = stored(conn, player, 'material', material)
        if not lot:
            raise AuthError('insufficient_cartridges', 409)
        data = lot['payload']
        used = min(needed, data['units'])
        data['units'] -= used
        needed -= used
        write(conn, player, 'material', data, lot['id'])


def print_case(conn, player, hours):
    if hours != 1 or not stored(conn, player, 'blueprint', 'empty'):
        raise AuthError('cartridge_blueprint_required', 409)
    consume_material(conn, player, 'Plastic', 1)
    job = uuid4()
    conn.execute("""INSERT INTO trainer_backend.workshop_prints(id,player_id,sku,ready_at)
        VALUES(%s,%s,'material.Empty',statement_timestamp()+interval '1 hour')""", (job, player))
    return job


def set_costs(style):
    costs = Counter()
    for _, materials in RECIPES[style]:
        costs.update(materials)
    return dict(costs)


def print_piece(conn, player, style, part, expected_hours):
    if style not in RECIPES or part not in (*PARTS, 'set'):
        raise AuthError('unknown_part', 422)
    slots = PARTS if part == 'set' else (part,)
    hours = max(PRINT_HOURS[style][PARTS.index(slot)] for slot in slots)
    if expected_hours != hours:
        raise AuthError('review_print_duration', 409)
    if not stored(conn, player, 'blueprint', style):
        raise AuthError('blueprint_required', 409)
    costs = set_costs(style) if part == 'set' else RECIPES[style][PARTS.index(part)][1]
    for material, needed in costs.items():
        consume_material(conn, player, material, needed)
    jobs = []
    for slot in slots:
        job = uuid4()
        conn.execute("""INSERT INTO trainer_backend.workshop_prints(id,player_id,sku,ready_at)
            VALUES(%s,%s,%s,statement_timestamp()+make_interval(hours => %s))""",
                     (job, player, style + '.' + slot, PRINT_HOURS[style][PARTS.index(slot)]))
        jobs.append(job)
    return jobs[0]


def harvest(conn, player, sample, day):
    dates = conn.execute("""SELECT floor(extract(epoch FROM created_at)/86400)::int first_day,
        floor(extract(epoch FROM statement_timestamp())/86400)::int today
        FROM trainer_backend.principals WHERE id=%s""", (player,)).fetchone()
    if not dates['first_day'] <= day <= dates['today']:
        raise AuthError('invalid_harvest_day', 422)
    if sample == 'reedhare':
        source = {'source': 'Reedhare hunt', 'day': day, 'units': 1}
        write(conn, player, 'ingredient', {**source, 'sku': 'steak'})
        return write(conn, player, 'material', {**source, 'sku': 'Reedhare hide'})
    kind, source = ('ore', 'Island outcrop') if sample in ORES else ('botanical', 'Island harvest')
    return write(conn, player, kind, {'sku': sample, 'source': source, 'day': day})


def extract(conn, player, sample_sku, hours, extra_case=False):
    if sample_sku in ORES:
        kind, duration, output = 'ore', REFINING_HOURS, 'material.' + ORES[sample_sku]
    else:
        kind, duration, output = 'botanical', EXTRACTION_HOURS, 'pigment.' + BOTANICALS[sample_sku]
    if hours != duration:
        raise AuthError('review_extraction_duration', 409)
    sample = stored(conn, player, kind, sample_sku)
    if not sample:
        raise AuthError('field_sample_required', 409)
    running = conn.execute("""SELECT 1 FROM trainer_backend.workshop_prints WHERE player_id=%s
        AND sku=%s AND item_id IS NULL AND ready_at>statement_timestamp() LIMIT 1""", (player, output)).fetchone()
    if running and not extra_case:
        raise AuthError('extra_cartridge_required', 409)
    if running:
        consume_material(conn, player, 'Empty', 1)
    write(conn, player, kind, {**sample['payload'], 'units': 0}, sample['id'])
    job = uuid4()
    conn.execute("""INSERT INTO trainer_backend.workshop_prints(id,player_id,sku,ready_at)
        VALUES(%s,%s,%s,statement_timestamp()+make_interval(hours => %s))""",
                 (job, player, output, hours))
    return job


def collect(conn, player, job):
    row = conn.execute("""SELECT sku,item_id,ready_at<=clock_timestamp() ready FROM trainer_backend.workshop_prints
        WHERE player_id=%s AND id=%s FOR UPDATE""", (player, job)).fetchone()
    if not row:
        raise AuthError('print_not_found', 404)
    if row['item_id']:
        return row['item_id']
    if not row['ready']:
        raise AuthError('print_in_progress', 409)
    if row['sku'].startswith('material.'):
        item = write(conn, player, 'material', {'sku': row['sku'].split('.')[1], 'units': 1, 'source': 'Ship fabricator' if row['sku'] == 'material.Empty' else 'Island refinery'})
    elif row['sku'].startswith('pigment.'):
        item = write(conn, player, 'pigment', {'sku': row['sku'].split('.')[1], 'source': 'Island harvest'})
    else:
        item = write(conn, player, 'garment', {'sku': row['sku'], 'colors': {}})
    conn.execute('UPDATE trainer_backend.workshop_prints SET item_id=%s WHERE id=%s', (item, job))
    refined = row['sku'].startswith(('material.', 'pigment.')) and row['sku'] != 'material.Empty'
    return earnings.produced(conn, player, 'refining' if refined else 'fabrication', item)


def collect_ready(conn, player, through):
    # The selected ready boundary keeps later completions outside a retried collection.
    rows = conn.execute("""SELECT job.id FROM trainer_backend.workshop_prints boundary
        JOIN trainer_backend.workshop_prints job ON job.player_id=boundary.player_id
        WHERE boundary.player_id=%s AND boundary.id=%s AND boundary.ready_at<=statement_timestamp()
          AND (job.ready_at,job.id)<=(boundary.ready_at,boundary.id)
          AND (job.sku LIKE 'pigment.%%' OR (job.sku LIKE 'material.%%' AND job.sku<>'material.Empty'))
            = (boundary.sku LIKE 'pigment.%%' OR (boundary.sku LIKE 'material.%%' AND boundary.sku<>'material.Empty'))
          AND (job.item_id IS NULL OR job.id=boundary.id)
        ORDER BY job.ready_at,job.id""", (player, through)).fetchall()
    if not rows:
        raise AuthError('no_ready_orders', 409)
    for row in rows:
        item = collect(conn, player, row['id'])
    return item  # The boundary is last, including on replay.


def activate(conn, player, color):
    if color not in COLORS:
        raise AuthError('unknown_color', 422)
    loaded = conn.execute("""INSERT INTO trainer_backend.workshop_palette AS palette(player_id,color,loaded)
        VALUES(%s,%s,true) ON CONFLICT(player_id,color) DO UPDATE SET loaded=true
        WHERE NOT palette.loaded RETURNING color""", (player, color)).fetchone()
    if not loaded:
        raise AuthError('cartridge_already_loaded', 409)
    lot = stored(conn, player, 'pigment', color)
    if not lot:
        raise AuthError('pigment_required', 409)
    write(conn, player, 'pigment', {'sku': color, 'units': 0}, lot['id'])
    return lot['id']


def paint(conn, player, item: UUID, channel, color):
    if channel not in CHANNELS or (color != 'original' and color not in COLORS):
        raise AuthError('unknown_color_channel', 422)
    row = conn.execute('SELECT payload ' + STOCK + " AND id=%s AND kind='garment' FOR UPDATE", (player, item)).fetchone()
    if not row:
        raise AuthError('garment_unavailable', 409)
    data = row['payload']
    if data['colors'].get(channel, 'original') == color:
        return item
    if color != 'original':
        sku = data['sku']
        if (sku.endswith('.bottom') and channel != 'primary'
                or sku in ('mage.top', 'mage.hat', 'traveller.hat') and channel == 'secondary'
                or sku == 'merchant.hat' and channel == 'trim'):
            raise AuthError('unknown_color_channel', 422)
        used = conn.execute("""UPDATE trainer_backend.workshop_palette SET loaded=false
            WHERE player_id=%s AND color=%s AND loaded RETURNING color""", (player, color)).fetchone()
        if not used:
            raise AuthError('load_pigment_cartridge', 409)
    if color == 'original':
        data['colors'].pop(channel, None)
    else:
        data['colors'][channel] = color
    write(conn, player, 'garment', data, item)
    slot = {'boots': 'shoes', 'hat': 'headwear'}.get(data['sku'].split('.')[1], data['sku'].split('.')[1])
    path = ['appearance', 'equipment', slot]
    for table, field in [('public_profiles', 'avatar'), ('outfits', 'recipe')]:
        conn.execute(f"""UPDATE trainer_backend.{table} SET {field}=jsonb_set({field},%s,%s),
            revision=revision+1, updated_at=clock_timestamp()
            WHERE player_id=%s AND ({field} #>> %s)=%s AND ({field} #> %s) IS DISTINCT FROM %s""",
            (path+['colors'], Jsonb(data['colors']), player, path+['id'], str(item), path+['colors'], Jsonb(data['colors'])))
    return item
