# SPDX-License-Identifier: GPL-3.0-or-later
from concurrent.futures import ThreadPoolExecutor
from uuid import uuid4
import pytest
from test_accounts import account, login
from trainer_backend.accounts.provider import AuthError
from trainer_backend.world_sessions import WorldVisit, update


@pytest.fixture
def call(account):
    players=[]
    for i in range(8):
        account.provider.subject=str(10000+i)
        players.append((login(account)['access_token'],str(uuid4())))
    def run(i, action=None, kind='party', friend=None, ticket=None, **kw):
        if action:
            msg={'action':action, 'kind':kind, 'subject':kw.pop('subject',str(10000+i))}
            if friend is not None:msg['friend']=str(10000+friend)
            if ticket:msg['ticket']=str(ticket)
            kw['signal']=msg
        return update(account,players[i][0],WorldVisit(visit=players[i][1],protocol=1,
            world=kw.pop('world','egregore.0'),visibility=kw.pop('visibility','public'),**kw))
    return run


def offer(call,a,b,kind='party'):
    reply=call(a,'invite',kind,b)
    return next(r['ticket'] for r in reply['tickets'] if r['kind']==kind and r['peer']==str(10000+b))


def test_independent_crews_and_parties(call):
    with pytest.raises(AuthError):call(0,'list',subject='10001')
    one=offer(call,0,1)
    two=offer(call,2,1,'crew')
    assert len(call(1,'list')['tickets'])==2
    with pytest.raises(AuthError):call(3,'accept',ticket=one)
    with pytest.raises(AuthError):call(1,'accept','crew',ticket=one)
    call(1,'accept',ticket=one)
    with pytest.raises(AuthError):call(1,'accept',ticket=one)
    assert len(call(1,'accept','crew',ticket=two)['roster'])==4
    with pytest.raises(AuthError):offer(call,1,3)
    assert len(call(1,'leave')['roster'])==2
    call(2,'leave','crew')
    assert not call(1,'list')['roster']
    t=offer(call,2,1)
    call(1,'decline',ticket=t)
    assert not call(2,'list')['tickets']
    call(2,'cancel',ticket=offer(call,2,1))
    assert not call(1,'list')['tickets']


def test_voice_peers_only_in_accepted_roster(call):
    party = offer(call, 0, 1)
    crew = offer(call, 2, 1, 'crew')
    assert not call(1, 'list')['roster']
    call(1, 'accept', ticket=party)
    both = call(1, 'accept', 'crew', ticket=crew)['roster']
    assert {(r['kind'],r['peer'],r['me'],r['captain']) for r in both} == {
        ('party','10000',False,True), ('party','10001',True,False),
        ('crew','10002',False,True), ('crew','10001',True,False)}
    assert not call(3, 'list')['roster']
    assert {r['peer'] for r in call(0,'list')['roster']} == {'10000','10001'}
    assert {r['peer'] for r in call(1,'leave')['roster']} == {'10001','10002'}
    assert '10001' not in {r['peer'] for r in call(0,'list')['roster']}


def test_party_capacity(call):
    invitations=[offer(call,0,i) for i in range(1,7)]
    def accept(i):
        try:
            call(i+1,'accept',ticket=invitations[i]);return True
        except AuthError:return False
    with ThreadPoolExecutor(max_workers=6) as pool:
        assert sum(pool.map(accept,range(6)))==3
    assert len(call(0,'list')['roster'])==4


def test_exact_world_reject_stale_ticket(call):
    old=call(0)
    for i in (1,2,3):call(i)
    other=call(4)
    assert old['instance']!=other['instance']
    t=offer(call,4,1,'world')
    with pytest.raises(AuthError):call(2,join=str(t))
    joined=call(1,join=str(t))
    assert joined['instance']==other['instance'] and joined['generation']==other['generation']
    with pytest.raises(AuthError):call(1,join=str(t))
    t=offer(call,4,2,'world')
    call(4,leave=True)
    with pytest.raises(AuthError):call(2,join=str(t))
    assert call(2)['instance']==old['instance']


def test_no_bypass_mutual_friends_or_capacity(call):
    call(0,visibility='friends',friends=['10001'])
    with pytest.raises(AuthError):offer(call,0,2,'world')
    t=offer(call,0,1,'world')
    with pytest.raises(AuthError):call(1,join=str(t))
    with pytest.raises(AuthError):call(1,join=str(t),visibility='friends')
    assert len(call(1,join=str(t),visibility='friends',friends=['10000'])['members'])==2
    call(2)
    t=offer(call,2,6,'world')
    for i in range(3,6):call(i)
    with pytest.raises(AuthError):call(6,join=str(t))


def test_crew_channel_requires_actual_captain(call):
    t=offer(call,0,1,'crew')
    members=call(1,'accept','crew',ticket=t)['roster']
    world='crew.'+str(members[0]['group_id'])
    with pytest.raises(AuthError):call(1,world=world)
    lead=call(0,world=world)
    with pytest.raises(AuthError):call(2,world=world)
    assert call(1,world=world)['host']==lead['host']
    call(0,world=world,leave=True)
    with pytest.raises(AuthError):call(1,world=world)
    assert call(0,world=world)['host']==lead['host']
    call(1,'leave','crew')
    with pytest.raises(AuthError):call(1,world=world)
    assert len(call(0,world=world)['members'])==1
