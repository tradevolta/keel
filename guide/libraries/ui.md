# Graphics (keel_ui)

**What it does.** A small 2D graphics library for 16-bit colour (RGB565)
displays, in SPARK:

- `Keel.UI`: colours, points and rectangles (with a proved
  intersection), a sine table.
- `Keel.UI.Fonts`: an 8x8 public-domain bitmap font.
- `Keel.UI.Canvas`: a rectangle of pixels in RAM and where it sits on
  the screen. Fill, point, line, disc and text, all **clipped**: drawing
  off the edge is never an error and never touches memory outside the
  canvas. The pixels are a `Keel.DMA.Buffers` buffer, so a driver can
  send the canvas by DMA.
- `Keel.UI.Canvas.Widgets`: label, gauge, sparkline.

**Strips, not a framebuffer.** A 240x240 screen at 16 bits is 115 KB. A
canvas can be a *strip* of the screen instead, say 240x40: draw the
whole scene into it, send it, move it down, draw again. Every operation
takes screen coordinates and clips, so the scene code doesn't know about
strips. The ST7789 example does six strips.

## Main calls

| Call | Package | What it does |
|---|---|---|
| `Move_To (Canvas, Y)`, `Area` | `Keel.UI.Canvas` | Place a strip on the screen; where it is |
| `Clear`, `Fill`, `Point`, `Line`, `Disc` | `Keel.UI.Canvas` | Draw shapes |
| `Text`, `Text_Width` | `Keel.UI.Canvas` | Draw and measure text in the 8x8 font |
| `Label`, `Gauge`, `Sparkline` | `Keel.UI.Canvas.Widgets` | Dashboard pieces; each draws all its area |

Reference: [Keel.UI](../reference/keel_ui/keel-ui.md),
[Keel.UI.Canvas](../reference/keel_ui/keel-ui-canvas.md),
[Keel.UI.Canvas.Widgets](../reference/keel_ui/keel-ui-canvas-widgets.md),
[Keel.UI.Fonts](../reference/keel_ui/keel-ui-fonts.md).

## Example: a dashboard on the ST7789 (Pico 2 W)

```ada title="examples/docs_pico2w/src/st7789_canvas.adb"
--8<-- "examples/docs_pico2w/src/st7789_canvas.adb"
```

The book's `book/ch16_pocket_dashboard` has a full dashboard for both
boards.
