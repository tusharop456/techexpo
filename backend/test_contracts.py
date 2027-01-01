"""Exercise FastAPI in process using only synthetic records and a fake provider."""
from unittest import IsolatedAsyncioTestCase
from unittest.mock import MagicMock, patch

import httpx

from backend import main


class Contracts(IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.api = httpx.AsyncClient(transport=httpx.ASGITransport(app=main.app),
                                     base_url="http://test")
        self.addAsyncCleanup(self.api.aclose)
        self.log = dict(app_name="Demo", category="education", duration_minutes=15,
                        timestamp="2026-03-02T10:00:00")
        self.payload = {"logs": [self.log]}

    @patch.object(main, "groq_client", None)
    async def test_offline_contract(self):
        paths = [r.path for r in main.app.routes]
        for path in ("/reports/weekly", "/insights/generate"):
            self.assertEqual(paths.count(path), 1)
        health = (await self.api.get("/health")).json()
        self.assertFalse(health["insights_enabled"])
        result = await self.api.post("/insights/generate", json=self.payload)
        self.assertEqual(result.status_code, 503)
        report = await self.api.post("/reports/weekly", json={
            "child": {"child_id": "demo", "child_name": "Example", "age": 12},
            "logs": [self.log, self.log, dict(self.log, timestamp="2026-03-04T12:00:00")],
            "week_start": "2026-03-02", "week_end": "2026-03-08",
        })
        self.assertEqual(report.status_code, 200)
        body = report.json()
        self.assertEqual(body["total_screen_time_minutes"], 45)
        self.assertEqual([day["total_minutes"] for day in body["daily_stats"]], [30, 15])
        self.assertIn("Local demo", body["executive_summary"])
        self.assertEqual(body["concerns"], [])

    async def test_provider_and_error_contracts(self):
        with patch.object(main, "groq_client", MagicMock()) as provider:
            generate = provider.chat.completions.create
            generate.return_value.choices[0].message.content = " Synthetic example "
            async def post(payload):
                return await self.api.post("/insights/generate", json=payload)
            self.assertEqual((await post({"logs": []})).status_code, 400)
            invalid = {"logs": [dict(self.log, duration_minutes=-1)]}
            self.assertEqual((await post(invalid)).status_code, 422)
            generate.assert_not_called()
            self.assertEqual((await post(self.payload)).json(), {"summary": "Synthetic example"})
            generate.side_effect = RuntimeError("internal fixture detail")
            error = await post(self.payload)
            self.assertEqual(error.status_code, 502)
            self.assertNotIn("fixture", error.text)
