from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from check_coverage import check, coverage


class CoverageTests(unittest.TestCase):
    def test_coverage_counts_unique_lines_and_enforces_both_thresholds(self):
        with tempfile.TemporaryDirectory() as directory:
            report = Path(directory) / 'lcov.info'
            report.write_text('SF:lib/services/a.dart\nDA:1,0\nDA:2,1\nend_of_record\nSF:lib/services/a.dart\nDA:1,2\nend_of_record\nSF:lib/ui.dart\nDA:1,1\nDA:2,0\nend_of_record\n')
            data = coverage(report)
            self.assertTrue(check(data, overall=75, core=100))
            self.assertFalse(check(data, overall=80, core=100))
            self.assertFalse(check({}, overall=0, core=0))

    def test_new_unimported_source_cannot_bypass_the_coverage_gate(self):
        data = {'lib/services/covered.dart': {1: True}}
        self.assertFalse(check(data, source_files=['lib/services/covered.dart', 'lib/services/untested.dart']))
        self.assertTrue(check(data, source_files=['lib/services/covered.dart', 'lib/constants/app_colors.dart']))


if __name__ == '__main__':
    unittest.main()
