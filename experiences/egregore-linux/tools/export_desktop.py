# SPDX-License-Identifier: GPL-3.0-or-later
"""Export the standalone PC or Armada project from disposable staging."""
from pathlib import Path
import re
import shlex
import shutil
import subprocess

from bootstrap.pack import ARMADA, LINUX, check_executable

TOOLS = Path(__file__).resolve().parent
INCLUDE = re.compile(r'^[ \t]*#\s*include\s+"([^"]+)"[ \t]*$', re.M)


def _replace(file, old, new, *, until=None):
    contents = file.read_text(encoding='utf-8')
    if contents.count(old) != 1 or (until and contents.count(until) != 1):
        raise ValueError(f'Review the export setting in {file.name}: {old}')
    if until:
        start = contents.index(old)
        old = contents[start:contents.index(until, start)]
    file.write_text(contents.replace(old, new), encoding='utf-8')


def _desktop_workers(avatar):
    _replace(avatar/'world_records.gd', 'ProjectSettings.globalize_path("res://").path_join("../records").simplify_path()',
             'OS.get_executable_path().get_base_dir().path_join("records")')
    _replace(avatar/'world_records.gd', 'pack.path_join("secure-channel.py")', 'pack.path_join("secure-channel.pyc")')
    _replace(avatar/'comms/fluxer_voice.gd', '_records().path_join("field_voice.py")', '_records().path_join("field_voice.pyc")')


def _armada_workers(avatar):
    # An ARM64 PCK carries its own signed helpers, just like the PC PCK.
    # Never look for workers in the parent directory of the installation.
    _desktop_workers(avatar)
    voice = avatar/'comms/fluxer_voice.gd'
    _replace(voice, 'OS.get_name() in ["Linux","Windows"] and Engine.get_architecture_name()=="x86_64"',
             'OS.get_name()=="Linux"')
    _replace(voice, ' if OS.get_name()=="Linux" and OS.has_environment("EGREGORE_TITLE"):', '',
             until=' return WORKER')


def _packed_paths(game):
    _replace(game/'scripts/egregore_flight.gd', 'FileAccess.file_exists(MARKET_SCRIPT)', 'ResourceLoader.exists(MARKET_SCRIPT)')
    _replace(game/'scripts/companion_voice.gd',
             'ProjectSettings.globalize_path("res://project.godot").simplify_path()!=root.path_join("game/project.godot")',
             'not OS.has_feature("template") or not FileAccess.file_exists(root.path_join("godot.pck"))')
    # The news panel reads raw JPEG bytes. Retain those in the PCK.
    (game/'title/news.jpg.import').write_text('[remap]\n\nimporter="keep"\n', encoding='utf-8')


def _expand(shader, game, parents=()):
    if shader in parents or not shader.is_relative_to(game):
        raise ValueError(f'Cyclic or external shader include: {shader}')
    def inject(match):
        path = match[1]
        file = game/path[6:] if path.startswith('res://') else shader.parent/path
        return '\n' + _expand(file.resolve(), game, parents + (shader,)) + '\n'
    return INCLUDE.sub(inject, shader.read_text(encoding='utf-8'))


def _shaders(game, run):
    # Godot otherwise ships plain .gdshader and .gdshaderinc files by default.
    # Keep GPU instructions intact, including any required attribution comments.
    shaders = sorted(game.rglob('*.gdshader'))
    for shader in shaders:
        shader.write_text(_expand(shader, game), encoding='utf-8')
    run('--script', TOOLS/'pack_shaders.gd', '--', *('res://'+p.relative_to(game).as_posix() for p in shaders))
    for shader in shaders + list(game.rglob('*.gdshaderinc')):
        shader.unlink()
        shader.with_suffix(shader.suffix+'.uid').unlink(missing_ok=True)
    for file in game.rglob('*'):
        if file.suffix in ('.gd', '.tres', '.tscn'):
            source = file.read_text(encoding='utf-8')
            packed = source.replace('.gdshader"', '.shader.res"').replace(".gdshader'", ".shader.res'")
            if source != packed:
                file.write_text(packed, encoding='utf-8')


def release_template(editor, templates, host, *, armada):
    target = ARMADA if armada else LINUX
    runtime = templates/('linux_release.arm64' if armada else 'linux_release.x86_64')
    check_executable(host, target)
    check_executable(runtime, target)
    version = (templates/'version.txt').read_text().strip()
    if not version.startswith('4.7.') or not subprocess.check_output([editor, '--version'], text=True).strip().startswith(version+'.'):
        raise ValueError('Use matching Godot 4.7 release templates and editor')
    return runtime


def _preset(game, armada):
    preset = game/'export_presets.cfg'
    shutil.copyfile(TOOLS/'desktop_preset.cfg', preset)
    if not armada:
        return 'Egregore Desktop'
    _replace(preset, 'Egregore Desktop', 'Egregore Armada')
    _replace(preset, 'binary_format/architecture="x86_64"', 'binary_format/architecture="arm64"')
    _replace(preset, 'texture_format/s3tc_bptc=true', 'texture_format/s3tc_bptc=false')
    _replace(preset, 'texture_format/etc2_astc=false', 'texture_format/etc2_astc=true')
    # The SDK can use browser audio if the device has no native voice worker.
    _replace(preset, 'title/news.jpg"', 'title/news.jpg,addons/avatar/comms/voice.html,'
             'addons/avatar/comms/audio.js,addons/avatar/comms/*.js.gz"')
    return 'Egregore Armada'


def export_desktop(out, editor, runtime, env, *, armada=False):
    game = out/'game'

    def run(*args):
        process = subprocess.run([editor, '--headless', '--path', game, *args],
                                 env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if process.returncode or 'ERROR:' in process.stdout:
            messages = [s for s in process.stdout.splitlines() if 'ERROR:' in s][:8]
            raise RuntimeError('\n'.join(messages) + '\n' + process.stdout[-2000:])
        if '--script' in args:
            print(process.stdout.strip())
    if armada:
        _armada_workers(game/'addons/avatar')
        shutil.copyfile(game/'addons/avatar/comms/LICENSE.livekit.txt', game/'licenses/LICENSE.livekit.txt')
    else:
        _desktop_workers(game/'addons/avatar')
    _packed_paths(game)
    _shaders(game, run)
    preset = _preset(game, armada)
    run('--editor', '--import')
    run('--export-pack', preset, out/'godot.pck')
    with (out/'godot.pck').open('rb') as stream:
        if stream.read(4) != b'GDPC':
            raise ValueError('Expected a compiled Godot export')
    shutil.copyfile(runtime, out/'godot')
    (out/'godot').chmod(0o755)
    shutil.copytree(game/'licenses', out/'licenses')
    shutil.copytree(game/'market/licenses', out/'licenses/market')
    shutil.copyfile(game/'market/LICENSE', out/'licenses/market/LICENSE')
    runner = shlex.split(env.get('EGREGORE_ARMADA_RUNNER', '')) if armada else []
    subprocess.run([*runner, out/'records/python3', '-I', '-B', TOOLS/'compile_workers.py'], check=True, env=env)
    shutil.rmtree(game)
