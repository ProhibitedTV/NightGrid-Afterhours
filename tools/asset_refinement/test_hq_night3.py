import copy
import json
import unittest

from audit_hq_night3 import REGISTER, validate

class TestHQNight3(unittest.TestCase):
    def setUp(self):
        self.data = json.loads(REGISTER.read_text(encoding="utf-8"))
        self.tracked = {p for row in self.data["jobs"] for p in row["sources"]}

    def test_register_is_only_a_plan(self):
        jobs = validate(self.data, self.tracked)
        self.assertEqual(len(jobs),14)
        self.assertEqual(sum(row["lane"]=="lighting" for row in jobs),7)
        self.assertEqual(sum(row["state"]=="existing-evidence" for row in jobs),1)

    def test_reject_unknown_source(self):
        self.data["jobs"][0]["sources"]=["imaginary.gd"]
        with self.assertRaises(ValueError):
            validate(self.data,self.tracked)

    def test_reject_forward_dependency(self):
        self.data["jobs"][0]["depends"]=["delivery"]
        with self.assertRaises(ValueError):
            validate(self.data,self.tracked)

    def test_reject_launch_status(self):
        self.data["status"]="approved"
        with self.assertRaises(ValueError):
            validate(self.data,self.tracked)

if __name__ == "__main__":
    unittest.main()
