"""Pack the scene engine into one offline page: make_page.py OUT.html"""
import base64, pathlib, sys
src = pathlib.Path(__file__).resolve().parent / 'engine'
read = lambda n: (src / n).read_text(encoding='utf-8')
parts = '\n\n'.join(read(n) for n in ('data.js', 'ramps.js', 'shaders.js', 'life.js', 'banks.js', 'cords.js', 'stories.js', 'core.js'))
art = base64.b64encode((src / 'art.png').read_bytes()).decode()
stage, old = read('stage.js'), 'pace: state.gpu > .85 ? .5 : 1'
assert stage.count(old) == 1
stage = stage.replace(old, 'pace: state.pace')
pathlib.Path(sys.argv[1]).write_text(f"""<!doctype html><meta charset=utf-8>
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'unsafe-inline' blob:; worker-src blob:; style-src 'unsafe-inline'; img-src blob:">
<style>html,body{{margin:0;background:#0a1020;overflow:hidden}}</style><body><script>
const post = m => window.webkit?.messageHandlers.host.postMessage(m)
onerror = m => post('error ' + m)
function winterSky() {{
{parts}
return {{ RAMPS, CORDS, PLACE, FOX, OWL, FINCH, CAT, cellsOf, skyCore }}
}}
{stage}
// Sun height in degrees here (Istanbul), used only to choose between the engine's dark and light palettes.
function sunHeight(d) {{
  const r = Math.PI / 180, day = (d - Date.UTC(d.getUTCFullYear(), 0, 0)) / 864e5, b = 2 * Math.PI * (day - 81) / 365
  const tilt = -23.44 * Math.cos(2 * Math.PI * (day + 10) / 365) * r
  const sol = d.getUTCHours() + d.getUTCMinutes() / 60 + 29 / 15 + (9.87 * Math.sin(2 * b) - 7.53 * Math.cos(b) - 1.5 * Math.sin(b)) / 60
  return [Math.asin(Math.sin(41 * r) * Math.sin(tilt) + Math.cos(41 * r) * Math.cos(tilt) * Math.cos((sol - 12) * 15 * r)) / r, sol]
}}
const isDark = () => {{ const [h, sol] = sunHeight(new Date()); return h < (sol < 12 ? -1 : -5) }}
const look = dark => ({{ dark, subs: dark ? 12 : 6, veil: dark ? [.036, .047, .078] : [.93, .95, .97] }})
const Q = new URLSearchParams('awake=1')
const stage = winterStage({{
  sky: winterSky(), module: String(winterSky), art: '{art}', again: true, query: Q,
  box: () => null, sides: () => [0, 0], talk: () => false, page: () => false,
  store: {{ get: k => JSON.parse(localStorage.getItem(k) ?? 'null') ?? (k === 'crown' ? [1, Date.now()] : null), set: (k, v) => localStorage.setItem(k, JSON.stringify(v)) }},
  log: m => post('log ' + m), lost: m => post('lost ' + m),
  state: {{ cpu: .2, gpu: .7, steps: 12, fox: 1, work: true, snow: true, pace: 1, ...look(isDark()) }}
}})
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
