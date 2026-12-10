"""下载回归：临时坏响应可重试，永久校验失败不得覆盖已有文件。"""

import hashlib
import http.client
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import mirror


class Response(io.BytesIO):
    url = 'https://example.invalid/archive'


class BrokenResponse(Response):
    def read(self, size=-1):
        raise http.client.IncompleteRead(b'partial', 10)


class DownloadTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.target = Path(self.directory.name) / 'glossary.qjz'
        self.good = b'complete archive'
        self.digest = hashlib.sha256(self.good).hexdigest()

    def download_with(self, responses):
        with patch.object(mirror, 'race', side_effect=responses) as race, \
             patch.object(mirror.time, 'sleep'), \
             patch('sys.stderr', new_callable=io.StringIO):
            mirror.download(['https://example.invalid/archive'], self.digest, self.target)
        return race.call_count

    def test_mismatch_then_valid_retry(self):
        self.assertEqual(self.download_with([[Response(b'bad')], [Response(self.good)]]), 2)
        self.assertEqual(self.target.read_bytes(), self.good)
        self.assertFalse(self.target.with_suffix('.qjz.part').exists())

    def test_incomplete_read_then_valid_retry(self):
        self.assertEqual(self.download_with([[BrokenResponse()], [Response(self.good)]]), 2)
        self.assertEqual(self.target.read_bytes(), self.good)

    def test_next_mirror_can_succeed_in_same_attempt(self):
        self.assertEqual(self.download_with([[Response(b'bad'), Response(self.good)]]), 1)

    def test_permanent_mismatch_preserves_existing_file(self):
        self.target.write_bytes(b'previous archive')
        with patch.object(mirror, 'race', side_effect=[[Response(b'bad')] for _ in range(3)]) as race, \
             patch.object(mirror.time, 'sleep'), \
             patch('sys.stderr', new_callable=io.StringIO):
            with self.assertRaises(SystemExit):
                mirror.download(['https://example.invalid/archive'], self.digest, self.target)
        self.assertEqual(race.call_count, 3)
        self.assertEqual(self.target.read_bytes(), b'previous archive')
        self.assertFalse(self.target.with_suffix('.qjz.part').exists())

    def test_unavailable_mirrors_are_bounded(self):
        with self.assertRaises(SystemExit):
            self.download_with([[], [], []])
        self.assertFalse(self.target.exists())


if __name__ == '__main__':
    unittest.main()
