import unittest
from setup_hardware_plan import recommend


def gpu(total,free):
    return {"total_mib":total*1024,"free_mib":free*1024}


class HardwarePlan(unittest.TestCase):
    def test_reference_machine(self):
        p=recommend([gpu(12,11)],32*1024)
        self.assertEqual(p["llm"]["first_trial"],["qwen3.5:9b","gemma4:12b"])
        self.assertIn({"model":"gemma4:26b-a4b","mode":"manual capacity/offload trial; no fit claim"},p["llm"]["separate_trials"])
        self.assertFalse(p["automatic_install"])
        self.assertFalse(p["production_enabled"])

    def test_busy_gpu(self):
        p=recommend([gpu(12,3)],12*1024)
        self.assertEqual(p["llm"]["first_trial"],[])
        self.assertEqual(p["visual"],"manual-validation-required")
        self.assertEqual(p["music"],"manual-validation-required")

    def test_unknown_and_multiple(self):
        for rows in ([],[gpu(12,11),gpu(12,11)]):
            p=recommend(rows,None)
            self.assertEqual(p["llm"]["first_trial"],[])
            self.assertEqual(p["llm"]["separate_trials"],[])
        self.assertEqual(recommend([gpu(4,5)],None)["gpu_state"],"invalid-telemetry")

    def test_larger_model_is_separate(self):
        p=recommend([gpu(32,28)],64*1024)
        self.assertEqual(p["llm"]["first_trial"],["qwen3.5:9b","gemma4:12b"])
        self.assertIn({"model":"gemma4:26b-a4b","mode":"sequential GPU candidate trial"},p["llm"]["separate_trials"])
