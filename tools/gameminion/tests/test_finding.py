"""The server should find the person's game without being told where it is."""
import core


def test_finds_the_game(tmp_path, monkeypatch):
    monkeypatch.delenv("GAMEMINION_PROJECT", raising=False)
    monkeypatch.delenv("CLAUDE_PROJECT_DIR", raising=False)
    monkeypatch.chdir(tmp_path)
    assert core.find_game() == tmp_path.resolve(), "with no game yet, work here"
    (tmp_path / "my_quest").mkdir()
    (tmp_path / "my_quest/project.godot").touch()
    assert core.find_game() == (tmp_path / "my_quest").resolve()
    (tmp_path / "project.godot").touch()
    assert core.find_game() == tmp_path.resolve()
    monkeypatch.setenv("GAMEMINION_PROJECT", str(tmp_path / "my_quest"))
    assert core.find_game() == (tmp_path / "my_quest").resolve()
