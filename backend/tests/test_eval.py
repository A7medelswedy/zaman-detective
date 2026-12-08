from eval import run_eval


def test_eval_harness_all_green():
    assert run_eval.main(write=False) == 0
