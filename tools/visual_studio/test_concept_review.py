import tempfile
import unittest
from pathlib import Path
from batch import digest, write_json
from concept_review import approve, approved

class ConceptReviewTest(unittest.TestCase):
    def test_review_is_bound_to_exact_candidate_and_image(self):
        with tempfile.TemporaryDirectory() as d:
            folder=Path(d)/"reorder.test.v1"
            folder.mkdir()
            job={"key":folder.name,"require_concept_review":True}
            image=folder/"concept.png"
            image.write_bytes(b"original")
            write_json(folder/"image.json",{"job":job,"sha256":digest(image)})
            self.assertFalse(approved(folder,job))
            with self.assertRaises(ValueError):
                approve(folder,"wrong-hash","reviewer")
            approve(folder,digest(image),"reviewer")
            self.assertTrue(approved(folder,job))
            image.write_bytes(b"replacement")
            write_json(folder/"image.json",{"job":job,"sha256":digest(image)})
            self.assertFalse(approved(folder,job))
    def test_legacy_cannot_be_approved_by_new_gate(self):
        with tempfile.TemporaryDirectory() as d:
            folder=Path(d)
            write_json(folder/"image.json",{"job":{"key":folder.name}})
            with self.assertRaises(ValueError):
                approve(folder,"x","reviewer")
