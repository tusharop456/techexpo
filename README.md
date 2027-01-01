# Child Safety Monitor · TechExpo

A Flutter prototype for exploring screen-time trends, reviewing alerts and experimenting with weekly summaries. The dashboard combines demonstration data with local analysis. A separate FastAPI application supports several connected features.

**Use synthetic records only.** This project demonstrates software workflows. Its risk scores and generated suggestions have no established validity for making decisions about a child.

## Which parts need a connection?

| Path | Processing and data boundary |
| --- | --- |
| Dashboard and charts | Flutter, Riverpod and fl_chart render app state, including [static demo activities](lib/providers/app_state.dart). A populated screen can reflect sample data. |
| Local database | [Drift](lib/data/database/app_database.dart) opens `db.sqlite` in the application documents directory. Tables cover children, alerts, activity logs, behavioral events and tasks. |
| Daily insights | The [provider](lib/providers/insights_provider.dart) batches recent log queries, separates today's activity from history and calls the local [insights engine](lib/services/insights_engine.dart). Empty results or errors can lead to demo insights. |
| Content scan | The [scanner](lib/services/content_scanner_service.dart) sends content, type and age to `/content/scan`. The backend can forward content to a hosted model. |
| Weekly report | The [report client](lib/services/weekly_report_service.dart) sends a profile ID, name, age, week range and app activity with durations and timestamps to `/reports/weekly`. |
| Screen-time suggestions | The UI sends a demo name, age and usage data to `/screentime/suggest`. The Python service includes a Groq inference path. |
| Alerts | The [WebSocket client](lib/services/realtime_alert_service.dart) uses a fixed demo parent ID and reconnects after disconnects. Live delivery depends on the backend. |

[Startup](lib/main.dart) checks backend health and attempts a WebSocket connection. Local computations and stored data do not intrinsically require inference. A running dashboard does not establish that the backend, model or live alert connection works.

### What the score means

The standalone [Dart risk engine](lib/services/risk_engine.dart) weights duration and interaction frequency at 30% each and contact counts at 40%. It adjusts for time and age, clamps the result to 0–100 and sets an alert flag above 70.

For a synthetic weekday at 17:00, age 12, four hours of use, 100 interactions and no new or unknown contacts, the calculation is `30 × 0.30 + 20 × 0.30 = 15`. The time and age adjustments are neutral. This is a worked example of the function. The checked-in UI has no direct call to `RiskEngine.calculateRisk`, so dashboard values should not be attributed to that function.

## Run the backend independently

Use Python 3.12 and PowerShell from the project root. Keep `GROQ_API_KEY` unset for a local connectivity check.

```powershell
py -3.12 -m venv .venv
$python = '.\.venv\Scripts\python.exe'
& $python -m pip install -r backend/requirements.txt
& $python -m uvicorn backend.main:app --host 127.0.0.1 --port 8000
```

In a second terminal, run `Invoke-RestMethod http://127.0.0.1:8000/health`. The expected status is `online`. This checks FastAPI reachability only. [Backend requirements](backend/requirements.txt) are unpinned.

The [Python implementation](backend/main.py) uses the Groq client despite the name of the [Flutter insight service](lib/services/gemini_insight_service.dart). Remote generation requires a configured provider and can consume quota. Supply any authorized `GROQ_API_KEY` to the backend process alone. The Flutter bundle requires no `.env`. Run `& $python -m unittest backend.test_contracts -v` to check the routes in process with a fake provider.

## Prepare the Flutter client

Tested on Windows with Flutter 3.50.3, Dart 3.14.3 and the Visual Studio desktop toolchain. The [resolved dependencies](pubspec.lock) require Dart 3.13 or later within 3.x. Use the tested SDK because Flutter pins test packages. Generated [Drift code](lib/data/database/app_database.g.dart) is tracked.

```powershell
flutter --version
flutter doctor
flutter pub get --enforce-lockfile
flutter test --no-pub
flutter build windows --debug --no-pub
flutter devices
flutter run --no-pub -d windows
```

The Windows command assumes a configured Windows target. The database directly imports `dart:io` and `drift/native.dart`. A Chrome launch needs a web-compatible storage path. On a physical phone, `localhost:8000` refers to the phone itself.

[Batch-query tests](test/insights_batch_test.dart), [insight loading](test/insights_loading_test.dart), [chart tests](test/category_chart_test.dart) and the [widget smoke test](test/widget_test.dart) cover separate layers. The smoke test builds a widget tree directly and skips the normal startup path.

## Integration and privacy limits

- During a demo refresh the [insight client](lib/services/gemini_insight_service.dart) checks the `insights_enabled` health flag before sending today's app names, categories, durations and timestamps to `/insights/generate`. A configured backend can forward these fields to Groq. If unavailable, malformed or empty, the remote summary is omitted and local insights remain. See the [mock HTTP tests](test/remote_insights_test.dart).
- The single `/reports/weekly` handler groups the supplied logs by day. With no provider it returns a labeled demo summary and an illustrative score. The average assumes seven days. Category trends are placeholders. The Flutter report screen still needs a running backend.
- Plain HTTP and WebSockets, a shared demo identity and unauthenticated endpoints limit this prototype to private local use. The supplied runner binds to loopback.
- Use invented activity counts, fictional profiles and generated text. Keep personal messages, contact lists, production credentials and real family records out of test runs, screenshots and logs. Local storage by itself provides no guarantee of confidentiality.

No standalone project license is included. Confirm redistribution terms with the maintainer.
