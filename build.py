from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import json
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parent
src = root / 'extension'
meta = json.loads((src / 'package.json').read_text(encoding='utf-8'))
ET.parse(src / 'wheel.aseprite-keys')
out = root / 'dist' / f"Tool-Wheel-{meta['version']}.aseprite-extension"
out.parent.mkdir(exist_ok=True)
with ZipFile(out, 'w', compression=ZIP_DEFLATED) as z:
    for name in ['package.json', 'wheel.aseprite-keys', 'main.lua', 'model.lua', 'wheel.lua',
                 'wheel_actions.lua', 'wheel_options.lua', 'wheel_ru.lua']:
        z.write(src / name, name)
print(out)
