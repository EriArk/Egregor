# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor
from uuid import uuid4

import pytest
from fastapi.testclient import TestClient

from test_accounts import CONFIG, Provider, account, login
from trainer_backend.accounts.provider import AuthError
from trainer_backend.app import create_app
from trainer_backend.clans import validate_layout
from trainer_backend.config import Settings
from trainer_backend.economy import workshop


def test_resource_receiver(account, postgres):
    def enter(subject):
        account.provider.subject=str(subject)
        return login(account)['access_token']
    owner,member,outsider=map(enter,[312,313,314])
    with TestClient(create_app(Settings(postgres[1],'test',oauth=CONFIG),provider=Provider()),
                    base_url=CONFIG.public_base) as client:
        def call(who,action='status',status=200,**fields):
            r=client.post('/v1/me/clan',headers={'Authorization':'Bearer '+who},json=dict(action=action,**fields))
            assert r.status_code==status,r.text
            return r.json()

        clan=call(owner,'create',name='Halo')['clan']['id']
        invite=call(owner,'invite',clan=clan)['invite']
        visitor=call(member,'join',code=invite)['player_id']
        def grant(item, count):
            with account.db.transaction() as c:
                day=c.execute('SELECT floor(extract(epoch FROM now())/86400)::int AS day_number').fetchone()['day_number']
                for _ in range(count):
                    workshop.harvest(c,visitor,item,day)
        grant('magnetite',5)
        grant('sunbell',3)
        assert 'inventory' not in call(member)
        assert call(owner,inventory=True)['inventory']['items']=={}
        def packet(mode,key,n=1):
            snap=call(member,inventory=True)
            command=dict(mode=mode,key=key,units=n,operation_id=str(uuid4()),version=snap['clan']['cargo_version'])
            if mode=='donate':
                command['inventory_revision']=snap['inventory']['revision']
            return dict(clan=clan,revision=snap['clan']['revision'],supply=command)
        def save(who, data, status=200):
            return call(who,'save',status,**data)
        save(member,packet('donate','magnetite'),409)
        rows=[['receiver',1,6,0,0],['shop',-3,-4,0,0],['lab',4,-4,0,1],['quarters',8,6,1,0]]
        save(owner,dict(clan=clan,objects=rows,revision='1',sites=[0]*4,facilities=True))
        save(owner,dict(clan=clan,objects=[],revision='2',sites=[0]*4),409)
        save(member,packet('donate','magnetite',0),422)
        save(member,packet('donate','garment'),422)
        save(member,packet('donate','sunbell',4),409)
        stale=packet('donate','magnetite')
        grant('tideflower',1)
        save(member,stale,409)
        cmd=packet('donate','magnetite',3)
        save(outsider,cmd,409)
        save(member,dict(cmd,objects=[]),422)
        with ThreadPoolExecutor(2) as pool:
            results=list(pool.map(lambda _:save(member,cmd),range(2)))
        for result in results:
            assert result['inventory']['items']['magnetite']==2
            assert result['clan']['supplies']=={'magnetite':3}
        save(member,dict(cmd,supply=dict(cmd['supply'],units=1)),409)
        save(member,packet('donate','sunbell',3))
        assert call(member,inventory=True)['inventory']['items']=={'magnetite':2,'tideflower':1}
        save(member,packet('process','magnetite'),403)
        save(owner,packet('process','magnetite'),409)
        with account.db.transaction() as c:
            c.execute('UPDATE trainer_backend.clans SET counted_at=counted_at-3800 WHERE id=%s',(clan,))
        save(owner,packet('process','magnetite',3))
        out=save(owner,packet('process','sunbell',3))['clan']
        assert out['supplies']==dict(frame=3,biogel=3,magnetite=0,sunbell=0)
        assert out['revision']=='2'
        save(owner,packet('study','freight'),409)
        for rev,name in enumerate(('transit','automation'),2):
            save(owner,dict(revision=str(rev),objects=rows,clan=clan,sites=[0]*4,facilities=True,project=name))
        save(member,packet('study','freight'),403)
        assert save(owner,packet('study','freight'))['clan']['capacity']==40
        final=save(owner,packet('study','shifts'))['clan']
        assert final['projects']==15 and not any(final['supplies'].values())
        save(owner,packet('study','shifts'),409)
        with account.db.transaction() as c:
            c.execute('UPDATE trainer_backend.clans SET counted_at=counted_at-300 WHERE id=%s',(clan,))
        assert call(member)['clan']['industry']['shop']>=final['industry']['shop']+900


def test_quarters_support_crew():
    base=[['shop',x,z,0,0] for x in (-10,-5,0,5,10) for z in (-6,0,6)][:13]
    with pytest.raises(AuthError):validate_layout(base,'station')
    validate_layout(base+[['quarters',0,-14,0,0]],'station')


def test_storage_full_and_independent_layout(account):
    from trainer_backend.clans import Command, update

    token=login(account)['access_token']
    def call(action,**kwargs):
        return update(account,token,Command(action=action,**kwargs))
    team=call('create',name='Works')
    cid=str(team['clan']['id'])
    pieces=[['shop',x,z,0,0] for x in (-10,-5,0,5,10) for z in (-6,0,6)][:13]
    pieces.extend([['quarters',0,-14,0,0],['receiver',12,-13,0,0]])
    plan=dict(clan=cid,sites=[0]*4,objects=pieces,facilities=True)
    space=call('save',revision='1',**plan)['clan']
    assert len(space['annex'])==12 and len(space['facilities'])==3
    with account.db.transaction() as c:
        for _ in range(21):
            workshop.write(c,team['player_id'],'ore',{'sku':'bauxite'})
    def give(qty):
        status=call('status',inventory=True)
        return call('save',clan=cid,revision='2',supply=dict(mode='donate',key='bauxite',units=qty,
                    operation_id=str(uuid4()),inventory_revision=status['inventory']['revision'],
                    version=status['clan']['cargo_version']))
    give(20)
    with pytest.raises(AuthError):give(1)
    status=call('status',inventory=True)
    assert status['inventory']['items']=={'bauxite':1}
    # A builder who opened revision 2 before the donation can still change the sky.
    assert call('save',revision='2',vista=2,**plan)['clan']['supplies']=={'bauxite':20}
