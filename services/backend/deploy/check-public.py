"""Read-only check of the dedicated HTTPS ingress, without provider credentials."""
import argparse
import json
from urllib.error import HTTPError
from urllib.parse import urlsplit
from urllib.request import Request, urlopen

parser = argparse.ArgumentParser()
parser.add_argument('origin')
parser.add_argument('--accounts', action='store_true')
args = parser.parse_args()
origin = urlsplit(args.origin)
if (origin.scheme != 'https' or not origin.hostname or origin.path
        or origin.query or origin.fragment or origin.username or origin.password):
    parser.error('An HTTPS origin without credentials or a path is required')

checks = []
for path, expected in (
    ('/health/live', 200), ('/health/ready', 404), ('/openapi.json', 404),
    ('/v1/capabilities', 200), ('/v1/me', 401 if args.accounts else 503),
    ('/v1/me/loot', 401 if args.accounts else 503),
    ('/v1/bazaar-worlds/festival', 401 if args.accounts else 503),
    ('/v1/bazaar-sellers', 401 if args.accounts else 503),
    ('/v1/bazaar-costumes', 401 if args.accounts else 503),
    ('/v1/me/purchases', 405), ('/v1/bazaars', 401 if args.accounts else 503),
    ('/v1/bazaars/00000000-0000-0000-0000-000000000001/access', 401 if args.accounts else 503),
    ('/v1/me/bazaars/00000000-0000-0000-0000-000000000001/access', 401 if args.accounts else 503),
    ('/v1/bazaars/00000000-0000-0000-0000-000000000001/places', 401 if args.accounts else 503),
    ('/v1/me/bazaar-rentals/00000000-0000-0000-0000-000000000001', 401 if args.accounts else 503), ('/unpublished', 404),
):
    request = Request(args.origin + path, headers={
        'User-Agent': 'OctoFoxOS-Backend/0.0.1', 'Accept': 'application/json'})
    try:
        response = urlopen(request, timeout=15)
    except HTTPError as error:
        response = error
    with response:
        status = response.status
        body = response.read(16385)
        assert status == expected, (path, status, expected)
        assert len(body) <= 16384, (path, 'oversized_response')
        if path in ('/health/live', '/v1/capabilities', '/v1/me'):
            assert response.headers.get('Cache-Control') == 'no-store', path
        if path == '/v1/capabilities':
            capabilities = json.loads(body)['capabilities']
            assert capabilities == ({'accounts.fluxer_login': 1, 'accounts.sessions': 1, 'accounts.native_return': 1,
                                     'accounts.social_session':1,'profiles.nickname':1,'trophies.game':1,
                                     'play.scorecards':1,'boards.peer_confirmed':1,'inventory.workshop':1,
                                     'account.progression':1,'inventory.profile_purchases':1,
                                     'support.balance_preview':1,'profiles.showcase':1,'profiles.sharing':1,
                                     'bazaar.catalogue':1,'bazaar.management':1,'bazaar.rentals':0,'bazaar.stall_purchases':0,'bazaar.payments':0,'bazaar.previews':1,'inventory.loot_read':1,'inventory.loot_transfer':0,'bazaar.world_read':1}
                                    if args.accounts else {}), 'unexpected_capabilities'
        if path == '/v1/me':
            assert json.loads(body)['code'] == ('unauthenticated' if args.accounts
                                               else 'provider_not_configured')
        checks.append({'path': path, 'status': status})

print(json.dumps({'origin': args.origin, 'accounts_configured': args.accounts,
                  'checks': checks, 'live_oauth_proven': False}, indent=2))
