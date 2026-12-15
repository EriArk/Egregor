# Fluxer for first-party clients

Only instantiate after a user opens communications. Never attach a Fluxer session to a world record, addon context, lobby packet or save game. The interactive desktop handoff is a full user session with separate consent. A voice worker only ever receives a room grant.

The browser audio fallback ships the unmodified UMD and E2EE worker builds of
[LiveKit JS 2.26.3](https://www.npmjs.com/package/livekit-client/v/2.26.3)
under Apache-2.0 (LICENSE.livekit.txt). Reproduce with:
```
npm pack livekit-client@2.26.3
for f in umd e2ee.worker; do
  tar xOf livekit-client-2.26.3.tgz package/dist/livekit-client.$f.js | gzip -cn9 >livekit-$f.js.gz
done
```
