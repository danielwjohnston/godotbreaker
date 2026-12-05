extends Node
class_name Playfield

## Single source of truth for the LOGICAL play space.
##
## 640x480 was pinned to fix a real defect: every constant in the codebase
## assumed it while project.godot declared nothing, so the viewport was Godot's
## 1152x648 default and the ball was confined to an invisible box. Pinning it was
## right. Treating it as permanent is not.
##
## The distinction that matters:
##
##   LOGICAL playfield  the game's coordinate space. Fixed. Boards are authored
##                      against it, physics is tuned against it, and every
##                      gameplay constant derives from it.
##   VIEWPORT           whatever the display actually is. Ultrawide, portrait,
##                      a phone. Varies freely.
##
## Widening the LOGICAL field would change paddle travel, return angles and
## board width — it is a balance change, not a display change. So the logical
## field stays put and is CENTRED in the viewport; the space around it becomes
## surround (bezel, HUD, chapter decoration), which is what an arcade cabinet
## did and what the eras concept wants anyway.
##
## To retune the game for a different shape — a portrait mobile layout, say —
## change SIZE here and re-author boards for the new column count. That is a
## deliberate act, not an accident of what window someone opened.

const SIZE := Vector2(640, 480)

## True in the browser build. A browser tab cannot confine the pointer or quit
## itself: Godot refuses MOUSE_MODE_CONFINED there (logging an error every
## frame), and quit() only freezes the canvas. A variable, not a constant, so
## the suite can exercise the web paths on desktop.
static var web: bool = OS.has_feature("web")

## How far below the floor a ball is considered lost.
const LOSS_MARGIN := 20.0

static func width() -> float:
	return SIZE.x

static func height() -> float:
	return SIZE.y

static func rect() -> Rect2:
	return Rect2(Vector2.ZERO, SIZE)

static func loss_threshold() -> float:
	return SIZE.y + LOSS_MARGIN

static func origin_in(viewport: Vector2) -> Vector2:
	"""Top-left of the logical field, centred in a viewport of any shape."""
	return ((viewport - SIZE) * 0.5).floor()
