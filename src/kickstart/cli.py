import argparse
import os
import re
import shutil
import stat
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from textwrap import dedent


DEFAULT_REPOS_DIR = Path(os.environ.get("KICKSTART_REPOS", Path.home() / "Repos"))
RULES_DIR = Path(__file__).parent / "rules"
TEMPLATES_DIR = Path(__file__).parent / "templates"
VALID_PROJECT_NAME = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
GITIGNORE_ENTRIES = (
    ".cursor/*",
    "!.cursor/rules/",
    "!.cursor/rules/**",
    ".docs/",
    ".venv/",
    ".vscode/",
    "__pycache__/",
)
REQUIRED_COMMANDS = ("git", "uv")


@dataclass(frozen=True)
class Project:
    name: str
    description: str | None
    repos_dir: Path
    directory: Path
    python_version: str | None
    open_cursor: bool


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    project = project_from_args(parser.parse_args(argv))

    try:
        validate_project(project)
        create_project(project)
    except KickstartError as error:
        print(f"kickstart: {error}", file=sys.stderr)
        return 1

    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="kickstart",
        description="Create a uv-managed Python project with default Cursor rules.",
        epilog=dedent(
            """\
            examples:
              kickstart my_project
              kickstart my_project "Short project description"

            The project name is a folder/package-style name: use no quotes,
            no spaces, and only letters, numbers, dots, underscores, or hyphens.
            Put the optional description in quotes if you want to keep it together.
            """
        ),
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    parser.add_argument(
        "name",
        help="Project folder name, for example: my_project. No spaces or quotes.",
    )
    parser.add_argument(
        "description",
        nargs="*",
        help="Optional short project description. Quotes are optional.",
    )
    parser.add_argument(
        "--repos-dir",
        type=Path,
        default=DEFAULT_REPOS_DIR,
        help=f"Folder where projects are created. Default: {DEFAULT_REPOS_DIR}",
    )
    parser.add_argument(
        "--python",
        dest="python_version",
        help="Python version to request from uv, for example: 3.12",
    )
    parser.add_argument(
        "--no-open",
        action="store_true",
        help="Create the project without opening Cursor.",
    )
    return parser


def project_from_args(args: argparse.Namespace) -> Project:
    project_name = args.name.strip()
    repos_dir = args.repos_dir.expanduser().resolve()
    return Project(
        name=project_name,
        description=" ".join(args.description).strip() or None,
        repos_dir=repos_dir,
        directory=repos_dir / project_name,
        python_version=args.python_version,
        open_cursor=not args.no_open,
    )


def validate_project(project: Project) -> None:
    if not VALID_PROJECT_NAME.fullmatch(project.name):
        raise KickstartError(
            "project names must start with a letter or number and contain only "
            "letters, numbers, dots, underscores, or hyphens"
        )

    if not project.repos_dir.exists():
        raise KickstartError(f"repos directory does not exist: {project.repos_dir}")

    if not project.repos_dir.is_dir():
        raise KickstartError(f"repos path is not a directory: {project.repos_dir}")

    if project.directory.exists():
        raise KickstartError(f"project directory already exists: {project.directory}")

    require_commands(REQUIRED_COMMANDS)


def require_commands(commands: tuple[str, ...]) -> None:
    missing_commands = [command for command in commands if shutil.which(command) is None]
    if missing_commands:
        raise KickstartError(f"command not found on PATH: {', '.join(missing_commands)}")


def create_project(project: Project) -> None:
    project.directory.mkdir(parents=False)

    try:
        populate_project(project)
    except BaseException:
        print(f"Setup failed, removing {project.directory}", file=sys.stderr)
        remove_directory(project.directory)
        raise

    print_next_steps(project)

    if project.open_cursor:
        open_in_cursor(project.directory)


def populate_project(project: Project) -> None:
    run_uv_init(project)
    ensure_empty_directory(project.directory / "src")
    (project.directory / ".docs").mkdir(exist_ok=True)
    ensure_gitignore_entries(project.directory / ".gitignore", GITIGNORE_ENTRIES)
    run(["git", "init"], cwd=project.directory)
    run(["uv", "sync"], cwd=project.directory)
    write_cursor_rules(project.directory)
    write_agents_md(project.directory, ".cursor/rules")
    copy_templates(project.directory)


def remove_directory(directory: Path) -> None:
    # Git marks object files read-only on Windows, which rmtree cannot delete as-is.
    def clear_readonly_and_retry(function, path, _error) -> None:
        os.chmod(path, stat.S_IWRITE)
        function(path)

    if sys.version_info >= (3, 12):
        shutil.rmtree(directory, onexc=clear_readonly_and_retry)
    else:
        shutil.rmtree(directory, onerror=clear_readonly_and_retry)


def run_uv_init(project: Project) -> None:
    command = [
        "uv",
        "init",
        ".",
        "--bare",
        "--vcs",
        "none",
        "--name",
        project.name,
    ]

    if project.description is None:
        command.append("--no-description")
    else:
        command.extend(["--description", project.description])

    if project.python_version:
        command.extend(["--python", project.python_version])

    run(command, cwd=project.directory)


def ensure_empty_directory(directory: Path) -> None:
    if directory.exists() and not directory.is_dir():
        raise KickstartError(f"expected a directory but found a file: {directory}")

    directory.mkdir(exist_ok=True)
    for child in directory.iterdir():
        if child.is_dir():
            shutil.rmtree(child)
        else:
            child.unlink()


def write_cursor_rules(project_dir: Path) -> None:
    rule_files = sorted(RULES_DIR.glob("*.mdc"))
    if not rule_files:
        raise KickstartError(f"no rules found in {RULES_DIR}")

    rules_dir = project_dir / ".cursor" / "rules"
    shutil.copytree(RULES_DIR, rules_dir, dirs_exist_ok=True)
    print(f"Copied {len(rule_files)} Cursor rules into {rules_dir}")


def write_agents_md(project_dir: Path, rules_path: str) -> None:
    agents_path = project_dir / "AGENTS.md"
    agents_path.write_text(
        "\n".join(
            [
                "# Agent instructions",
                "",
                f"Read every file in `{rules_path}/` and follow it.",
                "",
            ]
        ),
        encoding="utf-8",
    )
    print(f"Wrote {agents_path}")


def copy_templates(project_dir: Path) -> None:
    shutil.copytree(TEMPLATES_DIR, project_dir, dirs_exist_ok=True)
    copied = sorted(path.relative_to(TEMPLATES_DIR).as_posix() for path in TEMPLATES_DIR.rglob("*") if path.is_file())
    print(f"Copied templates: {', '.join(copied)}")


def ensure_gitignore_entries(gitignore: Path, entries: tuple[str, ...]) -> None:
    lines = gitignore.read_text(encoding="utf-8").splitlines() if gitignore.exists() else []
    existing_entries = {gitignore_entry_key(line) for line in lines}
    missing_entries = [entry for entry in entries if gitignore_entry_key(entry) not in existing_entries]

    if not missing_entries:
        return

    if lines and lines[-1] != "":
        lines.append("")
    lines.extend(missing_entries)
    gitignore.write_text("\n".join(lines) + "\n", encoding="utf-8")


def gitignore_entry_key(entry: str) -> str:
    return entry.strip().rstrip("/")


def print_next_steps(project: Project) -> None:
    print()
    print(f"Created {project.name} at {project.directory}")
    print("Next steps:")
    print(f"  cd {project.directory}")
    print("  git status")
    print("  uv run python --version")


def open_in_cursor(project_dir: Path) -> None:
    cursor_command = shutil.which("cursor")
    if cursor_command is None:
        print("Cursor command was not found on PATH, so the project was not opened.")
        return

    try:
        subprocess.Popen(
            [cursor_command, "."],
            cwd=project_dir,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        print("Opened project in Cursor.")
    except OSError as error:
        print(f"Could not open Cursor automatically: {error}")


def run(command: list[str], *, cwd: Path) -> None:
    formatted_command = subprocess.list2cmdline(command)
    print(f"> {formatted_command}", flush=True)
    try:
        subprocess.run(command, cwd=cwd, check=True)
    except FileNotFoundError as error:
        raise KickstartError(f"command not found: {command[0]}") from error
    except subprocess.CalledProcessError as error:
        raise KickstartError(
            f"command failed with exit code {error.returncode}: {formatted_command}"
        ) from error


class KickstartError(Exception):
    """Raised for user-facing setup errors."""
