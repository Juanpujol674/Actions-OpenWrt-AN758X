"""Verify deletion boundaries without contacting GitHub or deleting real assets."""
from datetime import datetime, timezone
import importlib.util
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('cleanup_daily', ROOT / 'scripts/cleanup_daily_firmware.py')
cleanup = importlib.util.module_from_spec(spec)
spec.loader.exec_module(cleanup)


class FakeGitHub(cleanup.GitHub):
    def __init__(self):
        self.calls = []

    def request(self, path, method='GET'):
        self.calls.append((method, path))
        if method == 'DELETE':
            return None
        if path.startswith('/releases?'):
            return [
                {'id': 1, 'tag_name': 'multi-an7581-2026.11.29-18.00.00-123-1'},
                {'id': 2, 'tag_name': 'multi-an7583-2026.11.29-19.00.00-123-1'},
                {'id': 3, 'tag_name': 'multi-an7581-2026.11.30-18.00.00-124-1'},
                {'id': 4, 'tag_name': 'v2026.11.29'},
                {'id': 5, 'tag_name': 'multi-an7581-2026.11.29-18.00.00-125-1', 'draft': True},
                {'id': 6, 'tag_name': 'multi-an7581-2026.11.28-18.00.00-122-1'},
            ]
        return {'artifacts': [
            {'id': 11, 'name': 'PonWrt-an7581-2026.11.29-18.00.00-sysupgrade'},
            {'id': 12, 'name': 'PonWrt-an7583-2026.11.29-19.00.00-sysupgrade'},
            {'id': 13, 'name': 'PonWrt-an7581-diagnostics'},
            {'id': 14, 'name': 'PonWrt-an7581-2026.11.30-18.00.00-sysupgrade'},
            {'id': 15, 'name': 'PonWrt-an7581-2026.11.29-18.00.00-sysupgrade', 'expired': True},
        ]}


class DailyCleanupTests(unittest.TestCase):
    def test_beijing_date_boundary_and_year_rollover(self):
        self.assertEqual(cleanup.previous_day(datetime(2026, 11, 29, 16, tzinfo=timezone.utc)), '2026.11.29')
        self.assertEqual(cleanup.previous_day(datetime(2026, 11, 29, 15, 59, tzinfo=timezone.utc)), '2026.11.28')
        self.assertEqual(cleanup.previous_day(datetime(2026, 12, 31, 16, tzinfo=timezone.utc)), '2026.12.31')

    def test_only_yesterday_matching_firmware_is_deleted(self):
        api = FakeGitHub()
        cleanup.cleanup(api, '2026.11.29', apply=True)
        self.assertEqual(api.calls[0][0], 'GET')
        self.assertEqual(api.calls[1][0], 'GET')
        self.assertEqual([path for method, path in api.calls if method == 'DELETE'], [
            '/releases/1', '/git/refs/tags/multi-an7581-2026.11.29-18.00.00-123-1',
            '/releases/2', '/git/refs/tags/multi-an7583-2026.11.29-19.00.00-123-1',
            '/actions/artifacts/11', '/actions/artifacts/12',
        ])

    def test_default_is_read_only(self):
        api = FakeGitHub()
        cleanup.cleanup(api, '2026.11.29')
        self.assertTrue(all(method == 'GET' for method, _ in api.calls))

    def test_all_pages_are_read(self):
        class Paged(FakeGitHub):
            def request(self, path, method='GET'):
                self.calls.append((method, path))
                return [{'id': n} for n in range(100)] if path.endswith('page=1') else [{'id': 100}]
        api = Paged()
        self.assertEqual(len(api.pages('/releases')), 101)
        self.assertEqual(len(api.calls), 2)
