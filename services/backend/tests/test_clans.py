# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor
from uuid import uuid4
from fastapi.testclient import TestClient
import pytest

from test_accounts import account, login, CONFIG, Provider
from trainer_backend.app import create_app
from trainer_backend.config import Settings
from trainer_backend.clans import Command, update, validate_layout
from trainer_backend.accounts.provider import AuthError


def test_clan_workspace(postgres, account):
    def sign_in(subject):
        account.provider.subject=str(subject)
        return login(account)['access_token']

    a,b,c=map(sign_in,[171,172,173])
    with TestClient(create_app(Settings(postgres[1],'test',oauth=CONFIG),provider=Provider()),
                    base_url=CONFIG.public_base) as client:
        url='/v1/me/clan'
        def send(token, action, status=200, **fields):
            response=client.post(url,json=dict(action=action,**fields),headers={'Authorization':'Bearer '+token})
            assert response.status_code==status, response.text
            return response.json()

        def enter(token, status=200):
            packet=dict(protocol=1,visit=str(uuid4()),world='clan.'+cid,visibility='public')
            r=client.post('/v1/world-sessions/visit',json=packet,headers={'Authorization':'Bearer '+token})
            assert r.status_code==status,r.text
            return r.json()

        assert client.post(url,json={'action':'status'}).status_code==401
        assert send(a,'status')['clan'] is None
        initial=send(a,'create',terrain='station',name='Rain')
        cid=initial['clan']['id']
        assert initial['role']=='owner' and initial['clan']['layout']==[]
        send(a,'create',name='duplicate',status=409)
        enter(c,403)
        code=send(a,'invite',clan=cid)['invite']
        joined=send(b,'join',code=code)
        member=joined['player_id']
        assert joined['role']=='member'
        send(c,'join',code=code,status=409)
        assert enter(a)['instance']==enter(b)['instance']
        send(b,'save',clan=cid,revision='1',objects=[],status=403)
        send(b,'invite',clan=cid,status=403)
        send(a,'promote',clan=cid,target=member)
        send(b,'save',clan=cid,revision='1',objects=[['hall',0,0,0,1],['deck',0,0,0,2]])
        send(a,'save',clan=cid,revision='1',objects=[],status=409)
        assert len(send(sign_in(171),'status')['clan']['layout'])==2
        send(a,'leave',clan=cid,status=409)
        send(a,'transfer',clan=cid,target=member)
        send(b,'demote',clan=cid,target=initial['player_id'])
        send(a,'save',clan=cid,revision='2',objects=[],status=403)
        send(b,'kick',clan=cid,target=initial['player_id'])
        assert send(a,'status')['clan'] is None
        enter(a,403)


def test_concurrent_claim_and_save(account):
    keys=[]
    for i in range(3):
        account.provider.subject=str(i+190)
        keys.append(login(account)['access_token'])

    def call(i, **fields):
        return update(account, keys[i], Command(**fields))

    cid=str(call(0,action='create',name='Forest')['clan']['id'])
    invite=call(0,action='invite',clan=cid)['invite']
    with ThreadPoolExecutor(2) as pool:
        res=list(pool.map(lambda i:call(i,action='join',code=invite),[1,2]))
        assert sum('clan' in obj for obj in res)==1
        jobs=[pool.submit(call,0,action='save',clan=cid,revision='1',objects=[['tree',i,0,0,1]]) for i in [1,2]]
        assert sum(isinstance(j.exception(),AuthError) for j in jobs)==1
    assert call(0,action='status')['clan']['revision']==2


@pytest.mark.parametrize('layout',[[['hall',22,20,0,1]],[['wall',0,18,0,1]],[['bench',0,0,1,0],['lamp',0,1,0,2]],
                                   [['lamp',True,2,1,0]],[['bad',0,0,0,0]],[['tree',0,0,4,0]]])
def test_bad_plan(layout):
    with pytest.raises(AuthError):
        validate_layout(layout,'island')
