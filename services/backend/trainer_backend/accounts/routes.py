# SPDX-License-Identifier: GPL-3.0-or-later
from typing import Literal
from uuid import UUID
from urllib.parse import parse_qs
from datetime import datetime,timezone

from fastapi import APIRouter, Request, Header, Query
from fastapi.responses import HTMLResponse, RedirectResponse, Response
from pydantic import BaseModel, ConfigDict, Field
from starlette.concurrency import run_in_threadpool

from .provider import AuthError

router = APIRouter()
COOKIE = '__Host-traineros-login'


def wire(value):
    """Wire timestamps are UTC Z; revisions are decimal strings as in the SDK contract."""
    if isinstance(value,dict):
        return {key:str(item) if key=='revision' else wire(item) for key,item in value.items()}
    if isinstance(value,list):
        return [wire(item) for item in value]
    if isinstance(value,datetime):
        return value.astimezone(timezone.utc).isoformat().replace('+00:00','Z')
    if isinstance(value,UUID):
        return str(value)
    return value


class StrictBody(BaseModel):
    model_config = ConfigDict(extra='forbid', strict=True)


class LoginBegin(StrictBody):
    flow: Literal['oauth','social'] = 'oauth'
    provider: Literal['fluxer']
    device_label: str = Field(min_length=1,max_length=64,pattern=r'^[^\x00-\x1f\x7f]+$')
    claim_challenge: str = Field(pattern=r'^[A-Za-z0-9_-]{43}$')
    claim_challenge_method: Literal['S256']
    return_uri: str|None = Field(default=None,max_length=128)
    expected_subject: str|None = Field(default=None,pattern=r'^[0-9]{1,32}$')


class LoginClaim(StrictBody):
    attempt_id: str = Field(pattern=r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
    claim_verifier: str = Field(pattern=r'^[A-Za-z0-9._~-]{43,128}$')
    handoff_token: str|None = Field(default=None,pattern=r'^[A-Za-z0-9_-]{43}$')


class SocialVerify(StrictBody):
    attempt_id: str = Field(pattern=r'^[0-9a-fA-F-]{36}$')
    claim_verifier: str = Field(pattern=r'^[A-Za-z0-9._~-]{43,128}$',repr=False)
    fluxer_token: str = Field(min_length=16,max_length=4096,repr=False)


@router.post('/v1/auth/fluxer/session',status_code=204)
def social_verify(body: SocialVerify, request: Request):
    try:
        attempt = UUID(body.attempt_id)
    except ValueError:
        raise AuthError('invalid_request',400) from None
    service(request).verify_social(attempt,body.claim_verifier,body.fluxer_token)
    return Response(status_code=204)


class ProfileName(StrictBody):
    display_name: str = Field(min_length=1,max_length=96)
    revision: str = Field(pattern=r'^[1-9][0-9]{0,18}$')


@router.put('/v1/me/profile/name')
def profile_name(body: ProfileName, request: Request):
    return wire(service(request).rename(bearer(request),body.display_name,int(body.revision)))


class Refresh(StrictBody):
    refresh_token: str = Field(pattern=r'^[A-Za-z0-9_-]{43}$')
    recovery_proof: str|None = Field(default=None,pattern=r'^[A-Za-z0-9_-]{43}$')


def service(request):
    result = request.app.state.accounts
    if result is None:
        raise AuthError('provider_not_configured',503)
    return result


def bearer(request):
    header = request.headers.get('authorization','')
    if not header.startswith('Bearer ') or len(header)!=50:
        raise AuthError()
    return header[7:]


@router.post('/v1/auth/login-attempts',status_code=201)
def begin(body: LoginBegin, request: Request, idempotency_key: UUID = Header()):
    return wire(service(request).begin(idempotency_key,body.model_dump(exclude_none=True)))


@router.get('/v1/auth/fluxer/start',include_in_schema=False)
def start(request: Request, attempt_id: UUID, ticket: str=Query(pattern=r'^[A-Za-z0-9_-]{43}$')):
    if any('prefetch' in request.headers.get(key,'').lower() for key in ('purpose','sec-purpose')):
        return Response(status_code=204,headers={'Cache-Control':'no-store'})
    try:
        cookie, native_url = service(request).start(attempt_id,ticket,request.cookies.get(COOKIE))
    except AuthError as exc:
        if exc.code!='login_restart_required':
            raise
        return HTMLResponse(
            '<!doctype html><html lang="en"><meta charset="utf-8"><meta name="color-scheme" content="light dark">'
            '<meta name="viewport" content="width=device-width,initial-scale=1">'
            '<title>OctoFox · Fluxer</title><main><h1>Return to your game</h1>'
            '<p>This sign-in link is no longer available. If you are already signed in, close this tab.</p>'
            '<p>Otherwise select <b>Cancel sign-in</b> in the app, then <b>Sign in with Fluxer</b>. '
            'Continue in the newest tab only.</p>'
            '<hr><section lang="ru"><h2>Вернитесь в игру</h2><p>Ссылка больше не действует. '
            'Если вы уже вошли, закройте вкладку.</p><p>Если игра ждёт входа, нажмите '
            '<b>Cancel sign-in</b>, затем <b>Sign in with Fluxer</b>. Продолжите в последней открытой вкладке.</p>'
            '</section></main></html>',status_code=409,headers={'Cache-Control':'no-store'})
    response = HTMLResponse('<!doctype html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
        '<title>Вход в OctoFox OS</title><h1>Вход в OctoFox OS</h1>'
        '<p>Введите 8 цифр, которые показаны в OctoFox OS на вашем устройстве. '
        'Если вы не начинали вход, закройте это окно. Не вводите код, присланный другим человеком.</p>'
        '<form method="post" action="/v1/auth/fluxer/confirm">'
        f'<input type="hidden" name="attempt_id" value="{attempt_id}">'
        f'<input type="hidden" name="proof" value="{cookie}">'
        '<label>Код из OctoFox OS <input name="code" inputmode="numeric" pattern="[0-9]{8}" minlength="8" maxlength="8" autocomplete="off" required></label>'
        '<button type="submit">Продолжить через Fluxer</button></form></html>')
    if native_url:
        response = RedirectResponse(native_url,status_code=303)
    response.set_cookie(COOKIE,cookie,secure=True,httponly=True,samesite='lax',path='/',max_age=600)
    return response


@router.post('/v1/auth/fluxer/confirm',include_in_schema=False)
async def confirm(request: Request):
    accounts=service(request)
    if request.headers.get('origin')!=accounts.config.public_base:
        raise AuthError('confirmation_rejected',403)
    try:
        form=parse_qs((await request.body()).decode('ascii'),strict_parsing=True,max_num_fields=3)
        if set(form)!={'attempt_id','proof','code'} or any(len(values)!=1 for values in form.values()):
            raise ValueError()
        attempt=UUID(form['attempt_id'][0]);code=form['code'][0];proof=form['proof'][0]
        if len(code)!=8 or not code.isascii() or not code.isdigit() or len(proof)!=43:
            raise ValueError()
    except (ValueError,UnicodeError):
        raise AuthError('invalid_request',400) from None
    url=await run_in_threadpool(accounts.confirm,attempt,request.cookies.get(COOKIE,''),proof,code)
    return RedirectResponse(url,status_code=303)


@router.get('/v1/auth/callback/fluxer',include_in_schema=False)
def callback(request: Request, state: str=Query(pattern=r'^[A-Za-z0-9_-]{43}$'),
             code: str|None=Query(default=None,min_length=1,max_length=2048),
             error: str|None=Query(default=None,max_length=128)):
    native_url = service(request).callback(state,request.cookies.get(COOKIE,''),code,error)
    response = HTMLResponse('<!doctype html><html lang="ru"><meta charset="utf-8"><title>OctoFox OS</title>'
        '<h1>Аккаунт Fluxer подтверждён</h1><p>Вернитесь в OctoFox OS, чтобы завершить вход. Это окно можно закрыть.</p></html>')
    if native_url:
        response = RedirectResponse(native_url,status_code=303)
    response.delete_cookie(COOKIE,secure=True,httponly=True,samesite='lax',path='/')
    return response


@router.post('/v1/auth/login-attempts/claim')
def claim(body: LoginClaim, request: Request):
    return wire(service(request).claim(UUID(body.attempt_id),body.claim_verifier,body.handoff_token))


@router.post('/v1/auth/refresh')
def refresh(body: Refresh, request: Request):
    return wire(service(request).refresh(body.refresh_token,body.recovery_proof))


@router.get('/v1/auth/sessions')
def sessions(request: Request):
    return wire(service(request).sessions(bearer(request)))


@router.delete('/v1/auth/sessions/{session_id}',status_code=204)
def revoke(session_id: UUID, request: Request):
    service(request).revoke(bearer(request),session_id)
    return Response(status_code=204)


@router.get('/v1/me')
def me(request: Request):
    return wire(service(request).me(bearer(request)))


class AvatarUpdate(StrictBody):
    avatar: dict | None


@router.get('/v1/me/profile')
def profile(request: Request):
    return wire(service(request).profile(bearer(request)))


@router.put('/v1/me/profile/avatar')
def avatar(body: AvatarUpdate, request: Request):
    return wire(service(request).profile(bearer(request),avatar=body.avatar))
