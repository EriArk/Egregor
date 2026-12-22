# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor

from fastapi.testclient import TestClient
from trainer_backend.app import create_app
from trainer_backend.config import Settings
from test_accounts import account, login, CONFIG, Provider


def test_first_voyage(account, postgres, monkeypatch):
    path = '/v1/me/workshop/voyage'
    monkeypatch.delenv('OCTOFOX_FIRST_VOYAGE_INVITES', raising=False)

    def sign_in():
        return {'Authorization': 'Bearer ' + login(account)['access_token']}

    with TestClient(create_app(Settings(postgres[1], 'test', oauth=CONFIG), provider=Provider())) as api:
        desktop = sign_in()
        assert api.get(path).status_code == 401
        assert api.get(path, headers=desktop).json()['welcome'] == 'manual'
        monkeypatch.setenv('OCTOFOX_FIRST_VOYAGE_INVITES', '2')
        assert api.get(path, headers=desktop).json()['welcome'] == 'new'
        checkpoint = dict(course=2, version=0, chapter='walk', step=0, field_only=False, decision='later')

        def save(payload):
            return api.post(path, headers=desktop, json=payload)

        assert save(dict(checkpoint, credits=500)).status_code == 422
        assert save(dict(checkpoint, chapter='unknown')).status_code == 422
        assert save(dict(checkpoint, course=1)).status_code == 422
        with ThreadPoolExecutor(2) as pool:
            assert sorted(pool.map(lambda _: save(checkpoint).status_code, range(2))) == [200, 409]
        handheld = sign_in()
        assert api.get(path, headers=handheld).json()['decision'] == 'later'
        for version, decision in enumerate(('skip', 'started', 'complete'), 1):
            checkpoint.update(version=version, decision=decision, chapter='scanner', step=2)
            response = save(checkpoint)
            assert response.status_code == 200
            assert api.get(path, headers=handheld).json() == response.json()
            assert response.json()['welcome'] == 'manual'
            assert save(checkpoint).status_code == 409
        account.provider.subject = '85315942'
        other = sign_in()
        assert api.get(path, headers=other).json()['version'] == 0
        assert api.post('/v1/me/workshop/play', headers=other,
                        json={'session': 'a88e9745-54fd-4049-adaa-3ba50913902d'}).status_code == 200
        assert api.get(path, headers=other).json()['welcome'] == 'returning'
