# Tests for the parts of handler.py that are given to you.
# They run on your computer without AWS: boto3 is replaced by a fake.
# Run them with: python3 -m pytest -q
import sys
from decimal import Decimal
from pathlib import Path
from unittest.mock import MagicMock

import pytest

sys.modules["boto3"] = MagicMock()  # a fake boto3, so no test talks to AWS
import handler  # noqa: E402

KEY = "s07/input/cells1.png"
DATA = Path(__file__).parent.parent / "data"


def test_handler_returns_sample_id_from_key(monkeypatch):
    monkeypatch.setattr(handler, "read_object", lambda key: b"")
    monkeypatch.setattr(handler, "analyse", lambda data: {"sampleId": "other", "x": 1})
    assert handler.lambda_handler({"key": KEY}, None) == {"sampleId": "cells1", "x": 1}


def test_handler_reports_not_implemented_clearly(monkeypatch):
    monkeypatch.setattr(handler, "read_object", lambda key: b"")
    with pytest.raises(NotImplementedError, match="Milestone 2"):
        handler.lambda_handler({"key": KEY}, None)


def test_write_result_turns_floats_into_decimals(monkeypatch):
    monkeypatch.setenv("TABLE", "s07-day2-results")
    handler.write_result({"sampleId": "S1", "score": 0.5})
    table = handler.boto3.resource.return_value.Table
    table.assert_called_with("s07-day2-results")
    table.return_value.put_item.assert_called_with(Item={"sampleId": "S1", "score": Decimal("0.5")})


def test_samples_are_small():
    assert len(list((DATA / "input").iterdir())) == 3
    assert len(list((DATA / "broken").iterdir())) == 1
    assert sum(f.stat().st_size for f in DATA.rglob("*") if f.is_file()) < 200_000
