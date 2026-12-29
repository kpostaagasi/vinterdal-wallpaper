"""Pack the scene engine into one offline page: make_page.py OUT.html"""
import base64, pathlib, sys
src = pathlib.Path(__file__).resolve().parent / 'engine'
read = lambda n: (src / n).read_text(encoding='utf-8')
parts = '\n\n'.join(read(n) for n in ('data.js', 'ramps.js', 'shaders.js', 'life.js', 'banks.js', 'cords.js', 'stories.js', 'core.js'))
art = base64.b64encode((src / 'art.png').read_bytes()).decode()
FPS = 15
def patch(text, *pairs):
    for old, new in pairs:
        assert text.count(old) == 1, old
        text = text.replace(old, new)
    return text
# The engine draws on a grid of about 600 x 400 cells and then enlarges every picture to the full screen itself. Here the canvas
# keeps the size of the grid and the page enlarges it (image-rendering: pixelated): the same picture with a 25th of the pixels.
parts = patch(parts,
    ('0, canvas.height - rows * k, cols * k, canvas.height, gl.COLOR_BUFFER_BIT', '0, 0, cols, rows, gl.COLOR_BUFFER_BIT'),
    ('gl.viewport(0, canvas.height - rows * k, cols * k, rows * k)', 'gl.viewport(0, 0, cols, rows)'),
    ('gl.uniform1f(u.uCell, k)', 'gl.uniform1f(u.uCell, 1)'),
    ('const D = [canvas.width, canvas.height];', 'const D = [Math.round(W * dpr), Math.round(H * dpr)];'),
    ("cols = Math.ceil(D[0] / k); rows = Math.ceil(D[1] / k)\n", "cols = Math.ceil(D[0] / k); rows = Math.ceil(D[1] / k); canvas.width = cols; canvas.height = rows\n"),
    ('canvas.width = Math.round(w * d); canvas.height = Math.round(h * d); frame()', 'frame()'))
stage = patch(read('stage.js'),
    ('pace: state.gpu > .85 ? .5 : 1', 'pace: state.pace'),                       # the app sets the pace
    ('  state, ready, look, knock,', '  here: HERE, state, ready, look, knock,'),  # the place guessed from the time zone
    ('fps: 30,', f'fps: {FPS},'), ('sceneFps: 24,', f'sceneFps: {FPS},'),
    ('setInterval(rest, 160)', 'setInterval(rest, 1000)'))                        # there is no message box to look after
pathlib.Path(sys.argv[1]).write_text(f"""<!doctype html><meta charset=utf-8>
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline' blob:; worker-src blob:; style-src 'unsafe-inline'; img-src blob:">
<style>html,body{{margin:0;background:#0a1020;overflow:hidden}}.winter-scene canvas{{image-rendering:pixelated}}</style><body><script>
const post = m => window.webkit?.messageHandlers.host.postMessage(m)
onerror = m => post('error ' + m)
function winterSky() {{
{parts}
return {{ RAMPS, CORDS, PLACE, FOX, OWL, FINCH, CAT, cellsOf, skyCore }}
}}
{stage}
// Sun height in degrees at latitude and longitude, used only to choose between the engine's dark and light palettes.
function sunHeight(d, [lat, lon]) {{
  const r = Math.PI / 180, day = (d - Date.UTC(d.getUTCFullYear(), 0, 0)) / 864e5, b = 2 * Math.PI * (day - 81) / 365
  const tilt = -23.44 * Math.cos(2 * Math.PI * (day + 10) / 365) * r
  const sol = d.getUTCHours() + d.getUTCMinutes() / 60 + lon / 15 + (9.87 * Math.sin(2 * b) - 7.53 * Math.cos(b) - 1.5 * Math.sin(b)) / 60
  return [Math.asin(Math.sin(lat * r) * Math.sin(tilt) + Math.cos(lat * r) * Math.cos(tilt) * Math.cos((sol - 12) * 15 * r)) / r, sol]
}}
const isDark = () => {{ const [h, sol] = sunHeight(new Date(), stage.here); return h < (sol < 12 ? -1 : -5) }}
const look = dark => ({{ dark, subs: dark ? 12 : 6, veil: dark ? [.036, .047, .078] : [.93, .95, .97] }})
const Q = new URLSearchParams('awake=1')
const stage = winterStage({{
  sky: winterSky(), module: String(winterSky), art: '{art}', again: true, query: Q,
  box: () => null, sides: () => [0, 0], talk: () => false, page: () => false,
  store: {{ get: k => JSON.parse(localStorage.getItem(k) ?? 'null') ?? (k === 'crown' ? [1, Date.now()] : null), set: (k, v) => localStorage.setItem(k, JSON.stringify(v)) }},
  heard: m => {{ if (m.grid) Object.assign(document.querySelector('.winter-scene canvas').style, {{ width: m.grid[0] * m.cell + 'px', height: m.grid[1] * m.cell + 'px' }}) }},
  log: m => post('log ' + m), lost: m => post('lost ' + m),
  state: {{ cpu: .2, gpu: .7, steps: 12, fox: 1, work: true, snow: true, pace: 1, ...look(true) }}
}})
stage.set(look(isDark()))
let held = false
window.live = {{
  hold(on) {{ held = on; stage.sky('hold', on || document.hidden) }},
  set(o) {{ stage.set(o) }},
  weather(n) {{ stage.weather(n) }},
  cost() {{ return JSON.stringify(stage.cost()) }}
}}
document.addEventListener('visibilitychange', () => {{ if (held) stage.sky('hold', true) }})
setInterval(() => {{ const d = isDark(); if (d !== stage.state.dark) stage.set(look(d)) }}, 20000)
stage.ready.then(() => post('up'), e => post('error ' + e))
</script>""", encoding='utf-8')
