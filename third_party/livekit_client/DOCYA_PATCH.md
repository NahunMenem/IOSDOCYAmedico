Based on LiveKit 2.11.0, with unchanged WebRTC 1.6.0/pod versions.

Apple audio calls and device callbacks use the WebRTC instance registered in the same Flutter engine, with weak ownership and detach cleanup. The factory observer is restored to that engine before audio operations. This addresses singleton replacement by background engines (upstream issue #1206 / PR #1212), without a globally retained stale engine.

Must compile with Xcode and test on physical iOS devices, including background/foreground, engine replacement, microphone permission, Bluetooth and retry, before enabling in production.
