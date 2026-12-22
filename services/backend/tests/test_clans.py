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


@pytest.mark.parametrize('terrain,r', [('island',80),('station',64)])
def test_district_shifts_and_projects(account, terrain, r):
    token=login(account)['access_token']
    def invoke(action, **fields):
        return update(account,token,Command(action=action,**fields))['clan']
    clan=invoke('create',terrain=terrain,name='Atoll')
    cid=str(clan['id'])
    sites=[1,2,3,0]
    plan=[['shop',0,-r,0,1],['tree',1,1,1,1],['lab',0,r,2,3],['bench',r,1,1,0]]
    def save(rev, rows=plan, ports=sites, project=''):
        return invoke('save',clan=cid,revision=str(rev),objects=rows,sites=ports,project=project)
    with pytest.raises(AuthError):save(1,ports=[0]*4)
    with pytest.raises(AuthError):save(1,ports=[1,4,3,0])
    with pytest.raises(AuthError):save(1,rows=plan+[['tree',11,r,2,1]])
    view=save(1)
    assert view['layout']==[plan[1]] and len(view['annex'])==3
    for kwargs in (dict(project='transit'),dict(ports=None,rows=[]),dict(ports=[0]*4,rows=[])):
        with pytest.raises(AuthError):save(2,**kwargs)
    def advance(seconds):
        with account.db.transaction() as conn:
            conn.execute('UPDATE trainer_backend.clans SET counted_at=counted_at-%s WHERE id=%s',(seconds,cid))
    advance(1505)
    assert invoke('status')['industry']['lab']//300==5
    assert save(2,project='transit')['projects']==1
    with pytest.raises(AuthError):save(2,project='automation')
    with pytest.raises(AuthError):save(3,project='transit')
    assert save(3,project='automation')['projects']==3
    advance(300)
    stopped=save(4,rows=[])['industry']
    assert stopped['shop']//300==2 and stopped['lab']//300==3
    advance(3600)
    assert save(5,ports=[0]*4,rows=[])['industry']==stopped


def test_worker_bounds():
    with pytest.raises(AuthError):
        validate_layout([['lab',x,z,0,1] for x in (-10,-5,0,5,10) for z in (-6,0,6)],'station')


def test_shared_plaza_and_island_api(postgres, account):
    account.provider.subject='214'
    owner=login(account)['access_token']
    account.provider.subject='215'
    guest=login(account)['access_token']
    with TestClient(create_app(Settings(postgres[1],'test',oauth=CONFIG),provider=Provider()),
                    base_url=CONFIG.public_base) as client:
        def request(who, action, status=200, **args):
            response=client.post('/v1/me/clan',headers={'Authorization':'Bearer '+who},
                                 json=dict(action=action,**args))
            assert response.status_code==status, response.text
            return response.json()

        cid=request(owner,'create',name='Arc')['clan']['id']
        code=request(owner,'invite',clan=cid)['invite']
        member=request(guest,'join',code=code)['player_id']
        edit=dict(clan=cid,revision='1',sites=[0,1,0,0],vista=2,
                  objects=[['bench',0,0,0,1],['lab',0,-5,0,1],['shop',80,0,0,0]])
        request(guest,'save',403,**edit)
        request(owner,'promote',clan=cid,target=member)
        request(guest,'save',422,**dict(edit,sites=[0,True,0,0]))
        request(guest,'save',422,**dict(edit,industry=dict(shop=99999)))
        request(guest,'save',200,**edit)
        result=request(owner,'status')['clan']
        assert result['sites']==edit['sites'] and result['vista']==2
        assert result['layout']+result['annex']==edit['objects'] and result['revision']=='2'
        request(owner,'save',409,clan=cid,revision='2',objects=result['layout'])
        request(owner,'save',409,**dict(edit,revision='2',project='transit'))
        with account.db.transaction() as conn:
            conn.execute('UPDATE trainer_backend.clans SET counted_at=counted_at-86410 WHERE id=%s',(cid,))
        old=request(guest,'status')['clan']
        assert old['industry']['shop']==old['industry']['lab']==86400
        request(owner,'save',200,**dict(edit,revision='2',project='transit'))
        current=request(guest,'status')['clan']
        assert current['projects']==1 and current['industry']['shop']//300==287


def test_loft_levels_and_older_editors(account):
    token=login(account)['access_token']
    first=update(account,token,Command(action='create',name='Coral Bay'))
    base=dict(action='save',clan=str(first['clan']['id']),sites=[0]*4,facilities=True)
    rows=[['table',0,0,0,1,1],['loft',0,0,0,3],['bench',0,0,1,2,0],['rug',0,0,1,2,1]]
    saved=update(account,token,Command(**base,revision='1',objects=rows,interiors=True))['clan']
    assert saved['interiors']==rows and not saved['layout'] and not saved['annex']
    with pytest.raises(AuthError):
        update(account,token,Command(**base,revision='2',objects=[]))
    with pytest.raises(AuthError):
        update(account,token,Command(**base,revision='2',objects=rows[:1],interiors=True))
    final=update(account,token,Command(**base,revision='2',objects=[],interiors=True))
    assert final['clan']['interiors']==[]


@pytest.mark.parametrize('terrain,r',[('island',80),('station',64)])
def test_interiors(terrain,r):
    for turn in range(4):
        house=['loft',r,0,turn,0]
        stool=['bench',r,0,0,1,1]
        validate_layout([house,stool],terrain,[0,1,0,0])
        for piece in [stool,['lamp',r+4,0,0,1,0],['lab',r,0,0,1,1],
                      ['rug',r,0,0,1,2],['bed',r,0,0,1,True]]:
            with pytest.raises(AuthError):
                validate_layout([house,stool,piece],terrain,[0,1,0,0])
    with pytest.raises(AuthError):
        validate_layout([['hall',0,0,1,0],['bench',0,0,1,0,1]],terrain)
