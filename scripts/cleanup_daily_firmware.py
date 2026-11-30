#!/usr/bin/env python3
"""Remove yesterday's multi-profile firmware in Beijing time; dry-run by default."""
import argparse
from datetime import datetime, timedelta, timezone
import json
import os
import re
from urllib.error import HTTPError
from urllib.parse import quote
from urllib.request import Request, urlopen

BEIJING = timezone(timedelta(hours=8))
RELEASE = re.compile(r"multi-an758[13]-(\d{4}\.\d{2}\.\d{2})-\d{2}\.\d{2}\.\d{2}-\d+-\d+\Z")
ARTIFACT = re.compile(r"PonWrt-an758[13]-(\d{4}\.\d{2}\.\d{2})-\d{2}\.\d{2}\.\d{2}-sysupgrade\Z")


def previous_day(now=None):
    now = now or datetime.now(BEIJING)
    return (now.astimezone(BEIJING).date() - timedelta(days=1)).strftime('%Y.%m.%d')


def select_releases(items, day):
    return [item for item in items if not item.get('draft')
            and (match := RELEASE.fullmatch(item.get('tag_name', '')))
            and match.group(1) == day]


def select_artifacts(items, day):
    return [item for item in items if not item.get('expired')
            and (match := ARTIFACT.fullmatch(item.get('name', '')))
            and match.group(1) == day]


class GitHub:
    def __init__(self, repository, token):
        if not re.fullmatch(r'[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+', repository):
            raise ValueError('Expected owner/repository')
        self.base = f'https://api.github.com/repos/{repository}'
        self.token = token

    def request(self, path, method='GET'):
        request = Request(self.base + path, method=method, headers={
            'Authorization': f'Bearer {self.token}',
            'Accept': 'application/vnd.github+json',
            'X-GitHub-Api-Version': '2022-11-28',
            'User-Agent': 'PonWrt-daily-firmware-cleanup',
        })
        try:
            with urlopen(request, timeout=60) as response:
                data = response.read()
                return json.loads(data) if data else None
        except HTTPError as error:
            if method == 'DELETE' and error.code == 404:
                return None  # Already deleted: safe to re-run after interruption.
            raise

    def pages(self, path, key=None):
        result = []
        page = 1
        while True:
            data = self.request(f'{path}?per_page=100&page={page}')
            batch = data[key] if key else data
            result.extend(batch)
            if len(batch) < 100:
                return result
            page += 1


def cleanup(api, day, apply=False):
    # Snapshot every page before deleting so pagination cannot skip entries.
    releases = select_releases(api.pages('/releases'), day)
    artifacts = select_artifacts(api.pages('/actions/artifacts', 'artifacts'), day)
    print(f'Beijing firmware date to remove: {day}; apply={apply}')
    for release in releases:
        print('Release and tag:', release['tag_name'])
        if apply:
            api.request(f"/releases/{int(release['id'])}", 'DELETE')
            api.request('/git/refs/tags/' + quote(release['tag_name'], safe=''), 'DELETE')
    for artifact in artifacts:
        print('Firmware artifact:', artifact['name'], artifact['id'])
        if apply:
            api.request(f"/actions/artifacts/{int(artifact['id'])}", 'DELETE')
    print(f'Matched {len(releases)} releases and {len(artifacts)} firmware artifacts')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true', help='Actually delete matched firmware')
    args = parser.parse_args()
    cleanup(GitHub(os.environ['GITHUB_REPOSITORY'], os.environ['GH_TOKEN']),
            previous_day(), apply=args.apply)
