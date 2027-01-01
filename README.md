# Aseprite Tool Wheel

[Русский](README.ru.md) · [Download](https://github.com/DimZol/aseprite-tool-wheel/releases/latest)

Hold **Shift + right mouse button**, move toward a tool and release to select it. You can move past the ring and change direction anywhere inside Aseprite’s main window. Return to the center to cancel. Right-click alone works as usual.

**Point toward a tool** for 180 ms to reveal its second ring, even beyond the wheel. Aim at an option and release. For Paint Bucket and Magic Wand, **Contiguous** fills or selects connected pixels when on, and all matching pixels when off.

<img src="screenshots/wheel.png" alt="Paint Bucket with Contiguous switched off" width="38%"> <img src="screenshots/settings.png" alt="Tool selection and second ring settings in Aseprite" width="59%">

**Install** the `.aseprite-extension` file from the latest release via **Edit → Preferences → Extensions → Add Extension**, then restart Aseprite.

**Customize** up to 12 tools under **Edit → Tool Wheel Settings**. Select a slot on the right, then [**Second ring**](screenshots/second-ring.png). Add up to six actions per tool or clear them to hide the ring. Numeric presets are opt-in. Save both dialogs.

Tested with Aseprite 1.3.18.7 on Windows. Provided as is. I’ll fix bugs as I find them.
