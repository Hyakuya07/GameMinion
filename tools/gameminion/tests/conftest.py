"""Tests that need a real game use the example in this repository."""
import os
from pathlib import Path

os.environ.setdefault("GAMEMINION_PROJECT", str(Path(__file__).parents[3] / "preview/emberheart/game"))
