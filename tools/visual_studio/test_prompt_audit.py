import unittest
from prompt_audit import inspect_text,report
from prompts import positive,NEGATIVE

class Tokenizer:
    model_max_length=5
    def __call__(self,text,**kwargs):
        assert kwargs["truncation"] is False and kwargs["add_special_tokens"]
        return {"input_ids":[0]+list(range(2,len(text.split())+2))+[1]}
    def decode(self,ids,**kwargs):
        return " ".join(map(str,ids))

class PromptTests(unittest.TestCase):
    def test_boundary_and_omitted_content(self):
        self.assertFalse(inspect_text(Tokenizer(),"one two three")["truncated"])
        row=inspect_text(Tokenizer(),"one two three four five")
        self.assertTrue(row["truncated"])
        self.assertEqual(row["omitted_text"],"5 6")
        self.assertEqual(row["tokens"],7)

    def test_variants_share_prompt_but_both_encoders_reported(self):
        row={"id":"x","kind":"prop","subject":"desk lamp","variant":0}
        result=report([row,dict(row,variant=1)],{"tokenizer":Tokenizer(),"tokenizer_2":Tokenizer()})
        self.assertEqual(result["subjects"],1)
        self.assertEqual(result["truncated_subjects"],1)
        self.assertEqual(set(result["rows"][0]["encoders"]),{"tokenizer","tokenizer_2"})

    def test_historical_strings(self):
        self.assertEqual(positive({"kind":"prop","subject":"desk lamp"}),"Photoreal industrial product catalog photograph of a single original desk lamp, believable contemporary near-future Morrow Bay design, functional engineering, physically plausible detail, entire object centered, three quarter view, isolated on uniform neutral gray studio backdrop, diffuse light, no shadows on background, no lettering")
        self.assertEqual(positive({"kind":"material","subject":"stone"}),"Photoreal flat orthographic material reference of stone, uniform diffuse illumination, surface fills entire square, realistic fine detail, no perspective, no objects, no lettering, no directional shadows")
        self.assertEqual(NEGATIVE,"cartoon, illustration, logo, watermark, text, multiple objects, cropped, dramatic shadows, blurry, deformed")
