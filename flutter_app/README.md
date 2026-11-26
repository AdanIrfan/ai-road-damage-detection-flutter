# RoadWatch Flutter app (`flutter_app/`)

One Flutter codebase for **Android, iOS and Web** that replaces the React frontend in `frontend/`.
It talks only to the existing Node.js main backend (`backend/api/`) through the same `/api/v1`
endpoints, the same cookie-based session, CSRF protection and chat WebSocket.

Full setup and run instructions are added in the final migration phase (see `docs/`).

Quick start (development):

```bash
. ~/opt/flutter-env.sh          # toolchain installed in user space
cd flutter_app
flutter pub get
flutter run -d web-server --web-port 5173 --dart-define=API_BASE_URL=http://localhost:3000
```
